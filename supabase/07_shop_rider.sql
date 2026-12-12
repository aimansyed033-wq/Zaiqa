-- =====================================================================
-- ZAIQA · 07 · SHOPS, ORDERS & RIDERS
-- Three kinds of accounts, each with its own login and its own screens:
--   customer : cooks, scans, diet plan, health checks, and buys ingredients
--   shop     : a mart/store owner registers the store and adds own products + prices
--   rider    : picks up ready orders and delivers them (Cash on Delivery)
-- Run AFTER 01–06. Re-runnable: drops only the tables made here.
-- =====================================================================

drop table if exists
  public.ratings, public.order_status_history, public.order_items, public.orders,
  public.cart_items, public.addresses, public.price_history, public.products,
  public.store_hours, public.stores, public.riders
  cascade;

-- ---------------------------------------------------------------------
-- Account type on the profile
-- ---------------------------------------------------------------------
alter table public.profiles add column if not exists role  text not null default 'customer';
alter table public.profiles add column if not exists phone text;
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('customer','shop','rider'));

-- Users who signed up as shop/rider keep their type even if 01–06 are run again
update public.profiles p
   set role = u.raw_user_meta_data->>'role'
  from auth.users u
 where u.id = p.id and u.raw_user_meta_data->>'role' in ('shop','rider');

-- New sign-up -> profile row with the account type chosen on the login screen
create or replace function public.trg_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, full_name, role, phone)
  values (new.id,
          coalesce(nullif(trim(new.raw_user_meta_data->>'full_name'), ''), split_part(new.email, '@', 1), 'Friend'),
          case when new.raw_user_meta_data->>'role' in ('shop','rider') then new.raw_user_meta_data->>'role' else 'customer' end,
          nullif(trim(new.raw_user_meta_data->>'phone'), ''))
  on conflict (id) do nothing;
  return new;
end $$;

-- An account can never switch its type from the app (one account = one side)
create or replace function public.trg_profile_role_lock() returns trigger
language plpgsql as $$
begin
  if new.role is distinct from old.role and current_user in ('authenticated', 'anon') then
    raise exception 'The account type cannot be changed';
  end if;
  return new;
end $$;
drop trigger if exists profile_role_lock on public.profiles;
create trigger profile_role_lock before update of role on public.profiles
for each row execute function public.trg_profile_role_lock();

-- ---------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------

-- A store, registered by its owner (one store per shop account)
create table public.stores (
  id            serial primary key,
  owner_id      uuid not null unique references public.profiles(id) on delete cascade,
  name          text not null check (length(trim(name)) between 2 and 60),
  store_type    text not null default 'Mart'
                check (store_type in ('Mart','Grocery','Sabzi & Fruit','Meat & Chicken','Dairy','Bakery')),
  phone         text not null,
  address       text not null,
  area          text not null,
  city          text not null default 'Lahore',
  lat           double precision,
  lng           double precision,
  delivery_fee  numeric(7,2) not null default 100 check (delivery_fee >= 0),   -- PKR, goes to the rider
  min_order     numeric(8,2) not null default 0   check (min_order >= 0),
  prep_minutes  int not null default 15 check (prep_minutes between 5 and 120),
  logo_url      text,
  is_open       boolean not null default true,   -- the owner's "open / closed" switch
  created_at    timestamptz not null default now()
);

-- Opening hours per weekday (0 = Sunday). opens = closes means open 24 hours.
create table public.store_hours (
  store_id  int      not null references public.stores(id) on delete cascade,
  day       smallint not null check (day between 0 and 6),
  opens     time     not null,
  closes    time     not null,
  primary key (store_id, day)
);

-- What a store sells, with its own price and stock.
-- ingredient_id links "Tamatar 1 kg" to the Tomato ingredient, so recipes can find it.
create table public.products (
  id             serial primary key,
  store_id       int  not null references public.stores(id) on delete cascade,
  ingredient_id  int  references public.ingredients(id) on delete set null,
  name           text not null check (length(trim(name)) between 2 and 60),
  unit           text not null default '1 kg',
  price          numeric(8,2) not null check (price > 0),
  stock          int  not null default 0 check (stock >= 0),
  is_available   boolean not null default true,
  image_url      text,
  updated_at     timestamptz not null default now()
);
create unique index products_store_name_uq on public.products (store_id, lower(name), lower(unit));
create index on public.products (ingredient_id);

-- Every price change is remembered (filled by a trigger)
create table public.price_history (
  id          bigserial primary key,
  product_id  int not null references public.products(id) on delete cascade,
  old_price   numeric(8,2) not null,
  new_price   numeric(8,2) not null,
  changed_at  timestamptz not null default now()
);
create index on public.price_history (product_id, changed_at desc);

-- A rider's details (one row per rider account)
create table public.riders (
  profile_id  uuid primary key references public.profiles(id) on delete cascade,
  phone       text not null,
  vehicle     text not null default 'Bike' check (vehicle in ('Bike','Cycle','Car','Rickshaw')),
  vehicle_no  text,
  city        text not null default 'Lahore',
  is_online   boolean not null default false,
  lat         double precision,
  lng         double precision,
  created_at  timestamptz not null default now()
);

