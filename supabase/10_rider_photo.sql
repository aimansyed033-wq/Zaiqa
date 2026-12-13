-- =====================================================================
-- Zaiqa 10: a profile photo for every rider.
-- The customer sees it when choosing a rider and on the order screen.
-- Run AFTER 09_store_history.sql. Safe to run again.
-- =====================================================================

alter table public.riders add column if not exists photo_url text;

-- Register / edit rider details, now with the photo
create or replace function public.register_rider(p jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_role('rider');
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

-- My rider profile, now with the photo
create or replace function public.my_rider() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'name', p.full_name, 'phone', r.phone, 'vehicle', r.vehicle, 'vehicle_no', r.vehicle_no,
    'city', r.city, 'is_online', r.is_online, 'photo_url', r.photo_url,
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

-- One order (the rider part now has the photo)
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
                                          'vehicle_no', r.vehicle_no, 'photo_url', r.photo_url)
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

-- Riders' fare offers (now with each rider's photo)
create or replace function public.order_offers(p_order bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'rider_id', ro.rider_id, 'name', p.full_name, 'vehicle', r.vehicle, 'photo_url', r.photo_url, 'fare', ro.fare,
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

select 'Zaiqa rider photos are ready' as result;
