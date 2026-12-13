-- =====================================================================
-- Zaiqa 11: ONE account for everything.
-- Every account is a customer. From the profile, the same account can
-- also become a rider (adds a riders row) or open a store (adds a stores row).
-- Nothing is deleted or moved: old rider/store accounts keep working.
-- Also: delete_my_account() for the "Delete account" setting.
-- Run AFTER 10_rider_photo.sql. Safe to run again.
-- =====================================================================

-- Which sides does this account have? customer = everyone who is logged in.
create or replace function public.has_side(p_side text) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and case p_side
    when 'customer' then true
    when 'rider'    then exists (select 1 from riders where profile_id = auth.uid())
    when 'shop'     then exists (select 1 from stores where owner_id = auth.uid())
    else false end
$$;

-- Old checks now ask "does this account have that side?" instead of "is it that one role?"
create or replace function public.require_role(p_role text) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if not has_side(p_role) then
    raise exception 'This is only for % accounts', p_role;
  end if;
end $$;

-- my_role() is still used by order_detail ("can a rider see this open job?")
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select case when has_side('rider') then 'rider'
              when has_side('shop')  then 'shop'
              else 'customer' end
$$;

-- Becoming a rider: any logged-in account can register (this creates the riders row)
create or replace function public.register_rider(p jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if coalesce(trim(p->>'phone'), '') = '' then raise exception 'Phone number is required'; end if;
  insert into riders (profile_id, phone, vehicle, vehicle_no, city, photo_url)
  values (auth.uid(), trim(p->>'phone'), coalesce(nullif(p->>'vehicle', ''), 'Bike'),
          nullif(upper(trim(p->>'vehicle_no')), ''), coalesce(initcap(nullif(trim(p->>'city'), '')), 'Lahore'),
          nullif(p->>'photo_url', ''))
  on conflict (profile_id) do update
    set phone = excluded.phone, vehicle = excluded.vehicle, vehicle_no = excluded.vehicle_no, city = excluded.city,
        -- no "photo_url" key = keep the old photo
        photo_url = case when p ? 'photo_url' then excluded.photo_url else riders.photo_url end;
  if nullif(trim(p->>'full_name'), '') is not null then
    update profiles set full_name = trim(p->>'full_name') where id = auth.uid();
  end if;
end $$;

-- Opening a store: any logged-in account can register one store
create or replace function public.register_store(p jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_id     int;
  v_opens  time := coalesce(nullif(p->>'opens', '')::time, '09:00');
  v_closes time := coalesce(nullif(p->>'closes', '')::time, '23:00');
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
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

-- My sides, for the profile screen: {"rider": true, "shop": false}
create or replace function public.my_sides() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('rider', has_side('rider'), 'shop', has_side('shop'))
$$;

-- Delete account: removes ONLY the caller's own login.
-- Profile, meals, scans, cart, orders, store and rider rows go with it (on delete cascade).
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  delete from auth.users where id = auth.uid();
end $$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
grant execute on function public.my_sides() to authenticated;
