-- =====================================================================
-- Zaiqa 08: riders send fare offers, the customer chooses one,
--           and customers rate the store and the rider (with a comment).
-- Run AFTER 07_shop_rider.sql. Safe to run again.
-- =====================================================================

-- One offer per rider per order. The fare is what the rider wants for this delivery.
create table if not exists public.rider_offers (
  order_id    bigint not null references public.orders(id) on delete cascade,
  rider_id    uuid   not null references public.profiles(id) on delete cascade,
  fare        numeric(7,2) not null check (fare between 20 and 2000),
  created_at  timestamptz not null default now(),
  primary key (order_id, rider_id)
);
alter table public.rider_offers enable row level security;
-- No direct table access: everything goes through the functions below.

-- Is this rider busy with another delivery?
create or replace function public.rider_busy(p_rider uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from orders where rider_id = p_rider and status in ('assigned','picked_up'))
$$;

-- Average stars and number of ratings of a rider
create or replace function public.rider_stars(p_rider uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('rating', round(avg(rt.rider_stars), 1),
                            'ratings', count(rt.rider_stars),
                            'trips', (select count(*) from orders where rider_id = p_rider and status = 'delivered'))
  from orders o join ratings rt on rt.order_id = o.id
  where o.rider_id = p_rider
$$;

-- RIDER: send (or change) my fare for a packed order. No fare = the store's delivery fee.
create or replace function public.make_offer(p_order bigint, p_fare numeric default null) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_fee numeric;
begin
  perform require_role('rider');
  if not exists (select 1 from riders where profile_id = auth.uid() and is_online) then
    raise exception 'Go online to send offers';
  end if;
  if rider_busy(auth.uid()) then raise exception 'Finish your current delivery first'; end if;
  select delivery_fee into v_fee from orders where id = p_order and status = 'ready' and rider_id is null;
  if not found then raise exception 'This order already has a rider'; end if;
  if p_fare is not null and (p_fare < 20 or p_fare > 2000) then
    raise exception 'Fare must be between Rs 20 and Rs 2000';
  end if;
  insert into rider_offers (order_id, rider_id, fare) values (p_order, auth.uid(), coalesce(p_fare, v_fee))
  on conflict (order_id, rider_id) do update set fare = excluded.fare, created_at = now();
end $$;

-- RIDER: take my offer back
create or replace function public.withdraw_offer(p_order bigint) returns void
language sql security definer set search_path = public as $$
  delete from rider_offers where order_id = p_order and rider_id = auth.uid()
$$;

-- Offers on an order. The customer sees every offer (still-free riders only); a rider sees only their own.
create or replace function public.order_offers(p_order bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'rider_id', ro.rider_id, 'name', p.full_name, 'vehicle', r.vehicle, 'fare', ro.fare,
           'to_store_km', km_between(r.lat, r.lng, s.lat, s.lng), 'mine', ro.rider_id = auth.uid(),
           'at', ro.created_at) || rider_stars(ro.rider_id)
         order by ro.fare, ro.created_at), '[]')
  from rider_offers ro
  join orders o on o.id = ro.order_id
  join stores s on s.id = o.store_id
  join profiles p on p.id = ro.rider_id
  join riders r on r.profile_id = ro.rider_id
  where ro.order_id = p_order
    and o.status = 'ready' and o.rider_id is null
    and (o.customer_id = auth.uid() or ro.rider_id = auth.uid())
    and not rider_busy(ro.rider_id)
$$;

