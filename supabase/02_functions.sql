-- =====================================================================
-- ZAIQA · 02 · FUNCTIONS & TRIGGERS
-- The app calls these with supabase.rpc('<name>', {...}).
-- AI only detects things; SQL stores, matches, calculates and warns.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------

-- Ingredient names are stored neatly ('  green CHILLI ' -> 'Green Chilli')
create or replace function public.trg_ingredient_clean() returns trigger
language plpgsql as $$
begin
  new.name := initcap(regexp_replace(trim(new.name), '\s+', ' ', 'g'));
  return new;
end $$;
create trigger ingredient_clean before insert or update of name on public.ingredients
for each row execute function public.trg_ingredient_clean();

-- Every ingredient is findable by its own name through the alias table
create or replace function public.trg_ingredient_self_alias() returns trigger
language plpgsql as $$
begin
  insert into public.ingredient_aliases (alias, ingredient_id)
  values (lower(new.name), new.id)
  on conflict (alias) do nothing;
  return new;
end $$;
create trigger ingredient_self_alias after insert on public.ingredients
for each row execute function public.trg_ingredient_self_alias();

-- Calories of a diary entry are calculated by the database, never sent by the app
create or replace function public.trg_meal_kcal() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  select round(n.total_kcal / d.serves * new.servings, 1)
    into new.kcal
  from dishes d join v_dish_nutrition n on n.dish_id = d.id
  where d.id = new.dish_id;
  new.kcal := coalesce(new.kcal, 0);
  return new;
end $$;
create trigger meal_kcal before insert or update of dish_id, servings on public.meal_logs
for each row execute function public.trg_meal_kcal();

-- New sign-up -> profile row
create or replace function public.trg_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, full_name)
  values (new.id, coalesce(nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
                           split_part(new.email, '@', 1), 'Friend'))
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.trg_new_user();

-- ---------------------------------------------------------------------
-- Internal helpers (not callable from the app)
-- ---------------------------------------------------------------------

