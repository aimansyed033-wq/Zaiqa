-- =====================================================================
-- Zaiqa 13: Health & diet + Edit profile + profile photo (from the second design)
--   * health conditions / allergies the user types in themselves
--     (a typed allergy is matched against the dish's ingredient names and aliases)
--   * phone + address/location on the profile (Edit profile screen)
--   * a profile picture, like WhatsApp
-- Run AFTER 12_reorder.sql. Safe to run again.
-- =====================================================================

-- ---------- tables ----------
alter table public.profiles add column if not exists address text;
alter table public.profiles add column if not exists lat double precision;
alter table public.profiles add column if not exists lng double precision;

create table if not exists public.profile_custom_health (
  id          bigserial primary key,
  profile_id  uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  kind        text not null check (kind in ('condition','allergy')),
  name        text not null check (length(trim(name)) between 2 and 40),
  created_at  timestamptz not null default now()
);
create unique index if not exists profile_custom_health_uniq
  on public.profile_custom_health (profile_id, kind, lower(name));

alter table public.profile_custom_health enable row level security;
drop policy if exists "own custom health" on public.profile_custom_health;
create policy "own custom health" on public.profile_custom_health for all to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());
grant select, insert, update, delete on public.profile_custom_health to authenticated;
grant usage, select on sequence public.profile_custom_health_id_seq to authenticated;

-- ---------- health check: same as before + typed allergies ----------
create or replace function public.dish_health(p_dish int, p_profile uuid,
                                              out status text, out warnings text[])
language plpgsql stable security definer set search_path = public as $$
declare
  v_avoid  boolean;
  v_kcal   numeric;
  v_target int;
  v_custom text[];
begin
  status := 'fit';
  warnings := '{}';
  if p_profile is null then return; end if;

  select coalesce(bool_or(g.severity = 'avoid'), false),
         coalesce(array_agg(g.cond || ': ' || g.message || ' (' || g.ings || ')' order by g.severity, g.cond), '{}')
    into v_avoid, warnings
  from (
    select hc.name as cond, cr.severity, cr.message, string_agg(distinct i.name, ', ') as ings
    from profile_conditions pc
    join health_conditions hc on hc.id = pc.condition_id
    join condition_rules cr   on cr.condition_id = pc.condition_id
    join ingredient_tags it   on it.tag_id = cr.tag_id
    join dish_ingredients di  on di.ingredient_id = it.ingredient_id and di.dish_id = p_dish
    join ingredients i        on i.id = di.ingredient_id
    where pc.profile_id = p_profile
      and (hc.kind = 'allergy' or di.grams >= 10)   -- a pinch of sugar is not a warning; any allergen is
    group by hc.name, cr.severity, cr.message
  ) g;

  -- Allergies the user typed: any ingredient whose name (or Urdu/English alias) contains the word
  select array_agg(format('Allergy (%s): this dish has %s', x.allergy, x.ings) order by x.allergy)
    into v_custom
  from (
    select c.name as allergy, string_agg(distinct i.name, ', ') as ings
    from profile_custom_health c
    join dish_ingredients di on di.dish_id = p_dish
    join ingredients i       on i.id = di.ingredient_id
    where c.profile_id = p_profile and c.kind = 'allergy'
      and (lower(i.name) like '%' || lower(trim(c.name)) || '%'
           or exists (select 1 from ingredient_aliases a
                      where a.ingredient_id = i.id and a.alias like '%' || lower(trim(c.name)) || '%'))
    group by c.name
  ) x;
  if v_custom is not null then
    warnings := v_custom || warnings;
    v_avoid := true;
  end if;

  if v_avoid then status := 'avoid';
  elsif cardinality(warnings) > 0 then status := 'careful';
  end if;

  -- Diet plan: one serving should not eat more than 40% of the day's target
  select round(n.total_kcal / d.serves), pr.daily_calorie_target
    into v_kcal, v_target
  from dishes d
  join v_dish_nutrition n on n.dish_id = d.id
  cross join profiles pr
  where d.id = p_dish and pr.id = p_profile;

  if v_kcal > v_target * 0.4 then
    warnings := warnings || format('Calories: one serving is %s kcal, more than 40%% of your %s kcal day', v_kcal, v_target);
    if status = 'fit' then status := 'careful'; end if;
  end if;