-- Delivery addresses a customer has used
create table public.addresses (
  id          bigserial primary key,
  profile_id  uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  address     text not null,
  lat         double precision,
  lng         double precision,
  phone       text,
  used_at     timestamptz not null default now(),
  unique (profile_id, address)
);

-- The cart: one store at a time (checked in add_to_cart)
create table public.cart_items (
  profile_id  uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  product_id  int  not null references public.products(id) on delete cascade,
  qty         int  not null check (qty between 1 and 50),
  added_at    timestamptz not null default now(),
  primary key (profile_id, product_id)
);

create table public.orders (
  id            bigserial primary key,
  customer_id   uuid not null references public.profiles(id) on delete cascade,
  store_id      int  not null references public.stores(id) on delete cascade,
  rider_id      uuid references public.profiles(id) on delete set null,
  status        text not null default 'placed'
                check (status in ('placed','accepted','preparing','ready','assigned','picked_up','delivered','rejected','cancelled')),
  address       text not null,
  lat           double precision,
  lng           double precision,
  phone         text not null,
  note          text,
  distance_km   numeric(6,2),
  subtotal      numeric(10,2) not null check (subtotal >= 0),
  delivery_fee  numeric(7,2)  not null check (delivery_fee >= 0),
  total         numeric(10,2) generated always as (subtotal + delivery_fee) stored,
  payment       text not null default 'cod' check (payment = 'cod'),   -- Cash on Delivery only
  eta_minutes   int  not null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  delivered_at  timestamptz
);
create index on public.orders (customer_id, created_at desc);
create index on public.orders (store_id, created_at desc);
create index on public.orders (rider_id, created_at desc);
create index orders_open_jobs on public.orders (created_at) where status = 'ready' and rider_id is null;

-- Items are copied into the order, so later price changes don't change old orders
create table public.order_items (
  id          bigserial primary key,
  order_id    bigint not null references public.orders(id) on delete cascade,
  product_id  int references public.products(id) on delete set null,
  name        text not null,
  unit        text not null,
  price       numeric(8,2) not null,
  qty         int not null check (qty > 0),
  line_total  numeric(10,2) generated always as (price * qty) stored
);
create index on public.order_items (order_id);

-- Timeline shown on the order screen (filled by a trigger)
create table public.order_status_history (
  id          bigserial primary key,
  order_id    bigint not null references public.orders(id) on delete cascade,
  status      text not null,
  changed_by  uuid,
  changed_at  timestamptz not null default now()
);
create index on public.order_status_history (order_id, changed_at);

create table public.ratings (
  order_id     bigint primary key references public.orders(id) on delete cascade,
  store_stars  smallint not null check (store_stars between 1 and 5),
  rider_stars  smallint check (rider_stars between 1 and 5),
  comment      text,
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------

-- Distance in km between two points on Earth (haversine). Null if a point is unknown.
create or replace function public.km_between(lat1 float8, lng1 float8, lat2 float8, lng2 float8) returns numeric
language sql immutable as $$
  select case when lat1 is null or lng1 is null or lat2 is null or lng2 is null then null else
    round((6371 * 2 * asin(sqrt(
      power(sin(radians(lat2 - lat1) / 2), 2) +
      cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2))))::numeric, 2)
  end
$$;

-- Delivery time estimate: packing time + 5 min + 4 min per km (3 km if the distance is unknown)
create or replace function public.store_eta(p_prep int, p_km numeric) returns int
language sql immutable as $$ select p_prep + 5 + ceil(coalesce(p_km, 3) * 4)::int $$;

-- Open right now? The owner's switch AND today's hours (Pakistan time)
create or replace function public.store_open_now(p_store int) returns boolean
language sql stable security definer set search_path = public as $$
  with now_pk as (select (now() at time zone 'Asia/Karachi') as t)
  select s.is_open and coalesce((
           select case when h.opens = h.closes then true
                       when h.opens < h.closes then n.t::time between h.opens and h.closes
                       else n.t::time >= h.opens or n.t::time <= h.closes end
           from store_hours h
           where h.store_id = s.id and h.day = extract(dow from n.t)), false)
  from stores s, now_pk n
  where s.id = p_store
$$;

-- 'tamatar', 'Tomatoes', 'tomato' -> the Tomato ingredient (never creates one)
create or replace function public.match_ingredient(p_name text) returns int
language sql stable security definer set search_path = public as $$
  with k as (select lower(regexp_replace(trim(coalesce(p_name, '')), '\s+', ' ', 'g')) as v)
  select a.ingredient_id
  from ingredient_aliases a, k
  where a.alias in (k.v,
                    case when k.v like '%es' then left(k.v, -2) end,
                    case when k.v like '%s'  then left(k.v, -1) end)
  order by a.alias = k.v desc
  limit 1
$$;

create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid()
$$;

create or replace function public.require_role(p_role text) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if coalesce(my_role(), '') <> p_role then
    raise exception 'This is only for % accounts', p_role;
  end if;
end $$;

create or replace function public.my_store_id() returns int
language sql stable security definer set search_path = public as $$
  select id from stores where owner_id = auth.uid()
$$;

-- ---------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------

-- Price change -> price_history row, and updated_at
create or replace function public.trg_product_price() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now();
  if tg_op = 'UPDATE' and new.price is distinct from old.price then
    insert into price_history (product_id, old_price, new_price) values (new.id, old.price, new.price);
  end if;
  return new;