-- Finds an ingredient by name/alias; creates it (source='ai', unverified) if new.
-- p = {name, kcal_per_100g?, protein_g?, carbs_g?, fat_g?, price_per_kg?, tags?: [codes]}
create or replace function public.resolve_ingredient(p jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_key text := lower(regexp_replace(trim(coalesce(p->>'name', '')), '\s+', ' ', 'g'));
  v_id  int;
begin
  if v_key = '' then return null; end if;

  select ingredient_id into v_id from ingredient_aliases where alias = v_key;
  -- simple plural forms: 'onions' -> 'onion', 'tomatoes' -> 'tomato'
  if v_id is null and v_key like '%es' then
    select ingredient_id into v_id from ingredient_aliases where alias = left(v_key, -2);
  end if;
  if v_id is null and v_key like '%s' then
    select ingredient_id into v_id from ingredient_aliases where alias = left(v_key, -1);
  end if;
  if v_id is not null then return v_id; end if;

  insert into ingredients (name, kcal_per_100g, protein_g, carbs_g, fat_g, price_per_kg, source, is_verified)
  values (v_key,
          least(greatest(coalesce(try_num(p->>'kcal_per_100g'), 0), 0), 900),
          coalesce(try_num(p->>'protein_g'), 0),
          coalesce(try_num(p->>'carbs_g'), 0),
          coalesce(try_num(p->>'fat_g'), 0),
          coalesce(try_num(p->>'price_per_kg'), 0),
          'ai', false)
  returning id into v_id;

  insert into ingredient_tags (ingredient_id, tag_id)
  select v_id, t.id
  from nutrient_tags t
  where t.code in (select jsonb_array_elements_text(
                     case when jsonb_typeof(p->'tags') = 'array' then p->'tags' else '[]'::jsonb end))
  on conflict do nothing;

  return v_id;
end $$;

-- Inserts a whole dish (used by the seed data AND by AI scans — same path).
-- Returns the existing id if a dish with that name is already stored.
create or replace function public.insert_dish(p jsonb, p_source text, p_user uuid, p_image_url text default null)
returns int
language plpgsql security definer set search_path = public as $$
declare
  v_name  text := initcap(regexp_replace(trim(coalesce(p->>'name', '')), '\s+', ' ', 'g'));
  v_id    int;
  v_cat   smallint;
  v_color text;
  v_ing   jsonb;
  v_ing_id int;
  v_step  text;
  v_n     int := 0;
  v_sub   jsonb;
begin
  if v_name = '' then raise exception 'Dish name is required'; end if;

  select id into v_id from dishes where lower(name) = lower(v_name);
  if v_id is not null then
    if p_image_url is not null then
      update dishes set image_url = coalesce(image_url, p_image_url) where id = v_id;
    end if;
    return v_id;
  end if;

  select id, color into v_cat, v_color from categories where lower(name) = lower(coalesce(p->>'category', ''));
  if v_cat is null then
    select id, color into v_cat, v_color from categories where name = 'Salan';
  end if;

  insert into dishes (name, urdu_name, category_id, meal_type, emoji, color, minutes, serves,
                      outside_price_pkr, image_url, youtube_url, source, is_verified, created_by)
  values (
    v_name,
    nullif(trim(p->>'urdu_name'), ''),
    v_cat,
    case when p->>'meal_type' in ('Breakfast','Lunch','Dinner','Snack','Dessert') then p->>'meal_type' else 'Lunch' end,
    coalesce(nullif(trim(p->>'emoji'), ''), '🍽️'),
    case when p->>'color' in ('green','blue','purple','peach','pink','yellow') then p->>'color' else coalesce(v_color, 'peach') end,
    greatest(coalesce(try_num(p->>'minutes'), 30)::int, 1),
    greatest(coalesce(try_num(p->>'serves'), 2)::int, 1),
    try_num(p->>'outside_price_pkr'),
    p_image_url,
    'https://www.youtube.com/results?search_query=' || replace(v_name, ' ', '+') || '+recipe',
    p_source,
    p_source = 'seed',
    p_user)
  returning id into v_id;

  for v_ing in select * from jsonb_array_elements(coalesce(p->'ingredients', '[]')) loop
    v_ing_id := resolve_ingredient(v_ing);
    continue when v_ing_id is null;
    insert into dish_ingredients (dish_id, ingredient_id, grams, display_qty, is_optional)
    values (v_id, v_ing_id, greatest(coalesce(try_num(v_ing->>'grams'), 10), 1), nullif(trim(v_ing->>'qty'), ''),
            coalesce(v_ing->>'optional', 'false') in ('true', 't', '1'))
    on conflict (dish_id, ingredient_id) do update set grams = dish_ingredients.grams + excluded.grams;
  end loop;

  for v_step in select jsonb_array_elements_text(coalesce(p->'steps', '[]')) loop
    continue when trim(v_step) = '';
    v_n := v_n + 1;
    insert into dish_steps (dish_id, step_no, instruction) values (v_id, v_n, trim(v_step));
  end loop;

  for v_sub in select * from jsonb_array_elements(coalesce(p->'substitutes', '[]')) loop
    continue when coalesce(trim(v_sub->>'substitute'), '') = '';
    v_ing_id := resolve_ingredient(jsonb_build_object('name', v_sub->>'ingredient'));
    continue when v_ing_id is null;
    insert into substitutes (ingredient_id, substitute, note)
    values (v_ing_id, trim(v_sub->>'substitute'), nullif(trim(v_sub->>'note'), ''))
    on conflict do nothing;
  end loop;

  return v_id;
end $$;

-- ---------------------------------------------------------------------
-- Health check: is this dish Fit / Careful / Avoid for this person?
-- ---------------------------------------------------------------------
create or replace function public.dish_health(p_dish int, p_profile uuid,
                                              out status text, out warnings text[])
language plpgsql stable security definer set search_path = public as $$
declare
  v_avoid  boolean;
  v_kcal   numeric;
  v_target int;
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

-- ---------------------------------------------------------------------
-- RPCs used by the app
-- ---------------------------------------------------------------------

-- Home list / search / category filter / favourites
create or replace function public.list_dishes(p_search text default null,
                                              p_category text default null,
                                              p_favorites boolean default false)
returns table (id int, name text, urdu_name text, emoji text, color text, image_url text,
               category text, meal_type text, kcal int, minutes int, source text,
               health text, is_favorite boolean)
language sql stable security definer set search_path = public as $$
  select d.id, d.name, d.urdu_name, d.emoji, d.color, d.image_url,
         c.name, d.meal_type,
         round(n.total_kcal / d.serves)::int, d.minutes, d.source,
         (dish_health(d.id, auth.uid())).status,
         exists (select 1 from favorites f where f.dish_id = d.id and f.profile_id = auth.uid())
  from dishes d
  join v_dish_nutrition n on n.dish_id = d.id
  left join categories c  on c.id = d.category_id
  where (p_search is null or trim(p_search) = ''
         or d.name ilike '%' || trim(p_search) || '%'
         or d.urdu_name ilike '%' || trim(p_search) || '%'
         or exists (select 1 from dish_ingredients di join ingredient_aliases a on a.ingredient_id = di.ingredient_id
                    where di.dish_id = d.id and a.alias = lower(trim(p_search))))
    and (p_category is null or c.name = p_category)
    and (not p_favorites or exists (select 1 from favorites f where f.dish_id = d.id and f.profile_id = auth.uid()))
  order by d.source = 'ai' desc, d.created_at desc, d.name
$$;

-- Full recipe page. p_have = ingredient ids the user has (from a scan), optional.
create or replace function public.get_dish(p_dish int, p_have int[] default null)
returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', d.id, 'name', d.name, 'urdu_name', d.urdu_name,
    'category', c.name, 'meal_type', d.meal_type,
    'emoji', d.emoji, 'color', d.color, 'image_url', d.image_url,
    'minutes', d.minutes, 'serves', d.serves, 'source', d.source, 'is_verified', d.is_verified,
    'youtube_url', d.youtube_url,
    'kcal', round(n.total_kcal / d.serves),
    'grams', round(n.total_grams / d.serves),
    'protein', round(n.total_protein / d.serves),
    'carbs', round(n.total_carbs / d.serves),
    'fat', round(n.total_fat / d.serves),
    'cost_home', round(n.home_cost_pkr),
    'cost_outside', round(d.outside_price_pkr),
    'health', h.status,
    'warnings', to_jsonb(h.warnings),
    'is_favorite', exists (select 1 from favorites f where f.dish_id = d.id and f.profile_id = auth.uid()),
    'ingredients', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', i.id, 'name', i.name,
               'qty', coalesce(di.display_qty, round(di.grams) || ' g'),
               'grams', di.grams, 'is_staple', i.is_staple, 'is_optional', di.is_optional,
               'have', case when p_have is null then null
                            else (i.is_staple or di.is_optional or i.id = any(p_have)) end,
               'substitutes', coalesce((select jsonb_agg(jsonb_build_object('use', s.substitute, 'note', s.note))
                                        from substitutes s where s.ingredient_id = i.id), '[]'))
             order by i.is_staple or di.is_optional, di.grams desc)
      from dish_ingredients di join ingredients i on i.id = di.ingredient_id
      where di.dish_id = d.id), '[]'),
    'steps', coalesce((select jsonb_agg(s.instruction order by s.step_no)
                       from dish_steps s where s.dish_id = d.id), '[]')
  )
  from dishes d
  join v_dish_nutrition n on n.dish_id = d.id
  left join categories c  on c.id = d.category_id
  cross join lateral dish_health(d.id, auth.uid()) h
  where d.id = p_dish