end $$;

-- ---------- health profile now also returns the typed items ----------
create or replace function public.get_profile() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', p.id,
    'full_name', p.full_name,
    'target', p.daily_calorie_target,
    'selected', coalesce((select jsonb_agg(pc.condition_id) from profile_conditions pc where pc.profile_id = p.id), '[]'),
    'options', (select jsonb_agg(jsonb_build_object('id', h.id, 'name', h.name, 'kind', h.kind) order by h.kind desc, h.id)
                from health_conditions h),
    'custom', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'kind', c.kind) order by c.created_at)
                        from profile_custom_health c where c.profile_id = p.id), '[]')
  )
  from profiles p
  where p.id = auth.uid()
$$;

-- Add a typed condition/allergy. If it is one we already know (e.g. "diabetes"),
-- the known one is ticked instead, so its full rules apply.
create or replace function public.add_custom_health(p_kind text, p_name text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid  uuid := auth.uid();
  v_name text := initcap(trim(p_name));
  v_known smallint;
begin
  if v_uid is null then raise exception 'Please log in first'; end if;
  if p_kind not in ('condition','allergy') then raise exception 'Choose condition or allergy'; end if;
  if length(coalesce(v_name, '')) < 2 then raise exception 'Type at least 2 letters'; end if;

  select id into v_known from health_conditions where lower(name) = lower(v_name);
  if v_known is not null then
    insert into profile_conditions (profile_id, condition_id) values (v_uid, v_known) on conflict do nothing;
    return jsonb_build_object('known', true, 'id', v_known);
  end if;

  insert into profile_custom_health (profile_id, kind, name) values (v_uid, p_kind, v_name)
  on conflict do nothing;
  return jsonb_build_object('known', false);
end $$;

create or replace function public.remove_custom_health(p_id bigint) returns void
language sql security definer set search_path = public as $$
  delete from profile_custom_health where id = p_id and profile_id = auth.uid();
$$;

-- ---------- Edit profile: name, phone, address ----------
create or replace function public.save_account(p_full_name text, p_phone text, p_address text,
                                               p_lat float8 default null, p_lng float8 default null) returns void
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Please log in first'; end if;
  if length(trim(coalesce(p_full_name, ''))) < 2 then raise exception 'Enter your name'; end if;
  update profiles
     set full_name = trim(p_full_name),
         phone     = nullif(trim(p_phone), ''),
         address   = nullif(trim(p_address), ''),
         lat       = p_lat,
         lng       = p_lng
   where id = v_uid;
end $$;

-- ---------- profile picture ----------
alter table public.profiles add column if not exists avatar_url text;

-- Account details, now with the profile picture
create or replace function public.get_account() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'full_name', p.full_name,
    'phone', p.phone,
    'email', u.email,
    'avatar_url', p.avatar_url,
    'address', coalesce(p.address, (select a.address from addresses a where a.profile_id = p.id order by a.used_at desc limit 1)),
    'lat', coalesce(p.lat, (select a.lat from addresses a where a.profile_id = p.id order by a.used_at desc limit 1)),
    'lng', coalesce(p.lng, (select a.lng from addresses a where a.profile_id = p.id order by a.used_at desc limit 1))
  )
  from profiles p
  join auth.users u on u.id = p.id
  where p.id = auth.uid()
$$;

-- Set or remove (null) my profile picture
create or replace function public.set_avatar(p_url text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  update profiles set avatar_url = nullif(trim(p_url), '') where id = auth.uid();
end $$;

-- ---------- who may call these: only logged-in users ----------
revoke all on function public.add_custom_health(text, text), public.remove_custom_health(bigint),
                       public.get_account(), public.save_account(text, text, text, float8, float8),
                       public.set_avatar(text) from public, anon;
grant execute on function public.add_custom_health(text, text), public.remove_custom_health(bigint),
                          public.get_account(), public.save_account(text, text, text, float8, float8),
                          public.set_avatar(text) to authenticated;

select 'Zaiqa Health & diet, Edit profile and profile photo are ready' as result;