end $$;
create trigger product_price before update on public.products
for each row execute function public.trg_product_price();

-- Order rules: which status may follow which (anything else is refused)
create or replace function public.trg_order_flow() returns trigger
language plpgsql as $$
declare
  ok boolean := case old.status
    when 'placed'    then new.status in ('accepted','rejected','cancelled')
    when 'accepted'  then new.status in ('preparing','ready')
    when 'preparing' then new.status in ('ready')
    when 'ready'     then new.status in ('assigned')
    when 'assigned'  then new.status in ('picked_up')
    when 'picked_up' then new.status in ('delivered')
    else false end;
begin
  if new.status is distinct from old.status then
    if not ok then
      raise exception 'Order #% cannot go from "%" to "%"', old.id, old.status, new.status;
    end if;
    new.updated_at := now();
    if new.status = 'delivered' then new.delivered_at := now(); end if;
  end if;
  return new;
end $$;
create trigger order_flow before update of status on public.orders
for each row execute function public.trg_order_flow();

-- Every status (also the first one) goes into the timeline.
-- A rejected or cancelled order puts its items back in stock.
create or replace function public.trg_order_history() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.status is distinct from old.status then
    insert into order_status_history (order_id, status, changed_by) values (new.id, new.status, auth.uid());
  end if;
  if tg_op = 'UPDATE' and new.status in ('rejected','cancelled') and old.status not in ('rejected','cancelled') then
    update products p set stock = p.stock + oi.qty
    from order_items oi
    where oi.order_id = new.id and oi.product_id = p.id;
  end if;
  return null;
end $$;
create trigger order_history after insert or update of status on public.orders
for each row execute function public.trg_order_history();

-- ---------------------------------------------------------------------
-- SHOP side
-- ---------------------------------------------------------------------

-- Register (or edit) my store. p = {name, store_type, phone, address, area, city, lat, lng,
--   delivery_fee, min_order, prep_minutes, opens 'HH:MM', closes 'HH:MM', logo_url}
create or replace function public.register_store(p jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_id     int;
  v_opens  time := coalesce(nullif(p->>'opens', '')::time, '09:00');
  v_closes time := coalesce(nullif(p->>'closes', '')::time, '23:00');
begin
  perform require_role('shop');
  if coalesce(trim(p->>'name'), '') = ''    then raise exception 'Store name is required'; end if;
  if coalesce(trim(p->>'phone'), '') = ''   then raise exception 'Phone number is required'; end if;
  if coalesce(trim(p->>'address'), '') = '' then raise exception 'Address is required'; end if;
  if coalesce(trim(p->>'area'), '') = ''    then raise exception 'Area is required'; end if;
  if nullif(p->>'lat', '') is null or nullif(p->>'lng', '') is null then
    raise exception 'Tap "Use my location" while you are at the store, so customers nearby can find it';
  end if;

  insert into stores (owner_id, name, store_type, phone, address, area, city, lat, lng,
                      delivery_fee, min_order, prep_minutes, logo_url)
  values (auth.uid(), trim(p->>'name'), coalesce(nullif(p->>'store_type', ''), 'Mart'),
          trim(p->>'phone'), trim(p->>'address'), initcap(trim(p->>'area')),
          coalesce(initcap(nullif(trim(p->>'city'), '')), 'Lahore'),
          (p->>'lat')::float8, (p->>'lng')::float8,
          coalesce(try_num(p->>'delivery_fee'), 100), coalesce(try_num(p->>'min_order'), 0),
          least(greatest(coalesce(try_num(p->>'prep_minutes'), 15), 5), 120)::int,
          nullif(p->>'logo_url', ''))
  on conflict (owner_id) do update
    set name = excluded.name, store_type = excluded.store_type, phone = excluded.phone,
        address = excluded.address, area = excluded.area, city = excluded.city,
        lat = excluded.lat, lng = excluded.lng, delivery_fee = excluded.delivery_fee,
        min_order = excluded.min_order, prep_minutes = excluded.prep_minutes,
        logo_url = coalesce(excluded.logo_url, stores.logo_url)
  returning id into v_id;

  delete from store_hours where store_id = v_id;
  insert into store_hours (store_id, day, opens, closes)
  select v_id, d, v_opens, v_closes from generate_series(0, 6) d;
  return v_id;
end $$;

-- My store with today's numbers (null if not registered yet)
create or replace function public.my_store() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', s.id, 'name', s.name, 'store_type', s.store_type, 'phone', s.phone,
    'address', s.address, 'area', s.area, 'city', s.city, 'lat', s.lat, 'lng', s.lng,
    'delivery_fee', s.delivery_fee, 'min_order', s.min_order, 'prep_minutes', s.prep_minutes,
    'logo_url', s.logo_url, 'is_open', s.is_open, 'open_now', store_open_now(s.id),
    'opens', to_char(h.opens, 'HH24:MI'), 'closes', to_char(h.closes, 'HH24:MI'),
    'products', (select count(*) from products p where p.store_id = s.id),
    'new_orders', (select count(*) from orders o where o.store_id = s.id and o.status = 'placed'),
    'orders_today', (select count(*) from orders o where o.store_id = s.id
                       and (o.created_at at time zone 'Asia/Karachi')::date = pk_today()
                       and o.status not in ('rejected','cancelled')),
    'sales_today', (select coalesce(sum(o.subtotal), 0) from orders o where o.store_id = s.id
                      and (o.delivered_at at time zone 'Asia/Karachi')::date = pk_today()),
    'rating', (select round(avg(r.store_stars), 1) from ratings r join orders o on o.id = r.order_id where o.store_id = s.id)
  )
  from stores s
  left join store_hours h on h.store_id = s.id and h.day = 0
  where s.owner_id = auth.uid()