$$;

-- Ingredient scan: stores the scan + the confirmed items, returns their ids.
-- p_items = [{name, kcal_per_100g?, ..., tags?}]
create or replace function public.scan_ingredients(p_image_url text, p_ai jsonb, p_items jsonb)
returns table (ingredient_id int, ingredient_name text, is_new boolean)
language plpgsql security definer set search_path = public as $$
declare
  v_uid  uuid := auth.uid();
  v_scan bigint;
  v_item jsonb;
  v_id   int;
  v_new  boolean;
begin
  if v_uid is null then raise exception 'Please log in first'; end if;

  insert into scans (profile_id, scan_type, image_url, ai_result)
  values (v_uid, 'ingredients', p_image_url, p_ai)
  returning scans.id into v_scan;

  for v_item in select * from jsonb_array_elements(coalesce(p_items, '[]')) loop
    v_new := not exists (select 1 from ingredient_aliases a
                         where a.alias = lower(trim(v_item->>'name')));
    v_id := resolve_ingredient(v_item);
    continue when v_id is null;
    insert into scan_items (scan_id, ingredient_id) values (v_scan, v_id) on conflict do nothing;
    ingredient_id := v_id;
    select i.name into ingredient_name from ingredients i where i.id = v_id;
    is_new := v_new;
    return next;
  end loop;
