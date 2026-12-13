-- =====================================================================
-- Zaiqa 09: order history for the store owner.
-- Run AFTER 08_offers_ratings.sql. Safe to run again.
-- =====================================================================

-- Finished orders of my store (delivered / rejected / cancelled), newest first.
-- p_status: null = all finished. p_before: load older pages (send the last created_at you have).
create or replace function public.shop_history(p_status text default null, p_before timestamptz default null, p_limit int default 40)
returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by (x->>'created_at')::timestamptz desc), '[]')
  from (
    select jsonb_build_object(
             'id', o.id, 'status', o.status, 'created_at', o.created_at, 'delivered_at', o.delivered_at,
             'subtotal', o.subtotal, 'delivery_fee', o.delivery_fee, 'total', o.total,
             'customer', c.full_name, 'address', o.address, 'rider', rp.full_name,
             'items', (select coalesce(sum(qty), 0) from order_items oi where oi.order_id = o.id),
             'stars', rt.store_stars, 'comment', rt.comment) x
    from orders o
    join profiles c       on c.id = o.customer_id
    left join profiles rp on rp.id = o.rider_id
    left join ratings rt  on rt.order_id = o.id
    where o.store_id = my_store_id()
      and o.status in ('delivered','rejected','cancelled')
      and (p_status is null or o.status = p_status)
      and (p_before is null or o.created_at < p_before)
    order by o.created_at desc
    limit least(greatest(p_limit, 1), 100)
  ) q
$$;

-- One row per day (Pakistan time) for the last p_days days: orders, delivered, sales (items only).
create or replace function public.shop_days(p_days int default 30)
returns table (day date, orders int, delivered int, rejected int, cancelled int, sales numeric)
language sql stable security definer set search_path = public as $$
  select (o.created_at at time zone 'Asia/Karachi')::date as day,
         count(*)::int,
         count(*) filter (where o.status = 'delivered')::int,
         count(*) filter (where o.status = 'rejected')::int,
         count(*) filter (where o.status = 'cancelled')::int,
         coalesce(sum(o.subtotal) filter (where o.status = 'delivered'), 0)
  from orders o
  where o.store_id = my_store_id()
    and o.status in ('delivered','rejected','cancelled')
    and o.created_at > now() - make_interval(days => least(greatest(p_days, 1), 365))
  group by 1
  order by 1 desc
$$;

select 'Zaiqa store history is ready' as result;