$$;

create or replace function public.set_store_open(p_open boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('shop');
  update stores set is_open = p_open where owner_id = auth.uid();
end $$;

-- Add (p.id empty) or edit a product. p = {id?, name, unit, price, stock, is_available, image_url}
create or replace function public.upsert_product(p jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_store int := my_store_id();
  v_id    int := nullif(p->>'id', '')::int;
  v_name  text := initcap(regexp_replace(trim(coalesce(p->>'name', '')), '\s+', ' ', 'g'));
  v_unit  text := coalesce(nullif(trim(p->>'unit'), ''), '1 kg');
  v_price numeric := try_num(p->>'price');
  v_stock int := coalesce(try_num(p->>'stock'), 0)::int;
begin
  perform require_role('shop');
  if v_store is null then raise exception 'Register your store first'; end if;
  if length(v_name) < 2 then raise exception 'Product name is required'; end if;
  if coalesce(v_price, 0) <= 0 then raise exception 'Enter a price in rupees'; end if;

  if v_id is null then
    insert into products (store_id, ingredient_id, name, unit, price, stock, is_available, image_url)
    values (v_store, match_ingredient(v_name), v_name, v_unit, v_price, v_stock,
            coalesce((p->>'is_available')::boolean, true), nullif(p->>'image_url', ''))
    returning id into v_id;
  else
    update products
       set name = v_name, ingredient_id = match_ingredient(v_name), unit = v_unit, price = v_price,
           stock = v_stock, is_available = coalesce((p->>'is_available')::boolean, is_available),
           image_url = coalesce(nullif(p->>'image_url', ''), image_url)
     where id = v_id and store_id = v_store
    returning id into v_id;
    if v_id is null then raise exception 'Product not found'; end if;
  end if;
  return v_id;
exception when unique_violation then
  raise exception '"%" (%) is already in your products', v_name, v_unit;
end $$;

create or replace function public.delete_product(p_id int) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('shop');
  delete from products where id = p_id and store_id = my_store_id();
end $$;

create or replace function public.my_products() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', p.id, 'name', p.name, 'unit', p.unit, 'price', p.price, 'stock', p.stock,
           'is_available', p.is_available, 'image_url', p.image_url,
           'ingredient', i.name, 'updated_at', p.updated_at,
           'old_price', (select h.old_price from price_history h where h.product_id = p.id order by h.changed_at desc limit 1))
         order by p.name), '[]')
  from products p
  left join ingredients i on i.id = p.ingredient_id
  where p.store_id = my_store_id()
$$;

-- ---------------------------------------------------------------------
-- CUSTOMER side: stores, search, cart, checkout
-- ---------------------------------------------------------------------

-- Stores near me (nearest open ones first)
create or replace function public.nearby_stores(p_lat float8 default null, p_lng float8 default null, p_search text default null)
returns table (id int, name text, store_type text, area text, city text, logo_url text,
               distance_km numeric, eta_minutes int, delivery_fee numeric, min_order numeric,
               open_now boolean, products int, rating numeric)
language sql stable security definer set search_path = public as $$
  select s.id, s.name, s.store_type, s.area, s.city, s.logo_url,
         km_between(p_lat, p_lng, s.lat, s.lng),
         store_eta(s.prep_minutes, km_between(p_lat, p_lng, s.lat, s.lng)),
         s.delivery_fee, s.min_order, store_open_now(s.id),
         (select count(*)::int from products p where p.store_id = s.id and p.is_available and p.stock > 0),
         (select round(avg(r.store_stars), 1) from ratings r join orders o on o.id = r.order_id where o.store_id = s.id)
  from stores s
  where p_search is null or trim(p_search) = ''
     or s.name ilike '%' || trim(p_search) || '%' or s.area ilike '%' || trim(p_search) || '%'
  order by store_open_now(s.id) desc, km_between(p_lat, p_lng, s.lat, s.lng) nulls last, s.name
  limit 60
$$;

-- Price comparison. p_query can hold several items: 'tomato, onion, dahi'.
-- Finds products by name OR by ingredient (so 'tamatar' finds "Tomato 1 kg").
-- Among open stores, marks the cheapest price and the fastest delivery for each item.
create or replace function public.search_products(p_query text, p_lat float8 default null, p_lng float8 default null)
returns table (term text, product_id int, name text, unit text, price numeric, image_url text,
               store_id int, store_name text, area text, distance_km numeric, eta_minutes int,
               delivery_fee numeric, open_now boolean, is_cheapest boolean, is_fastest boolean)