end $$;

-- "What can I cook?" — dishes you can make now (missing = 0)
-- and dishes just 1..p_max_missing items away. Staples (salt, oil, spices, ginger, garlic,
-- green chilli) are assumed at home; optional garnish never counts as missing.
create or replace function public.find_dishes(p_ingredient_ids int[], p_max_missing int default 3)
returns table (dish_id int, dish_name text, emoji text, color text, image_url text,
               kcal int, minutes int, have_count int, missing_count int,
               missing text[], health text)
language sql stable security definer set search_path = public as $$
  with m as (
    select di.dish_id,
           count(*) filter (where not i.is_staple and not di.is_optional)::int as needed,
           count(*) filter (where not i.is_staple and not di.is_optional
                              and di.ingredient_id = any(p_ingredient_ids))::int as have,
           coalesce(array_agg(i.name order by di.grams desc)
                    filter (where not i.is_staple and not di.is_optional
                              and not di.ingredient_id = any(p_ingredient_ids)), '{}') as missing
    from dish_ingredients di
    join ingredients i on i.id = di.ingredient_id
    group by di.dish_id
  )
  select d.id, d.name, d.emoji, d.color, d.image_url,
         round(n.total_kcal / d.serves)::int, d.minutes,
         m.have, m.needed - m.have, m.missing,
         (dish_health(d.id, auth.uid())).status
  from m
  join dishes d           on d.id = m.dish_id
  join v_dish_nutrition n on n.dish_id = d.id
  where m.have > 0
    and m.needed - m.have <= p_max_missing
  order by m.needed - m.have, m.have desc, d.name
  limit 40
$$;

-- Dish scan: saves what the AI found (after the user confirmed it) and returns the dish id.
create or replace function public.save_ai_dish(p_dish jsonb, p_image_url text default null)
returns int
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_id  int;
begin
  if v_uid is null then raise exception 'Please log in first'; end if;
  v_id := insert_dish(p_dish, 'ai', v_uid, p_image_url);
  insert into scans (profile_id, scan_type, image_url, ai_result, dish_id)
  values (v_uid, 'dish', p_image_url, p_dish, v_id);
  return v_id;
end $$;

-- Meal diary
create or replace function public.log_meal(p_dish int, p_servings numeric default 1)
returns bigint
language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  insert into meal_logs (profile_id, dish_id, servings)
  values (auth.uid(), p_dish, coalesce(p_servings, 1))
  returning id into v_id;
  return v_id;
end $$;

create or replace function public.delete_meal(p_id bigint) returns void
language sql security definer set search_path = public as $$
  delete from meal_logs where id = p_id and profile_id = auth.uid()