-- CUSTOMER: choose a rider. Their fare becomes the delivery fee, and the order is theirs.
create or replace function public.choose_offer(p_order bigint, p_rider uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_fare numeric;
begin
  perform 1 from orders where id = p_order and customer_id = auth.uid() and status = 'ready' and rider_id is null
  for update;
  if not found then raise exception 'This order already has a rider'; end if;
  select fare into v_fare from rider_offers where order_id = p_order and rider_id = p_rider;
  if not found then raise exception 'That rider took the offer back. Choose another one.'; end if;
  if rider_busy(p_rider) then raise exception 'That rider just took another order. Choose another one.'; end if;
  update orders set rider_id = p_rider, delivery_fee = v_fare, status = 'assigned' where id = p_order;
  delete from rider_offers where order_id = p_order;
end $$;

-- The old "first rider to tap gets it" now just sends an offer at the store's fee
create or replace function public.take_job(p_order bigint) returns void
language sql security definer set search_path = public as $$
  select make_offer(p_order, null)
$$;

-- Jobs list for riders, now with my offer and how many riders have offered
drop function if exists public.open_jobs(float8, float8);
create or replace function public.open_jobs(p_lat float8 default null, p_lng float8 default null)
returns table (order_id bigint, store_name text, store_area text, store_address text,
               to_store_km numeric, trip_km numeric, drop_address text, items int,
               pay numeric, cash_to_collect numeric, waiting_min int, my_offer numeric, offers int)
language sql stable security definer set search_path = public as $$
  select o.id, s.name, s.area, s.address,
         km_between(coalesce(p_lat, r.lat), coalesce(p_lng, r.lng), s.lat, s.lng),
         o.distance_km, o.address,
         (select sum(qty)::int from order_items oi where oi.order_id = o.id),
         o.delivery_fee, o.total,
         (extract(epoch from now() - o.updated_at) / 60)::int,
         (select fare from rider_offers ro where ro.order_id = o.id and ro.rider_id = auth.uid()),
         (select count(*)::int from rider_offers ro where ro.order_id = o.id)
  from riders r
  join orders o on o.status = 'ready' and o.rider_id is null
  join stores s on s.id = o.store_id
  where r.profile_id = auth.uid() and r.is_online
  order by km_between(coalesce(p_lat, r.lat), coalesce(p_lng, r.lng), s.lat, s.lng) nulls last, o.updated_at
$$;

-- Rating: a blank comment no longer wipes an earlier one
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
                                       rider_stars = excluded.rider_stars,
                                       comment = coalesce(excluded.comment, ratings.comment);
end $$;

-- My rating of one order (to fill the form again)
create or replace function public.my_rating(p_order bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('store_stars', rt.store_stars, 'rider_stars', rt.rider_stars, 'comment', rt.comment)
  from ratings rt join orders o on o.id = rt.order_id
  where rt.order_id = p_order and o.customer_id = auth.uid()
$$;

-- Reviews of a store (anyone can read them; only the first name is shown)
create or replace function public.store_reviews(p_store int) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'rating', round(avg(rt.store_stars), 1),
    'count', count(*),
    'stars', jsonb_build_object('5', count(*) filter (where rt.store_stars = 5), '4', count(*) filter (where rt.store_stars = 4),
                                '3', count(*) filter (where rt.store_stars = 3), '2', count(*) filter (where rt.store_stars = 2),
                                '1', count(*) filter (where rt.store_stars = 1)),
    'latest', coalesce((select jsonb_agg(x order by x->>'at' desc) from (
        select jsonb_build_object('stars', r2.store_stars, 'comment', r2.comment, 'at', r2.created_at,
                                  'name', split_part(coalesce(p.full_name, 'Customer'), ' ', 1)) x
        from ratings r2 join orders o2 on o2.id = r2.order_id join profiles p on p.id = o2.customer_id
        where o2.store_id = p_store and r2.comment is not null
        order by r2.created_at desc limit 20) q), '[]'))
  from ratings rt join orders o on o.id = rt.order_id
  where o.store_id = p_store
$$;

-- Trips of a rider, now with the customer's comment
create or replace function public.rider_trips() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', o.id, 'store_name', s.name, 'drop_address', o.address, 'pay', o.delivery_fee,
           'cash', o.total, 'delivered_at', o.delivered_at, 'stars', rt.rider_stars, 'comment', rt.comment)
         order by o.delivered_at desc), '[]')
  from orders o
  join stores s on s.id = o.store_id
  left join ratings rt on rt.order_id = o.id
  where o.rider_id = auth.uid() and o.status = 'delivered'
$$;

revoke execute on function public.rider_busy(uuid) from public, anon, authenticated;

select 'Zaiqa fare offers + ratings are ready' as result;