language sql stable security definer set search_path = public as $$
  with terms as (
    select distinct trim(t) as term
    from unnest(string_to_array(coalesce(p_query, ''), ',')) t
    where length(trim(t)) >= 2
  ), hits as (
    select t.term, p.id, p.name, p.unit, p.price, p.image_url, s.id as sid, s.name as sname, s.area,
           km_between(p_lat, p_lng, s.lat, s.lng) as km, s.prep_minutes, s.delivery_fee,
           store_open_now(s.id) as is_open
    from terms t
    join products p on p.is_available and p.stock > 0
                   and (p.name ilike '%' || t.term || '%' or p.ingredient_id = match_ingredient(t.term))
    join stores s on s.id = p.store_id
  ), with_eta as (
    select h.*, store_eta(h.prep_minutes, h.km) as eta from hits h
  )
  select term, id, name, unit, price, image_url, sid, sname, area, km, eta, delivery_fee, is_open,
         is_open and price = min(price) filter (where is_open) over (partition by term),
         is_open and eta   = min(eta)   filter (where is_open) over (partition by term)
  from with_eta
  order by term, is_open desc, price, eta
$$;

-- One store's page with all its products (and how many of each are in my cart)
create or replace function public.store_detail(p_store int, p_lat float8 default null, p_lng float8 default null)
returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', s.id, 'name', s.name, 'store_type', s.store_type, 'phone', s.phone,
    'address', s.address, 'area', s.area, 'city', s.city, 'logo_url', s.logo_url,
    'delivery_fee', s.delivery_fee, 'min_order', s.min_order,
    'distance_km', km_between(p_lat, p_lng, s.lat, s.lng),
    'eta_minutes', store_eta(s.prep_minutes, km_between(p_lat, p_lng, s.lat, s.lng)),
    'open_now', store_open_now(s.id),
    'opens', to_char(h.opens, 'HH24:MI'), 'closes', to_char(h.closes, 'HH24:MI'),
    'rating', (select round(avg(r.store_stars), 1) from ratings r join orders o on o.id = r.order_id where o.store_id = s.id),
    'products', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', p.id, 'name', p.name, 'unit', p.unit, 'price', p.price, 'stock', p.stock,
               'image_url', p.image_url, 'in_stock', p.is_available and p.stock > 0,
               'in_cart', coalesce((select c.qty from cart_items c where c.product_id = p.id and c.profile_id = auth.uid()), 0))
             order by p.is_available and p.stock > 0 desc, p.name)
      from products p where p.store_id = s.id), '[]')
  )
  from stores s
  left join store_hours h on h.store_id = s.id and h.day = 0
  where s.id = p_store
$$;

-- Set how many of a product are in my cart (0 removes it). Returns the cart's item count.
-- The cart holds one store only: another store's item raises OTHER_STORE unless p_replace.
create or replace function public.add_to_cart(p_product int, p_qty int, p_replace boolean default false) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_uid   uuid := auth.uid();
  v_prod  products%rowtype;
  v_other text;
begin
  perform require_role('customer');
  select * into v_prod from products where id = p_product;
  if not found then raise exception 'This product is no longer sold'; end if;

  select s.name into v_other
  from cart_items c join products p on p.id = c.product_id join stores s on s.id = p.store_id
  where c.profile_id = v_uid and p.store_id <> v_prod.store_id
  limit 1;
  if v_other is not null then
    if not p_replace then raise exception 'OTHER_STORE:%', v_other; end if;
    delete from cart_items where profile_id = v_uid;
  end if;

  if p_qty <= 0 then
    delete from cart_items where profile_id = v_uid and product_id = p_product;
  else
    if not v_prod.is_available or v_prod.stock < p_qty then
      raise exception 'Only % of % left', v_prod.stock, v_prod.name;
    end if;
    insert into cart_items (profile_id, product_id, qty) values (v_uid, p_product, p_qty)
    on conflict (profile_id, product_id) do update set qty = excluded.qty;
  end if;
  return (select coalesce(sum(qty), 0)::int from cart_items where profile_id = v_uid);
end $$;

create or replace function public.clear_cart() returns void
language sql security definer set search_path = public as $$
  delete from cart_items where profile_id = auth.uid()
$$;

-- My cart with totals, plus my last delivery address (null if the cart is empty)
create or replace function public.my_cart(p_lat float8 default null, p_lng float8 default null) returns jsonb
language sql stable security definer set search_path = public as $$
  with items as (
    select p.id, p.name, p.unit, p.price, p.stock, p.is_available, c.qty, p.store_id
    from cart_items c join products p on p.id = c.product_id
    where c.profile_id = auth.uid()
  )
  select jsonb_build_object(
    'store', (select jsonb_build_object('id', s.id, 'name', s.name, 'area', s.area,
                     'delivery_fee', s.delivery_fee, 'min_order', s.min_order,
                     'open_now', store_open_now(s.id),
                     'eta_minutes', store_eta(s.prep_minutes, km_between(p_lat, p_lng, s.lat, s.lng)))
              from stores s where s.id = (select store_id from items limit 1)),
    'items', (select jsonb_agg(jsonb_build_object('product_id', id, 'name', name, 'unit', unit, 'price', price,
                     'qty', qty, 'stock', stock, 'ok', is_available and stock >= qty, 'line', price * qty) order by name)
              from items),
    'count', (select sum(qty) from items),
    'subtotal', (select sum(price * qty) from items),
    'last_address', (select jsonb_build_object('address', a.address, 'lat', a.lat, 'lng', a.lng, 'phone', a.phone)
                     from addresses a where a.profile_id = auth.uid() order by a.used_at desc limit 1)
  )
  where exists (select 1 from items)