$$;

-- Calories left today + today's meals
create or replace function public.today_summary() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'name', p.full_name,
    'target', p.daily_calorie_target,
    'eaten', coalesce(round(sum(ml.kcal)), 0),
    'left', p.daily_calorie_target - coalesce(round(sum(ml.kcal)), 0),
    'meals', coalesce(jsonb_agg(jsonb_build_object(
                'id', ml.id, 'dish_id', d.id, 'name', d.name, 'emoji', d.emoji,
                'color', d.color, 'kcal', round(ml.kcal), 'servings', ml.servings)
              order by ml.created_at) filter (where ml.id is not null), '[]'))
  from profiles p
  left join meal_logs ml on ml.profile_id = p.id and ml.eaten_on = pk_today()
  left join dishes d     on d.id = ml.dish_id
  where p.id = auth.uid()
  group by p.id
$$;

-- Last 7 days: calories per day + macro totals
create or replace function public.weekly_report(p_end date default null) returns jsonb
language sql stable security definer set search_path = public as $$
  with bounds as (
    select coalesce(p_end, pk_today()) as last_day
  ),
  days as (
    select (b.last_day - g)::date as day from bounds b, generate_series(0, 6) g
  ),
  logs as (
    select ml.eaten_on, ml.kcal,
           n.total_protein / d.serves * ml.servings as protein,
           n.total_carbs   / d.serves * ml.servings as carbs,
           n.total_fat     / d.serves * ml.servings as fat
    from meal_logs ml
    join dishes d           on d.id = ml.dish_id
    join v_dish_nutrition n on n.dish_id = ml.dish_id
    where ml.profile_id = auth.uid()
      and ml.eaten_on between (select last_day - 6 from bounds) and (select last_day from bounds)
  )
  select jsonb_build_object(
    'from', (select min(day) from days),
    'to',   (select max(day) from days),
    'target', (select daily_calorie_target from profiles where id = auth.uid()),
    'days', (select jsonb_agg(jsonb_build_object(
                      'date', day,
                      'kcal', coalesce((select round(sum(l.kcal)) from logs l where l.eaten_on = days.day), 0))
                    order by day)
             from days),
    'kcal',    (select coalesce(round(sum(kcal)), 0)    from logs),
    'protein', (select coalesce(round(sum(protein)), 0) from logs),
    'carbs',   (select coalesce(round(sum(carbs)), 0)   from logs),
    'fat',     (select coalesce(round(sum(fat)), 0)     from logs),
    'meals',   (select count(*) from logs)
  )
$$;

-- Favourites
create or replace function public.toggle_favorite(p_dish int) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  delete from favorites where profile_id = auth.uid() and dish_id = p_dish;
  if found then return false; end if;
  insert into favorites (profile_id, dish_id) values (auth.uid(), p_dish);
  return true;
end $$;

-- Health profile
create or replace function public.get_profile() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', p.id,
    'full_name', p.full_name,
    'target', p.daily_calorie_target,
    'selected', coalesce((select jsonb_agg(pc.condition_id) from profile_conditions pc where pc.profile_id = p.id), '[]'),
    'options', (select jsonb_agg(jsonb_build_object('id', h.id, 'name', h.name, 'kind', h.kind) order by h.kind desc, h.id)
                from health_conditions h)
  )
  from profiles p
  where p.id = auth.uid()
$$;

create or replace function public.save_profile(p_full_name text, p_target int, p_condition_ids smallint[])
returns void
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Please log in first'; end if;
  update profiles
     set full_name = coalesce(nullif(trim(p_full_name), ''), full_name),
         daily_calorie_target = coalesce(p_target, daily_calorie_target)
   where id = v_uid;
  delete from profile_conditions where profile_id = v_uid;
  insert into profile_conditions (profile_id, condition_id)
  select v_uid, c from unnest(coalesce(p_condition_ids, '{}')) c
  on conflict do nothing;
end $$;
