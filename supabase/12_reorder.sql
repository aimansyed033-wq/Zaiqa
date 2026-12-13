-- =====================================================================
-- Zaiqa 12: "Order again" — puts an old order's items back in the cart.
-- Items the store no longer sells, or has run out of, are skipped (and named).
-- If stock is lower than last time, the smaller amount is added.
-- Run AFTER 11_one_account.sql. Safe to run again.
-- =====================================================================

create or replace function public.reorder(p_order bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid     uuid := auth.uid();
  v_store   int;
  v_added   int := 0;
  v_skipped text[] := '{}';
  r         record;
begin
  if v_uid is null then raise exception 'Please log in first'; end if;
  select store_id into v_store from orders where id = p_order and customer_id = v_uid;
  if v_store is null then raise exception 'Order not found'; end if;

  -- The cart holds one store at a time: start fresh
  delete from cart_items where profile_id = v_uid;

  for r in
    select oi.name, oi.qty, p.id as product_id, p.stock, p.is_available, p.store_id
    from order_items oi left join products p on p.id = oi.product_id
    where oi.order_id = p_order
  loop
    if r.product_id is null or not r.is_available or r.stock < 1 or r.store_id <> v_store then
      v_skipped := v_skipped || r.name;
    else
      insert into cart_items (profile_id, product_id, qty)
      values (v_uid, r.product_id, least(r.qty, r.stock, 50))
      on conflict (profile_id, product_id) do update set qty = least(cart_items.qty + excluded.qty, r.stock, 50);
      v_added := v_added + 1;
    end if;
  end loop;

  return jsonb_build_object('added', v_added, 'skipped', to_jsonb(v_skipped));
end $$;

revoke execute on function public.reorder(bigint) from public, anon;
grant execute on function public.reorder(bigint) to authenticated;

select 'Zaiqa "Order again" is ready' as done;