$$;

-- CHECKOUT, all in one transaction:
-- lock the products -> check stock, store open, minimum order -> create the order + items
-- -> reduce stock -> remember the address -> empty the cart. Any error undoes everything.
create or replace function public.place_order(p_address text, p_lat float8, p_lng float8, p_phone text, p_note text default null)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_uid   uuid := auth.uid();
  v_store stores%rowtype;
  v_sub   numeric;
  v_km    numeric;
  v_order bigint;
  r       record;
begin
  perform require_role('customer');
  if coalesce(trim(p_address), '') = '' then raise exception 'Enter your delivery address'; end if;
  if coalesce(trim(p_phone), '') = '' then raise exception 'Enter your phone number for the rider'; end if;

  select s.* into v_store
  from cart_items c join products p on p.id = c.product_id join stores s on s.id = p.store_id
  where c.profile_id = v_uid limit 1;
  if not found then raise exception 'Your cart is empty'; end if;
  if not store_open_now(v_store.id) then raise exception '% is closed right now', v_store.name; end if;

  -- Row locks: two customers cannot buy the last packet at the same time
  perform 1 from products p join cart_items c on c.product_id = p.id and c.profile_id = v_uid for update of p;

  for r in select p.name, p.stock, p.is_available, c.qty
           from cart_items c join products p on p.id = c.product_id where c.profile_id = v_uid loop
    if not r.is_available or r.stock = 0 then raise exception '% is out of stock', r.name; end if;
    if r.stock < r.qty then raise exception 'Only % of % left', r.stock, r.name; end if;
  end loop;

  select sum(p.price * c.qty) into v_sub
  from cart_items c join products p on p.id = c.product_id where c.profile_id = v_uid;
  if v_sub < v_store.min_order then
    raise exception 'Minimum order at % is Rs %', v_store.name, round(v_store.min_order);
  end if;

  v_km := km_between(p_lat, p_lng, v_store.lat, v_store.lng);
  insert into orders (customer_id, store_id, address, lat, lng, phone, note, distance_km,
                      subtotal, delivery_fee, eta_minutes)
  values (v_uid, v_store.id, trim(p_address), p_lat, p_lng, trim(p_phone), nullif(trim(p_note), ''), v_km,
          v_sub, v_store.delivery_fee, store_eta(v_store.prep_minutes, v_km))
  returning id into v_order;

  insert into order_items (order_id, product_id, name, unit, price, qty)
  select v_order, p.id, p.name, p.unit, p.price, c.qty
  from cart_items c join products p on p.id = c.product_id where c.profile_id = v_uid;

  update products p set stock = p.stock - c.qty
  from cart_items c where c.product_id = p.id and c.profile_id = v_uid;

  insert into addresses (profile_id, address, lat, lng, phone)
  values (v_uid, trim(p_address), p_lat, p_lng, trim(p_phone))
  on conflict (profile_id, address) do update set lat = excluded.lat, lng = excluded.lng,
                                                  phone = excluded.phone, used_at = now();

  delete from cart_items where profile_id = v_uid;
  return v_order;
end $$;

create or replace function public.my_orders() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', o.id, 'status', o.status, 'store_name', s.name, 'total', o.total,
           'items', (select sum(qty) from order_items oi where oi.order_id = o.id),
           'created_at', o.created_at,
           'expected_at', o.created_at + make_interval(mins => o.eta_minutes))
         order by o.created_at desc), '[]')
  from orders o join stores s on s.id = o.store_id
  where o.customer_id = auth.uid()
$$;

create or replace function public.cancel_order(p_order bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  update orders set status = 'cancelled'
  where id = p_order and customer_id = auth.uid() and status = 'placed';
  if not found then raise exception 'This order can only be cancelled before the store accepts it'; end if;
end $$;

create or replace function public.rate_order(p_order bigint, p_store_stars int, p_rider_stars int default null, p_comment text default null)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from orders where id = p_order and customer_id = auth.uid() and status = 'delivered') then
    raise exception 'You can rate an order after it is delivered';
  end if;
  insert into ratings (order_id, store_stars, rider_stars, comment)
  values (p_order, p_store_stars, p_rider_stars, nullif(trim(p_comment), ''))
  on conflict (order_id) do update set store_stars = excluded.store_stars,
                                       rider_stars = excluded.rider_stars, comment = excluded.comment;
end $$;

-- ---------------------------------------------------------------------
-- One order, for whoever is part of it (customer, its store, its rider,
-- or any online rider while it is waiting for one)
-- ---------------------------------------------------------------------
create or replace function public.order_detail(p_order bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', o.id, 'status', o.status, 'created_at', o.created_at, 'updated_at', o.updated_at,
    'delivered_at', o.delivered_at,
    'expected_at', o.created_at + make_interval(mins => o.eta_minutes),
    'eta_minutes', o.eta_minutes, 'distance_km', o.distance_km,
    'subtotal', o.subtotal, 'delivery_fee', o.delivery_fee, 'total', o.total, 'payment', o.payment,
    'note', o.note,
    'me', case when o.customer_id = auth.uid() then 'customer'
               when s.owner_id = auth.uid() then 'shop' else 'rider' end,
    'store', jsonb_build_object('id', s.id, 'name', s.name, 'phone', s.phone, 'address', s.address,
                                'area', s.area, 'lat', s.lat, 'lng', s.lng),
    'customer', jsonb_build_object('name', c.full_name, 'address', o.address, 'lat', o.lat, 'lng', o.lng,
                                   'phone', case when o.customer_id = auth.uid() or s.owner_id = auth.uid()
                                                   or o.rider_id = auth.uid() then o.phone end),
    'rider', case when o.rider_id is null then null else
               (select jsonb_build_object('name', rp.full_name, 'phone', r.phone, 'vehicle', r.vehicle,
                                          'vehicle_no', r.vehicle_no)
                from profiles rp left join riders r on r.profile_id = rp.id where rp.id = o.rider_id) end,
    'items', (select jsonb_agg(jsonb_build_object('name', oi.name, 'unit', oi.unit, 'price', oi.price,
                                                  'qty', oi.qty, 'line', oi.line_total) order by oi.id)
              from order_items oi where oi.order_id = o.id),
    'history', (select jsonb_agg(jsonb_build_object('status', h.status, 'at', h.changed_at) order by h.changed_at, h.id)
                from order_status_history h where h.order_id = o.id),
    'rating', (select jsonb_build_object('store_stars', rt.store_stars, 'rider_stars', rt.rider_stars)
               from ratings rt where rt.order_id = o.id)
  )
  from orders o
  join stores s   on s.id = o.store_id
  join profiles c on c.id = o.customer_id
  where o.id = p_order
    and (o.customer_id = auth.uid() or s.owner_id = auth.uid() or o.rider_id = auth.uid()
         or (o.status = 'ready' and o.rider_id is null and my_role() = 'rider'))
$$;

-- ---------------------------------------------------------------------
-- SHOP: incoming orders
-- ---------------------------------------------------------------------
create or replace function public.shop_orders() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', o.id, 'status', o.status, 'created_at', o.created_at, 'total', o.total,
           'subtotal', o.subtotal, 'customer', c.full_name, 'address', o.address, 'phone', o.phone,
           'note', o.note, 'rider', rp.full_name,
           'items', (select jsonb_agg(jsonb_build_object('name', oi.name, 'unit', oi.unit, 'qty', oi.qty) order by oi.id)
                     from order_items oi where oi.order_id = o.id))
         order by o.status in ('delivered','rejected','cancelled'), o.created_at desc), '[]')
  from orders o
  join profiles c       on c.id = o.customer_id
  left join profiles rp on rp.id = o.rider_id
  where o.store_id = my_store_id()
    and (o.status not in ('delivered','rejected','cancelled') or o.created_at > now() - interval '3 days')
$$;

-- The store moves an order on: accepted / rejected / preparing / ready
create or replace function public.shop_set_status(p_order bigint, p_status text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('shop');
  if p_status not in ('accepted','rejected','preparing','ready') then
    raise exception 'A store cannot set an order to "%"', p_status;
  end if;
  update orders set status = p_status where id = p_order and store_id = my_store_id();
  if not found then raise exception 'Order not found'; end if;
end $$;

-- ---------------------------------------------------------------------
-- RIDER side
-- ---------------------------------------------------------------------
create or replace function public.register_rider(p jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('rider');
  if coalesce(trim(p->>'phone'), '') = '' then raise exception 'Phone number is required'; end if;
  insert into riders (profile_id, phone, vehicle, vehicle_no, city)
  values (auth.uid(), trim(p->>'phone'), coalesce(nullif(p->>'vehicle', ''), 'Bike'),
          nullif(upper(trim(p->>'vehicle_no')), ''), coalesce(initcap(nullif(trim(p->>'city'), '')), 'Lahore'))
  on conflict (profile_id) do update
    set phone = excluded.phone, vehicle = excluded.vehicle, vehicle_no = excluded.vehicle_no, city = excluded.city;
  if nullif(trim(p->>'full_name'), '') is not null then
    update profiles set full_name = trim(p->>'full_name') where id = auth.uid();
  end if;
end $$;

-- Me as a rider: details, today's earnings, and my current delivery (null if not registered)
create or replace function public.my_rider() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'name', p.full_name, 'phone', r.phone, 'vehicle', r.vehicle, 'vehicle_no', r.vehicle_no,
    'city', r.city, 'is_online', r.is_online,
    'active_order', (select o.id from orders o where o.rider_id = r.profile_id
                       and o.status in ('assigned','picked_up') order by o.created_at limit 1),
    'today_trips', (select count(*) from orders o where o.rider_id = r.profile_id and o.status = 'delivered'
                      and (o.delivered_at at time zone 'Asia/Karachi')::date = pk_today()),
    'today_earned', (select coalesce(sum(o.delivery_fee), 0) from orders o where o.rider_id = r.profile_id
                       and o.status = 'delivered' and (o.delivered_at at time zone 'Asia/Karachi')::date = pk_today()),
    'total_trips', (select count(*) from orders o where o.rider_id = r.profile_id and o.status = 'delivered'),
    'total_earned', (select coalesce(sum(o.delivery_fee), 0) from orders o where o.rider_id = r.profile_id and o.status = 'delivered'),
    'rating', (select round(avg(rt.rider_stars), 1) from ratings rt join orders o on o.id = rt.order_id where o.rider_id = r.profile_id)
  )
  from riders r join profiles p on p.id = r.profile_id
  where r.profile_id = auth.uid()
$$;

create or replace function public.set_rider_online(p_online boolean, p_lat float8 default null, p_lng float8 default null)
returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('rider');
  update riders set is_online = p_online, lat = coalesce(p_lat, lat), lng = coalesce(p_lng, lng)
  where profile_id = auth.uid();
  if not found then raise exception 'Add your rider details first'; end if;
end $$;

-- Orders that are packed and waiting for a rider (only while I am online), nearest store first
create or replace function public.open_jobs(p_lat float8 default null, p_lng float8 default null)
returns table (order_id bigint, store_name text, store_area text, store_address text,
               to_store_km numeric, trip_km numeric, drop_address text, items int,
               pay numeric, cash_to_collect numeric, waiting_min int)
language sql stable security definer set search_path = public as $$
  select o.id, s.name, s.area, s.address,
         km_between(coalesce(p_lat, r.lat), coalesce(p_lng, r.lng), s.lat, s.lng),
         o.distance_km, o.address,
         (select sum(qty)::int from order_items oi where oi.order_id = o.id),
         o.delivery_fee, o.total,
         (extract(epoch from now() - o.updated_at) / 60)::int
  from riders r
  join orders o on o.status = 'ready' and o.rider_id is null
  join stores s on s.id = o.store_id
  where r.profile_id = auth.uid() and r.is_online
  order by km_between(coalesce(p_lat, r.lat), coalesce(p_lng, r.lng), s.lat, s.lng) nulls last, o.updated_at
$$;

-- First rider to tap "Accept" gets the job (the WHERE makes it safe if two tap together)
create or replace function public.take_job(p_order bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('rider');
  if not exists (select 1 from riders where profile_id = auth.uid()) then
    raise exception 'Add your rider details first';
  end if;
  if exists (select 1 from orders where rider_id = auth.uid() and status in ('assigned','picked_up')) then
    raise exception 'Finish your current delivery first';
  end if;
  update orders set rider_id = auth.uid(), status = 'assigned'
  where id = p_order and status = 'ready' and rider_id is null;
  if not found then raise exception 'Another rider already took this order'; end if;
end $$;

-- The rider moves the order on: picked_up -> delivered (cash collected)
create or replace function public.rider_set_status(p_order bigint, p_status text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('rider');
  if p_status not in ('picked_up','delivered') then
    raise exception 'A rider cannot set an order to "%"', p_status;
  end if;
  update orders set status = p_status where id = p_order and rider_id = auth.uid();
  if not found then raise exception 'Order not found'; end if;
end $$;

create or replace function public.rider_trips() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', o.id, 'store_name', s.name, 'drop_address', o.address, 'pay', o.delivery_fee,
           'cash', o.total, 'delivered_at', o.delivered_at, 'stars', rt.rider_stars)
         order by o.delivered_at desc), '[]')
  from orders o
  join stores s on s.id = o.store_id
  left join ratings rt on rt.order_id = o.id
  where o.rider_id = auth.uid() and o.status = 'delivered'
$$;

-- ---------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------
alter table public.stores               enable row level security;
alter table public.store_hours          enable row level security;
alter table public.products             enable row level security;
alter table public.price_history        enable row level security;
alter table public.riders               enable row level security;
alter table public.addresses            enable row level security;
alter table public.cart_items           enable row level security;
alter table public.orders               enable row level security;
alter table public.order_items          enable row level security;
alter table public.order_status_history enable row level security;
alter table public.ratings              enable row level security;

-- Stores and their products are public to every logged-in user; changes go through the functions above
create policy "read stores"   on public.stores        for select to authenticated using (true);
create policy "read hours"    on public.store_hours   for select to authenticated using (true);
create policy "read products" on public.products      for select to authenticated using (true);
create policy "read prices"   on public.price_history for select to authenticated using (true);

create policy "own rider row" on public.riders     for select to authenticated using (profile_id = auth.uid());
create policy "own addresses" on public.addresses  for all to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());
create policy "own cart"      on public.cart_items for all to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

-- An order is seen only by its customer, its store's owner and its rider
create policy "order parties" on public.orders for select to authenticated
  using (customer_id = auth.uid() or rider_id = auth.uid()
         or store_id in (select id from public.stores where owner_id = auth.uid()));
create policy "order items of my orders" on public.order_items for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id));
create policy "timeline of my orders" on public.order_status_history for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id));
create policy "ratings of my orders" on public.ratings for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id));

-- Internal helpers stay internal
revoke execute on function public.require_role(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- Grants (new Supabase projects need them; RLS still decides the rows)
-- ---------------------------------------------------------------------
grant select on public.stores, public.store_hours, public.products, public.price_history, public.riders,
                public.orders, public.order_items, public.order_status_history, public.ratings
  to authenticated;
grant select, insert, update, delete on public.addresses, public.cart_items to authenticated;
grant usage, select on all sequences in schema public to authenticated;

select 'Zaiqa shop + rider tables are ready' as result;
