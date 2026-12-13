-- ZAIQA — complete Supabase setup (generated from 01–13). Paste ALL of this into Supabase → SQL Editor → Run.

-- =====================================================================
-- ZAIQA — Snap it. Know it. Cook it.
-- 01 · TABLES
-- Re-runnable: drops Zaiqa's own objects first (never touches auth data).
-- =====================================================================

drop trigger if exists on_auth_user_created on auth.users;
drop table if exists
  public.meal_logs, public.scan_items, public.scans, public.favorites,
  public.dish_steps, public.dish_ingredients, public.dishes,
  public.profile_conditions, public.profiles,
  public.condition_rules, public.health_conditions,
  public.substitutes, public.ingredient_tags, public.ingredient_aliases,
  public.ingredients, public.nutrient_tags, public.categories
  cascade;

-- Pakistan's date (meals logged at 1 am PKT belong to the new day, not UTC's)
create or replace function public.pk_today() returns date
language sql stable as $$ select (now() at time zone 'Asia/Karachi')::date $$;

-- Pulls the first number out of text: '30 minutes' -> 30, 'about 2.5' -> 2.5
create or replace function public.try_num(p text) returns numeric
language sql immutable as $$
  select nullif(substring(coalesce(p, '') from '[0-9]+(?:\.[0-9]+)?'), '')::numeric
$$;

-- ---------------------------------------------------------------------
-- Catalogue: categories, nutrient tags, ingredients
-- ---------------------------------------------------------------------
create table public.categories (
  id     smallserial primary key,
  name   text not null unique,
  emoji  text not null default '🍽️',
  color  text not null default 'peach'
         check (color in ('green','blue','purple','peach','pink','yellow'))
);

-- A nutrient tag describes WHAT an ingredient is (sugar, refined carb, dairy…).
-- Health rules point at tags, never at single ingredients, so new
-- AI-added ingredients get warnings automatically.
create table public.nutrient_tags (
  id     smallserial primary key,
  code   text not null unique,
  label  text not null
);

create table public.ingredients (
  id             serial primary key,
  name           text not null,
  kcal_per_100g  numeric(6,1) not null default 0 check (kcal_per_100g between 0 and 900),
  protein_g      numeric(5,1) not null default 0 check (protein_g >= 0),
  carbs_g        numeric(5,1) not null default 0 check (carbs_g >= 0),
  fat_g          numeric(5,1) not null default 0 check (fat_g >= 0),
  price_per_kg   numeric(8,2) not null default 0 check (price_per_kg >= 0),   -- PKR
  is_staple      boolean not null default false,  -- salt, oil, spices: assumed at home
  source         text not null default 'seed' check (source in ('seed','ai','user')),
  is_verified    boolean not null default true,
  created_at     timestamptz not null default now()
);
create unique index ingredients_name_uq on public.ingredients (lower(name));

-- Other names for the same ingredient (Urdu / plural / spelling) -> no duplicates
create table public.ingredient_aliases (
  alias          text primary key check (alias = lower(alias)),
  ingredient_id  int not null references public.ingredients(id) on delete cascade
);
create index on public.ingredient_aliases (ingredient_id);

create table public.ingredient_tags (
  ingredient_id  int      not null references public.ingredients(id) on delete cascade,
  tag_id         smallint not null references public.nutrient_tags(id) on delete cascade,
  primary key (ingredient_id, tag_id)
);
create index on public.ingredient_tags (tag_id);

-- "No yogurt? use …"
create table public.substitutes (
  id             serial primary key,
  ingredient_id  int  not null references public.ingredients(id) on delete cascade,
  substitute     text not null,
  note           text,
  unique (ingredient_id, substitute)
);

-- ---------------------------------------------------------------------
-- Health: conditions/allergies and their rules
-- ---------------------------------------------------------------------
create table public.health_conditions (
  id    smallserial primary key,
  name  text not null unique,
  kind  text not null check (kind in ('condition','allergy'))
);

create table public.condition_rules (
  condition_id  smallint not null references public.health_conditions(id) on delete cascade,
  tag_id        smallint not null references public.nutrient_tags(id) on delete cascade,
  severity      text not null check (severity in ('careful','avoid')),
  message       text not null,
  primary key (condition_id, tag_id)
);

-- ---------------------------------------------------------------------
-- Users
-- ---------------------------------------------------------------------
create table public.profiles (
  id                    uuid primary key references auth.users(id) on delete cascade,
  full_name             text not null default 'Friend',
  daily_calorie_target  int  not null default 2000 check (daily_calorie_target between 800 and 5000),
  created_at            timestamptz not null default now()
);

create table public.profile_conditions (
  profile_id    uuid     not null references public.profiles(id) on delete cascade,
  condition_id  smallint not null references public.health_conditions(id) on delete cascade,
  primary key (profile_id, condition_id)
);

-- ---------------------------------------------------------------------
-- Dishes
-- ---------------------------------------------------------------------
create table public.dishes (
  id                 serial primary key,
  name               text not null,
  urdu_name          text,
  category_id        smallint references public.categories(id) on delete set null,
  meal_type          text not null default 'Lunch'
                     check (meal_type in ('Breakfast','Lunch','Dinner','Snack','Dessert')),
  emoji              text not null default '🍽️',
  color              text not null default 'peach'
                     check (color in ('green','blue','purple','peach','pink','yellow')),
  minutes            int  not null default 30 check (minutes > 0),
  serves             int  not null default 2  check (serves > 0),
  outside_price_pkr  numeric(8,2) check (outside_price_pkr >= 0),  -- whole dish bought outside
  image_url          text,
  youtube_url        text,
  source             text not null default 'seed' check (source in ('seed','ai')),
  is_verified        boolean not null default true,
  created_by         uuid references public.profiles(id) on delete set null,
  created_at         timestamptz not null default now()
);
create unique index dishes_name_uq on public.dishes (lower(name));
create index on public.dishes (category_id);

create table public.dish_ingredients (
  dish_id        int not null references public.dishes(id) on delete cascade,
  ingredient_id  int not null references public.ingredients(id) on delete restrict,
  grams          numeric(7,1) not null check (grams > 0),  -- for the whole dish
  display_qty    text,                                      -- '2 cups', '4 medium'
  is_optional    boolean not null default false,            -- garnish: not needed to cook it
  primary key (dish_id, ingredient_id)
);
create index on public.dish_ingredients (ingredient_id);

create table public.dish_steps (
  dish_id      int      not null references public.dishes(id) on delete cascade,
  step_no      smallint not null check (step_no > 0),
  instruction  text     not null,
  primary key (dish_id, step_no)
);

create table public.favorites (
  profile_id  uuid not null references public.profiles(id) on delete cascade,
  dish_id     int  not null references public.dishes(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (profile_id, dish_id)
);

-- ---------------------------------------------------------------------
-- Scans and the meal diary
-- ---------------------------------------------------------------------
create table public.scans (
  id          bigserial primary key,
  profile_id  uuid not null references public.profiles(id) on delete cascade,
  scan_type   text not null check (scan_type in ('dish','ingredients')),
  image_url   text,
  ai_result   jsonb,
  dish_id     int references public.dishes(id) on delete set null,
  created_at  timestamptz not null default now()
);
create index on public.scans (profile_id, created_at desc);

create table public.scan_items (
  scan_id        bigint not null references public.scans(id) on delete cascade,
  ingredient_id  int    not null references public.ingredients(id) on delete cascade,
  primary key (scan_id, ingredient_id)
);

create table public.meal_logs (
  id          bigserial primary key,
  profile_id  uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  dish_id     int  not null references public.dishes(id) on delete cascade,
  servings    numeric(4,2) not null default 1 check (servings > 0 and servings <= 10),
  kcal        numeric(7,1) not null default 0,   -- filled by trigger
  eaten_on    date not null default public.pk_today(),
  created_at  timestamptz not null default now()
);
create index on public.meal_logs (profile_id, eaten_on);

-- ---------------------------------------------------------------------
-- Views (security_invoker: they respect the caller's row-level security)
-- ---------------------------------------------------------------------
create view public.v_dish_nutrition with (security_invoker = on) as
select d.id                                                    as dish_id,
       d.serves,
       coalesce(sum(di.grams), 0)                              as total_grams,
       coalesce(sum(di.grams * i.kcal_per_100g / 100), 0)      as total_kcal,
       coalesce(sum(di.grams * i.protein_g / 100), 0)          as total_protein,
       coalesce(sum(di.grams * i.carbs_g / 100), 0)            as total_carbs,
       coalesce(sum(di.grams * i.fat_g / 100), 0)              as total_fat,
       coalesce(sum(di.grams * i.price_per_kg / 1000), 0)      as home_cost_pkr
from public.dishes d
left join public.dish_ingredients di on di.dish_id = d.id
left join public.ingredients i       on i.id = di.ingredient_id
group by d.id;

create view public.v_daily_calories with (security_invoker = on) as
select profile_id, eaten_on, count(*) as meals, round(sum(kcal)) as kcal
from public.meal_logs
group by profile_id, eaten_on;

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

-- =====================================================================
-- ZAIQA · 03 · SECURITY (Row Level Security) & STORAGE
-- =====================================================================

-- Catalogue: everyone logged in can read; writes only happen through
-- the SECURITY DEFINER functions (e.g. save_ai_dish).
do $$
declare t text;
begin
  foreach t in array array['categories','nutrient_tags','ingredients','ingredient_aliases','ingredient_tags',
                           'substitutes','health_conditions','condition_rules','dishes','dish_ingredients','dish_steps']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy "read catalogue" on public.%I for select to authenticated using (true)', t);
  end loop;
end $$;

-- Personal data: only the owner
alter table public.profiles enable row level security;
create policy "own profile read"   on public.profiles for select to authenticated using (id = auth.uid());
create policy "own profile update" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

alter table public.profile_conditions enable row level security;
create policy "own conditions" on public.profile_conditions for all to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

alter table public.favorites enable row level security;
create policy "own favorites" on public.favorites for all to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

alter table public.scans enable row level security;
create policy "own scans" on public.scans for all to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

alter table public.scan_items enable row level security;
create policy "own scan items" on public.scan_items for all to authenticated
  using (exists (select 1 from public.scans s where s.id = scan_id and s.profile_id = auth.uid()))
  with check (exists (select 1 from public.scans s where s.id = scan_id and s.profile_id = auth.uid()));

alter table public.meal_logs enable row level security;
create policy "own meals" on public.meal_logs for all to authenticated
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

-- Internal helpers must not be callable from the app
revoke execute on function public.resolve_ingredient(jsonb) from public, anon, authenticated;
revoke execute on function public.insert_dish(jsonb, text, uuid, text) from public, anon, authenticated;

-- Profiles for users who signed up before this script ran
insert into public.profiles (id, full_name)
select u.id, coalesce(nullif(trim(u.raw_user_meta_data->>'full_name'), ''), split_part(u.email, '@', 1), 'Friend')
from auth.users u
on conflict (id) do nothing;

-- Photo storage: public bucket 'scans', each user uploads into a folder named by their id
insert into storage.buckets (id, name, public)
values ('scans', 'scans', true)
on conflict (id) do update set public = true;

drop policy if exists "zaiqa upload own scans" on storage.objects;
create policy "zaiqa upload own scans" on storage.objects for insert to authenticated
  with check (bucket_id = 'scans' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "zaiqa read scans" on storage.objects;
create policy "zaiqa read scans" on storage.objects for select
  using (bucket_id = 'scans');

-- =====================================================================
-- ZAIQA · 04 · SEED DATA
-- Nutrition per 100 g (approx., USDA / common Pakistani values);
-- prices in PKR per kg (approx. Lahore/Karachi retail, late 2026).
-- Dishes go in through insert_dish(): the SAME function AI scans use.
-- =====================================================================

insert into public.categories (name, emoji, color) values
  ('Salan',        '🍛', 'peach'),
  ('Chawal',       '🍚', 'yellow'),
  ('Daal & Sabzi', '🥬', 'green'),
  ('Nashta',       '🍳', 'blue'),
  ('Chaat',        '🥗', 'pink'),
  ('Meetha',       '🍮', 'purple');

insert into public.nutrient_tags (code, label) values
  ('sugar',        'Added sugar'),
  ('refined_carb', 'Refined carbs'),
  ('starchy',      'Starchy'),
  ('high_fat',     'High in fat / ghee'),
  ('salt_high',    'Very salty'),
  ('red_meat',     'Red meat'),
  ('dairy',        'Dairy'),
  ('gluten',       'Gluten'),
  ('egg',          'Egg'),
  ('peanut',       'Peanut'),
  ('tree_nut',     'Tree nuts'),
  ('seafood',      'Fish / seafood');

insert into public.health_conditions (name, kind) values
  ('Diabetes', 'condition'), ('High BP', 'condition'), ('Cholesterol', 'condition'), ('Weight loss', 'condition'),
  ('Peanuts', 'allergy'), ('Dairy', 'allergy'), ('Gluten', 'allergy'), ('Eggs', 'allergy'),
  ('Seafood', 'allergy'), ('Tree nuts', 'allergy');

insert into public.condition_rules (condition_id, tag_id, severity, message)
select h.id, t.id, v.severity, v.message
from (values
  ('Diabetes',    'sugar',        'avoid',   'a lot of sugar'),
  ('Diabetes',    'refined_carb', 'careful', 'refined carbs raise blood sugar quickly'),
  ('Diabetes',    'starchy',      'careful', 'starchy, keep the portion small'),
  ('High BP',     'salt_high',    'avoid',   'very salty'),
  ('High BP',     'high_fat',     'careful', 'a lot of ghee / oil'),
  ('High BP',     'red_meat',     'careful', 'red meat, have a small portion'),
  ('Cholesterol', 'high_fat',     'avoid',   'high in saturated fat (ghee / butter / oil)'),
  ('Cholesterol', 'red_meat',     'careful', 'red meat raises cholesterol'),
  ('Cholesterol', 'egg',          'careful', 'egg yolks contain cholesterol'),
  ('Weight loss', 'high_fat',     'careful', 'calorie-dense fat'),
  ('Weight loss', 'sugar',        'careful', 'sugar adds empty calories'),
  ('Weight loss', 'refined_carb', 'careful', 'refined carbs, keep it small'),
  ('Peanuts',     'peanut',       'avoid',   'contains peanuts'),
  ('Dairy',       'dairy',        'avoid',   'contains dairy'),
  ('Gluten',      'gluten',       'avoid',   'contains gluten'),
  ('Eggs',        'egg',          'avoid',   'contains egg'),
  ('Seafood',     'seafood',      'avoid',   'contains fish'),
  ('Tree nuts',   'tree_nut',     'avoid',   'contains nuts')
) v(cond, tag, severity, message)
join public.health_conditions h on h.name = v.cond
join public.nutrient_tags t     on t.code = v.tag;

-- ---------------------------------------------------------------------
-- Ingredients  (name, kcal, protein, carbs, fat per 100 g, PKR/kg, staple?)
-- ---------------------------------------------------------------------
insert into public.ingredients (name, kcal_per_100g, protein_g, carbs_g, fat_g, price_per_kg, is_staple) values
  -- staples: assumed to be in every Pakistani kitchen (ginger, garlic and green chilli are marked below)
  ('Salt',                0,   0,    0,    0,    60,  true),
  ('Water',               0,   0,    0,    0,     0,  true),
  ('Cooking Oil',       884,   0,    0,  100,   620,  true),
  ('Red Chilli Powder', 282,  12,   50,   14,  1600,  true),
  ('Turmeric',          312,  10,   67,    3,  1200,  true),
  ('Coriander Powder',  298,  12,   55,   18,   900,  true),
  ('Cumin Seeds',       375,  18,   44,   22,  2400,  true),
  ('Garam Masala',      379,  15,   50,   15,  3000,  true),
  ('Black Pepper',      251,  10,   64,    3,  3200,  true),
  ('Chaat Masala',      200,   5,   40,    2,  1500,  true),
  ('Whole Spices',      350,  10,   60,   10,  4000,  true),
  -- protein
  ('Chicken',           165,  20,    0,    9,   760, false),
  ('Mutton',            294,  25,    0,   21,  2600, false),
  ('Beef',              250,  26,    0,   15,  1500, false),
  ('Beef Mince',        254,  17,    0,   20,  1400, false),
  ('Fish',              120,  20,    0,    4,  1300, false),
  ('Egg',               155,  13,  1.1,   11,   450, false),
  -- vegetables & herbs
  ('Onion',              40, 1.1,  9.3,  0.1,   120, false),
  ('Tomato',             18, 0.9,  3.9,  0.2,   140, false),
  ('Potato',             77,   2,   17,  0.1,    90, false),
  ('Garlic',            149, 6.4,   33,  0.5,   600, true),
  ('Ginger',             80, 1.8,   18,  0.8,   700, true),
  ('Ginger Garlic Paste',110,  3,   23,  0.6,   700, true),
  ('Green Chilli',       40,   2,  9.5,  0.2,   300, true),
  ('Fresh Coriander',    23, 2.1,  3.7,  0.5,   400, false),
  ('Mint',               70, 3.8,   15,  0.9,   400, false),
  ('Lemon',              29, 1.1,  9.3,  0.3,   400, false),
  ('Spinach',            23, 2.9,  3.6,  0.4,   150, false),
  ('Mustard Greens',     27, 2.9,  4.7,  0.4,   150, false),
  ('Okra',               33, 1.9,    7,  0.2,   260, false),
  ('Cauliflower',        25, 1.9,    5,  0.3,   150, false),
  ('Peas',               81, 5.4,   14,  0.4,   320, false),
  ('Carrot',             41, 0.9,   10,  0.2,   120, false),
  ('Capsicum',           20, 0.9,  4.6,  0.2,   350, false),
  ('Cucumber',           15, 0.7,  3.6,  0.1,   120, false),
  -- dairy & fats
  ('Yogurt',             61, 3.5,  4.7,  3.3,   320, false),
  ('Milk',               61, 3.2,  4.8,  3.3,   220, false),
  ('Ghee',              900,   0,    0,  100,  2000, false),
  ('Butter',            717, 0.9,  0.1,   81,  2600, false),
  ('Cream',             340, 2.1,  2.8,   36,  1300, false),
  -- grains, flours, pulses
  ('Basmati Rice',      360,   7,   80,  0.6,   380, false),
  ('Wheat Flour',       340,  13,   72,  2.5,   140, false),
  ('Maida',             364,  10,   76,    1,   170, false),
  ('Besan',             387,  22,   58,  6.7,   320, false),
  ('Semolina',          360,  13,   73,    1,   220, false),
  ('Vermicelli',        350,  12,   75,  1.5,   450, false),
  ('Makki Atta',        365,   9,   74,    4,   180, false),
  ('Cornflour',         381, 0.3,   91,  0.1,   400, false),
  ('Bread',             265,   9,   49,  3.2,   320, false),
  ('Masoor Daal',       352,  25,   63,    1,   320, false),
  ('Moong Daal',        347,  24,   63,  1.2,   380, false),
  ('Chana Daal',        360,  22,   60,    5,   300, false),
  ('White Chickpeas',   164, 8.9,   27,  2.6,   380, false),
  ('Black Chickpeas',   164, 8.9,   27,  2.6,   300, false),
  -- others
  ('Sugar',             387,   0,  100,    0,   170, false),
  ('Peanuts',           567,  26,   16,   49,   900, false),
  ('Almonds',           579,  21,   22,   50,  3200, false),
  ('Tamarind',          239, 2.8,   62,  0.6,   500, false),
  ('Soy Sauce',          53,   8,  4.9,  0.6,   900, false),
  ('Biryani Masala',    300,  10,   50,   10,  2500, false),
  ('Nihari Masala',     300,  10,   50,   10,  2500, false);

insert into public.ingredient_tags (ingredient_id, tag_id)
select i.id, t.id
from (values
  ('Sugar','sugar'),
  ('Maida','refined_carb'), ('Basmati Rice','refined_carb'), ('Bread','refined_carb'),
  ('Semolina','refined_carb'), ('Vermicelli','refined_carb'), ('Cornflour','refined_carb'),
  ('Potato','starchy'), ('Basmati Rice','starchy'), ('Makki Atta','starchy'),
  ('Ghee','high_fat'), ('Butter','high_fat'), ('Cream','high_fat'), ('Cooking Oil','high_fat'),
  ('Soy Sauce','salt_high'), ('Biryani Masala','salt_high'), ('Nihari Masala','salt_high'),
  ('Mutton','red_meat'), ('Beef','red_meat'), ('Beef Mince','red_meat'),
  ('Yogurt','dairy'), ('Milk','dairy'), ('Ghee','dairy'), ('Butter','dairy'), ('Cream','dairy'),
  ('Wheat Flour','gluten'), ('Maida','gluten'), ('Semolina','gluten'), ('Vermicelli','gluten'), ('Bread','gluten'),
  ('Egg','egg'), ('Peanuts','peanut'), ('Almonds','tree_nut'), ('Fish','seafood')
) v(ing, tag)
join public.ingredients i   on lower(i.name) = lower(v.ing)
join public.nutrient_tags t on t.code = v.tag;

-- Roman Urdu / English alternatives so the AI's words map to one ingredient
insert into public.ingredient_aliases (alias, ingredient_id)
select lower(v.alias), i.id
from (values
  ('namak','Salt'), ('pani','Water'),
  ('tel','Cooking Oil'), ('oil','Cooking Oil'), ('vegetable oil','Cooking Oil'), ('canola oil','Cooking Oil'),
  ('lal mirch','Red Chilli Powder'), ('red chilli','Red Chilli Powder'), ('chili powder','Red Chilli Powder'), ('red chili powder','Red Chilli Powder'),
  ('haldi','Turmeric'), ('turmeric powder','Turmeric'),
  ('dhania powder','Coriander Powder'),
  ('zeera','Cumin Seeds'), ('jeera','Cumin Seeds'), ('cumin','Cumin Seeds'),
  ('kali mirch','Black Pepper'), ('pepper','Black Pepper'),
  ('sabut garam masala','Whole Spices'), ('cardamom','Whole Spices'), ('elaichi','Whole Spices'), ('cloves','Whole Spices'), ('bay leaf','Whole Spices'), ('cinnamon','Whole Spices'),
  ('murgh','Chicken'), ('murghi','Chicken'), ('chicken breast','Chicken'), ('boneless chicken','Chicken'),
  ('gosht','Mutton'), ('bakra','Mutton'), ('lamb','Mutton'), ('goat meat','Mutton'),
  ('gaye ka gosht','Beef'), ('bade ka gosht','Beef'),
  ('qeema','Beef Mince'), ('keema','Beef Mince'), ('mince','Beef Mince'), ('minced meat','Beef Mince'), ('ground beef','Beef Mince'),
  ('machli','Fish'), ('machhli','Fish'),
  ('anda','Egg'), ('anday','Egg'), ('eggs','Egg'),
  ('pyaz','Onion'), ('piyaz','Onion'), ('onions','Onion'),
  ('tamatar','Tomato'), ('tomatoes','Tomato'),
  ('aloo','Potato'), ('potatoes','Potato'),
  ('lehsan','Garlic'), ('lahsan','Garlic'), ('garlic cloves','Garlic'),
  ('adrak','Ginger'),
  ('adrak lehsan paste','Ginger Garlic Paste'),
  ('hari mirch','Green Chilli'), ('green chillies','Green Chilli'), ('green chili','Green Chilli'), ('green chilies','Green Chilli'),
  ('hara dhania','Fresh Coriander'), ('dhania','Fresh Coriander'), ('cilantro','Fresh Coriander'), ('coriander','Fresh Coriander'), ('coriander leaves','Fresh Coriander'),
  ('podina','Mint'), ('pudina','Mint'), ('mint leaves','Mint'),
  ('nimbu','Lemon'), ('lime','Lemon'), ('lemon juice','Lemon'),
  ('palak','Spinach'),
  ('sarson','Mustard Greens'), ('sarson ka saag','Mustard Greens'),
  ('bhindi','Okra'), ('lady finger','Okra'), ('ladyfinger','Okra'),
  ('gobhi','Cauliflower'), ('phool gobhi','Cauliflower'),
  ('matar','Peas'), ('green peas','Peas'),
  ('gajar','Carrot'),
  ('shimla mirch','Capsicum'), ('bell pepper','Capsicum'), ('green pepper','Capsicum'),
  ('kheera','Cucumber'),
  ('dahi','Yogurt'), ('curd','Yogurt'), ('yoghurt','Yogurt'),
  ('doodh','Milk'),
  ('desi ghee','Ghee'), ('clarified butter','Ghee'),
  ('makhan','Butter'),
  ('malai','Cream'),
  ('chawal','Basmati Rice'), ('rice','Basmati Rice'), ('basmati','Basmati Rice'),
  ('atta','Wheat Flour'), ('whole wheat flour','Wheat Flour'), ('flour','Wheat Flour'),
  ('all purpose flour','Maida'), ('plain flour','Maida'), ('refined flour','Maida'),
  ('gram flour','Besan'), ('chickpea flour','Besan'),
  ('suji','Semolina'), ('sooji','Semolina'),
  ('seviyan','Vermicelli'), ('sewaiyan','Vermicelli'),
  ('makki ka atta','Makki Atta'), ('maize flour','Makki Atta'), ('cornmeal','Makki Atta'),
  ('corn starch','Cornflour'), ('cornstarch','Cornflour'),
  ('double roti','Bread'),
  ('cheeni','Sugar'), ('chini','Sugar'),
  ('masoor','Masoor Daal'), ('masoor ki daal','Masoor Daal'), ('red lentils','Masoor Daal'),
  ('moong','Moong Daal'), ('moong ki daal','Moong Daal'), ('yellow lentils','Moong Daal'),
  ('chanay ki daal','Chana Daal'), ('split chickpeas','Chana Daal'),
  ('chickpeas','White Chickpeas'), ('chickpea','White Chickpeas'), ('safaid chanay','White Chickpeas'), ('kabuli chana','White Chickpeas'), ('chole','White Chickpeas'),
  ('kala chana','Black Chickpeas'), ('kalay chanay','Black Chickpeas'),
  ('moongphali','Peanuts'), ('peanut','Peanuts'),
  ('badam','Almonds'), ('almond','Almonds'),
  ('imli','Tamarind'), ('imli chutney','Tamarind')
) v(alias, ing)
join public.ingredients i on lower(i.name) = lower(v.ing)
on conflict (alias) do nothing;

insert into public.substitutes (ingredient_id, substitute, note)
select i.id, v.sub, v.note
from (values
  ('Yogurt',              '1 cup milk + 1 tbsp lemon juice', 'Rest it for 10 minutes'),
  ('Yogurt',              '2 tomatoes, extra',                'For tang in a salan'),
  ('Maida',               'Wheat Flour (atta)',               'Slightly denser, more fibre'),
  ('Ghee',                'Cooking Oil',                      'Lighter, less saturated fat'),
  ('Butter',              'Ghee or Cooking Oil',              null),
  ('Cream',               'Milk + 1 tsp cornflour',           'Simmer until thick'),
  ('Tamarind',            'Lemon juice + a pinch of sugar',   null),
  ('Lemon',               'Vinegar or a spoon of yogurt',     'For sourness'),
  ('Tomato',              'Tomato paste',                     '1 tbsp for each tomato'),
  ('Ginger Garlic Paste', 'Fresh ginger and garlic, crushed', null),
  ('Sugar',               'Gur (jaggery)',                    'Still sugar, use a little less'),
  ('Basmati Rice',        'Any long-grain rice',              null),
  ('Fresh Coriander',     'Mint leaves',                      null),
  ('Masoor Daal',         'Moong Daal',                       'Cooks in the same time'),
  ('Besan',               'Cornflour',                        'For coating and frying'),
  ('Egg',                 '1 tbsp besan + 3 tbsp water',      'For binding'),
  ('Biryani Masala',      'Garam masala + red chilli + dried plum (aloo bukhara)', null),
  ('Nihari Masala',       'Garam masala + fennel + dry ginger powder', null),
  ('Green Chilli',        'Red Chilli Powder',                'Use half the amount'),
  ('Spinach',             'Mustard Greens or methi',          null),
  ('Chicken',             'White Chickpeas',                  'Vegetarian version'),
  ('Beef Mince',          'Chicken mince',                    'Leaner'),
  ('Peas',                'Diced carrots',                    null)
) v(ing, sub, note)
join public.ingredients i on lower(i.name) = lower(v.ing);

-- ---------------------------------------------------------------------
-- Dishes (grams are for the whole recipe; outside price = same amount bought outside)
-- ---------------------------------------------------------------------
select public.insert_dish($j${
 "name":"Chicken Karahi","urdu_name":"چکن کڑاہی","category":"Salan","meal_type":"Dinner","emoji":"🍗","color":"peach",
 "minutes":40,"serves":4,"outside_price_pkr":2800,
 "ingredients":[
  {"name":"Chicken","grams":1000,"qty":"1 kg"},{"name":"Tomato","grams":400,"qty":"4 medium"},
  {"name":"Cooking Oil","grams":60,"qty":"¼ cup"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Green Chilli","grams":30,"qty":"6"},{"name":"Yogurt","grams":120,"qty":"½ cup"},
  {"name":"Ginger","grams":15,"qty":"1 inch"},{"name":"Fresh Coriander","grams":15,"qty":"a handful"},
  {"name":"Salt","grams":10,"qty":"2 tsp"},{"name":"Red Chilli Powder","grams":8,"qty":"2 tsp"},
  {"name":"Black Pepper","grams":3,"qty":"1 tsp, crushed"},{"name":"Garam Masala","grams":3,"qty":"½ tsp"}],
 "steps":["Heat oil in a karahi and fry the chicken on high flame for 5–7 minutes.",
  "Add ginger garlic paste and salt, cook for 2 minutes.",
  "Add chopped tomatoes, cover and cook until soft (about 10 minutes).",
  "Mash the tomatoes, add yogurt and spices, and bhuno until the oil separates.",
  "Finish with green chillies, ginger julienne, black pepper and fresh coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chicken Biryani","urdu_name":"چکن بریانی","category":"Chawal","meal_type":"Dinner","emoji":"🍛","color":"yellow",
 "minutes":75,"serves":8,"outside_price_pkr":3600,
 "ingredients":[
  {"name":"Basmati Rice","grams":750,"qty":"3½ cups"},{"name":"Chicken","grams":1000,"qty":"1 kg"},
  {"name":"Onion","grams":300,"qty":"3 large"},{"name":"Yogurt","grams":250,"qty":"1 cup"},
  {"name":"Tomato","grams":200,"qty":"2"},{"name":"Cooking Oil","grams":120,"qty":"½ cup"},
  {"name":"Biryani Masala","grams":50,"qty":"1 packet"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Green Chilli","grams":20,"qty":"4"},{"name":"Mint","grams":15,"qty":"a handful"},
  {"name":"Fresh Coriander","grams":10,"qty":"a few sprigs"},{"name":"Lemon","grams":30,"qty":"1"},
  {"name":"Salt","grams":15,"qty":"1 tbsp"},{"name":"Whole Spices","grams":5,"qty":"bay leaf, cloves, cardamom"}],
 "steps":["Fry sliced onions until golden; take half out for layering.",
  "Add chicken, ginger garlic paste, tomatoes, yogurt and biryani masala; cook until the chicken is tender.",
  "Boil rice with whole spices and salt until 70% done, then drain.",
  "Layer rice over the chicken with mint, coriander, green chillies, lemon and fried onions.",
  "Cover tightly and dum on a very low flame for 15–20 minutes."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Daal Chawal","urdu_name":"دال چاول","category":"Chawal","meal_type":"Lunch","emoji":"🍚","color":"green",
 "minutes":40,"serves":4,"outside_price_pkr":1000,
 "ingredients":[
  {"name":"Masoor Daal","grams":200,"qty":"1 cup"},{"name":"Basmati Rice","grams":300,"qty":"1½ cups"},
  {"name":"Onion","grams":100,"qty":"1"},{"name":"Garlic","grams":15,"qty":"4 cloves"},
  {"name":"Tomato","grams":100,"qty":"1"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Cooking Oil","grams":30,"qty":"2 tbsp"},{"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":3,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Wash and soak the daal for 20 minutes, then boil with turmeric, salt and tomato until soft.",
  "Cook the rice separately until fluffy.",
  "Make a tarka: fry garlic, cumin and onion in oil until golden.",
  "Pour the tarka over the daal, add green chillies and serve with rice."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Paratha","urdu_name":"آلو پراٹھا","category":"Nashta","meal_type":"Breakfast","emoji":"🫓","color":"purple",
 "minutes":35,"serves":4,"outside_price_pkr":600,
 "ingredients":[
  {"name":"Wheat Flour","grams":300,"qty":"2 cups"},{"name":"Potato","grams":400,"qty":"4 medium"},
  {"name":"Ghee","grams":60,"qty":"4 tbsp"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"2 tbsp, chopped"},{"name":"Red Chilli Powder","grams":3,"qty":"1 tsp"},
  {"name":"Cumin Seeds","grams":2,"qty":"½ tsp"},{"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Knead a soft dough and rest it for 15 minutes.",
  "Mash boiled potatoes with chillies, coriander, cumin and salt.",
  "Stuff a ball of dough with the filling and roll it out gently.",
  "Cook on a hot tawa, flipping and brushing each side with ghee until golden."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Halwa Puri","urdu_name":"حلوہ پوری","category":"Nashta","meal_type":"Breakfast","emoji":"🥘","color":"pink",
 "minutes":60,"serves":4,"outside_price_pkr":1200,
 "ingredients":[
  {"name":"Maida","grams":300,"qty":"2 cups"},{"name":"Semolina","grams":150,"qty":"1 cup"},
  {"name":"Sugar","grams":150,"qty":"¾ cup"},{"name":"Ghee","grams":120,"qty":"½ cup"},
  {"name":"Cooking Oil","grams":100,"qty":"for frying (absorbed)"},{"name":"White Chickpeas","grams":300,"qty":"1½ cups, boiled"},
  {"name":"Onion","grams":80,"qty":"1 small"},{"name":"Tomato","grams":100,"qty":"1"},
  {"name":"Almonds","grams":15,"qty":"10, sliced"},{"name":"Whole Spices","grams":3,"qty":"cardamom"},
  {"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},{"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Halwa: roast semolina in ghee with cardamom until golden, add sugar syrup and cook until thick; top with almonds.",
  "Chanay: fry onion and tomato with spices, add boiled chickpeas and simmer for 10 minutes.",
  "Puri: knead maida with a little oil and water, roll small rounds.",
  "Deep fry the puris in hot oil until they puff up. Serve together."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chana Chaat","urdu_name":"چنا چاٹ","category":"Chaat","meal_type":"Snack","emoji":"🥗","color":"green",
 "minutes":15,"serves":3,"outside_price_pkr":600,
 "ingredients":[
  {"name":"White Chickpeas","grams":400,"qty":"2 cups, boiled"},{"name":"Onion","grams":80,"qty":"1 small"},
  {"name":"Tomato","grams":100,"qty":"1"},{"name":"Cucumber","grams":80,"qty":"1 small"},
  {"name":"Tamarind","grams":30,"qty":"3 tbsp chutney"},{"name":"Lemon","grams":20,"qty":"½"},
  {"name":"Green Chilli","grams":5,"qty":"1"},{"name":"Fresh Coriander","grams":10,"qty":"a handful"},
  {"name":"Chaat Masala","grams":5,"qty":"1 tsp"},{"name":"Salt","grams":3,"qty":"½ tsp"}],
 "steps":["Chop onion, tomato, cucumber and green chilli finely.",
  "Mix with the chickpeas, chaat masala and salt.",
  "Add imli chutney and lemon juice, garnish with coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Anday","urdu_name":"آلو انڈے","category":"Salan","meal_type":"Lunch","emoji":"🥚","color":"yellow",
 "minutes":30,"serves":4,"outside_price_pkr":900,
 "ingredients":[
  {"name":"Egg","grams":300,"qty":"6 eggs, boiled"},{"name":"Potato","grams":400,"qty":"3 medium"},
  {"name":"Onion","grams":150,"qty":"1 large"},{"name":"Tomato","grams":200,"qty":"2"},
  {"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},{"name":"Ginger Garlic Paste","grams":15,"qty":"1 tbsp"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Fresh Coriander","grams":10,"qty":"for garnish"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":5,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Fry onion until golden, add ginger garlic paste and tomatoes with spices.",
  "Bhuno the masala until the oil separates.",
  "Add cubed potatoes and a cup of water, cover and cook until tender.",
  "Add the boiled eggs (lightly scored), simmer 5 minutes and garnish."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Desi Omelette","urdu_name":"دیسی آملیٹ","category":"Nashta","meal_type":"Breakfast","emoji":"🍳","color":"blue",
 "minutes":10,"serves":2,"outside_price_pkr":400,
 "ingredients":[
  {"name":"Egg","grams":150,"qty":"3 eggs"},{"name":"Onion","grams":50,"qty":"½"},
  {"name":"Tomato","grams":50,"qty":"½"},{"name":"Green Chilli","grams":5,"qty":"1"},
  {"name":"Fresh Coriander","grams":5,"qty":"1 tbsp"},{"name":"Cooking Oil","grams":15,"qty":"1 tbsp"},
  {"name":"Red Chilli Powder","grams":1,"qty":"a pinch"},{"name":"Salt","grams":2,"qty":"a pinch"}],
 "steps":["Beat the eggs with chopped onion, tomato, chilli, coriander and spices.",
  "Heat oil in a pan and pour in the mixture.",
  "Cook on medium flame, flip once and serve with paratha or bread."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Sarson Ka Saag","urdu_name":"سرسوں کا ساگ","category":"Daal & Sabzi","meal_type":"Lunch","emoji":"🥬","color":"green",
 "minutes":90,"serves":4,"outside_price_pkr":1100,
 "ingredients":[
  {"name":"Mustard Greens","grams":1000,"qty":"1 kg"},{"name":"Spinach","grams":300,"qty":"1 bunch"},
  {"name":"Makki Atta","grams":40,"qty":"3 tbsp"},{"name":"Garlic","grams":20,"qty":"6 cloves"},
  {"name":"Ginger","grams":15,"qty":"1 inch"},{"name":"Green Chilli","grams":15,"qty":"3"},
  {"name":"Onion","grams":100,"qty":"1"},{"name":"Ghee","grams":50,"qty":"3 tbsp"},
  {"name":"Butter","grams":30,"qty":"for topping"},{"name":"Salt","grams":10,"qty":"2 tsp"}],
 "steps":["Wash and chop the greens; boil with ginger, garlic, chillies and salt until very soft.",
  "Blend or ghotna roughly, then stir in makki atta and cook for 15 minutes.",
  "Fry onion in ghee until golden and pour over the saag.",
  "Serve with a cube of butter and makki ki roti."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Bhindi Masala","urdu_name":"بھنڈی مسالہ","category":"Daal & Sabzi","meal_type":"Lunch","emoji":"🫑","color":"green",
 "minutes":30,"serves":3,"outside_price_pkr":700,
 "ingredients":[
  {"name":"Okra","grams":500,"qty":"500 g"},{"name":"Onion","grams":150,"qty":"1 large"},
  {"name":"Tomato","grams":150,"qty":"2 small"},{"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Lemon","grams":10,"qty":"a squeeze"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},
  {"name":"Coriander Powder","grams":4,"qty":"1 tsp"},{"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Wash and fully dry the okra, then cut into pieces.",
  "Fry okra in oil until it is no longer sticky; set aside.",
  "Fry onion, add tomatoes and spices, cook into a thick masala.",
  "Add the okra back, toss for 5 minutes and finish with lemon."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Gobhi","urdu_name":"آلو گوبھی","category":"Daal & Sabzi","meal_type":"Dinner","emoji":"🥦","color":"blue",
 "minutes":35,"serves":4,"outside_price_pkr":700,
 "ingredients":[
  {"name":"Cauliflower","grams":600,"qty":"1 medium head"},{"name":"Potato","grams":300,"qty":"2 large"},
  {"name":"Onion","grams":100,"qty":"1"},{"name":"Tomato","grams":150,"qty":"2 small"},
  {"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},{"name":"Ginger Garlic Paste","grams":15,"qty":"1 tbsp"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Fresh Coriander","grams":10,"qty":"for garnish"},
  {"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},{"name":"Turmeric","grams":2,"qty":"½ tsp"},
  {"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},{"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Splutter cumin in hot oil, add onion and ginger garlic paste.",
  "Add tomatoes and spices, cook until soft.",
  "Add potato and cauliflower, cover and cook on low flame for 15–20 minutes.",
  "Garnish with coriander and green chillies."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Yakhni Pulao","urdu_name":"یخنی پلاؤ","category":"Chawal","meal_type":"Lunch","emoji":"🍲","color":"yellow",
 "minutes":70,"serves":6,"outside_price_pkr":2400,
 "ingredients":[
  {"name":"Basmati Rice","grams":600,"qty":"3 cups"},{"name":"Chicken","grams":800,"qty":"800 g"},
  {"name":"Onion","grams":200,"qty":"2"},{"name":"Yogurt","grams":120,"qty":"½ cup"},
  {"name":"Cooking Oil","grams":90,"qty":"6 tbsp"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Green Chilli","grams":15,"qty":"3"},{"name":"Whole Spices","grams":10,"qty":"sabut garam masala"},
  {"name":"Salt","grams":14,"qty":"1 tbsp"}],
 "steps":["Boil chicken with whole spices, ginger and garlic to make yakhni (stock).",
  "Fry onion golden in oil, add chicken and yogurt and bhuno.",
  "Add soaked rice and measured yakhni, bring to a boil.",
  "When water dries, cover and dum on low flame for 15 minutes."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Beef Nihari","urdu_name":"بیف نہاری","category":"Salan","meal_type":"Breakfast","emoji":"🍲","color":"peach",
 "minutes":240,"serves":6,"outside_price_pkr":3000,
 "ingredients":[
  {"name":"Beef","grams":1000,"qty":"1 kg (shank)"},{"name":"Nihari Masala","grams":50,"qty":"1 packet"},
  {"name":"Ghee","grams":120,"qty":"½ cup"},{"name":"Wheat Flour","grams":60,"qty":"½ cup"},
  {"name":"Onion","grams":150,"qty":"1 large"},{"name":"Ginger","grams":30,"qty":"for garnish"},
  {"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},{"name":"Green Chilli","grams":15,"qty":"3"},
  {"name":"Lemon","grams":30,"qty":"1"},{"name":"Fresh Coriander","grams":15,"qty":"a handful"},
  {"name":"Salt","grams":10,"qty":"2 tsp"}],
 "steps":["Fry onion in ghee, add beef, ginger garlic paste and nihari masala.",
  "Add water and slow cook for 3–4 hours until the meat is very tender.",
  "Mix flour in water and stir in to thicken the gravy; cook 20 more minutes.",
  "Serve with ginger, green chillies, coriander and lemon."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Lahori Fried Fish","urdu_name":"لاہوری فرائی مچھلی","category":"Chaat","meal_type":"Dinner","emoji":"🐟","color":"blue",
 "minutes":30,"serves":4,"outside_price_pkr":2400,
 "ingredients":[
  {"name":"Fish","grams":800,"qty":"800 g"},{"name":"Besan","grams":100,"qty":"¾ cup"},
  {"name":"Egg","grams":50,"qty":"1"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Lemon","grams":30,"qty":"1"},{"name":"Cooking Oil","grams":80,"qty":"for frying (absorbed)"},
  {"name":"Red Chilli Powder","grams":8,"qty":"2 tsp"},{"name":"Chaat Masala","grams":5,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Marinate fish with lemon, ginger garlic paste and salt for 20 minutes.",
  "Make a thick batter of besan, egg, chilli and a little water.",
  "Coat the fish and deep fry until crisp and golden.",
  "Sprinkle chaat masala and serve with lemon and chutney."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Keema Matar","urdu_name":"قیمہ مٹر","category":"Salan","meal_type":"Dinner","emoji":"🍛","color":"peach",
 "minutes":40,"serves":4,"outside_price_pkr":1600,
 "ingredients":[
  {"name":"Beef Mince","grams":500,"qty":"500 g"},{"name":"Peas","grams":250,"qty":"1½ cups"},
  {"name":"Onion","grams":150,"qty":"1 large"},{"name":"Tomato","grams":200,"qty":"2"},
  {"name":"Yogurt","grams":60,"qty":"¼ cup"},{"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},
  {"name":"Ginger Garlic Paste","grams":20,"qty":"1 tbsp"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"for garnish"},{"name":"Red Chilli Powder","grams":5,"qty":"1 tsp"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Garam Masala","grams":3,"qty":"½ tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Fry onion, add mince and ginger garlic paste and cook until it changes colour.",
  "Add tomatoes, yogurt and spices, bhuno until the oil separates.",
  "Add peas with a little water, cover and cook for 10 minutes.",
  "Finish with garam masala, green chillies and coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chana Daal","urdu_name":"چنے کی دال","category":"Daal & Sabzi","meal_type":"Lunch","emoji":"🥘","color":"yellow",
 "minutes":50,"serves":4,"outside_price_pkr":800,
 "ingredients":[
  {"name":"Chana Daal","grams":250,"qty":"1¼ cups"},{"name":"Onion","grams":100,"qty":"1"},
  {"name":"Tomato","grams":150,"qty":"2 small"},{"name":"Ginger Garlic Paste","grams":15,"qty":"1 tbsp"},
  {"name":"Cooking Oil","grams":40,"qty":"3 tbsp"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"for garnish"},{"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Soak chana daal for 1 hour, then boil with turmeric until soft but whole.",
  "Fry onion, ginger garlic paste and tomatoes with spices.",
  "Add the daal and simmer for 10 minutes.",
  "Top with a cumin tarka, green chillies and coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Kheer","urdu_name":"کھیر","category":"Meetha","meal_type":"Dessert","emoji":"🍮","color":"purple",
 "minutes":60,"serves":6,"outside_price_pkr":900,
 "ingredients":[
  {"name":"Milk","grams":1500,"qty":"1.5 litre"},{"name":"Basmati Rice","grams":100,"qty":"½ cup"},
  {"name":"Sugar","grams":150,"qty":"¾ cup"},{"name":"Almonds","grams":30,"qty":"a handful"},
  {"name":"Whole Spices","grams":3,"qty":"4 cardamom pods"}],
 "steps":["Soak rice for 30 minutes and crush it lightly.",
  "Boil milk, add rice and cardamom, cook on low flame stirring often.",
  "When thick and creamy (about 45 minutes), add sugar and cook 5 more minutes.",
  "Garnish with almonds and serve chilled."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Sheer Khurma","urdu_name":"شیر خرمہ","category":"Meetha","meal_type":"Dessert","emoji":"🍜","color":"pink",
 "minutes":25,"serves":4,"outside_price_pkr":700,
 "ingredients":[
  {"name":"Milk","grams":1000,"qty":"1 litre"},{"name":"Vermicelli","grams":100,"qty":"1 cup"},
  {"name":"Sugar","grams":100,"qty":"½ cup"},{"name":"Ghee","grams":30,"qty":"2 tbsp"},
  {"name":"Almonds","grams":20,"qty":"10, sliced"},{"name":"Whole Spices","grams":2,"qty":"cardamom"}],
 "steps":["Roast vermicelli in ghee until golden.",
  "Add milk and cardamom and bring to a boil.",
  "Simmer for 10 minutes, add sugar and nuts.",
  "Serve warm or chilled."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chicken Jalfrezi","urdu_name":"چکن جلفریزی","category":"Salan","meal_type":"Dinner","emoji":"🌶️","color":"pink",
 "minutes":35,"serves":4,"outside_price_pkr":2000,
 "ingredients":[
  {"name":"Chicken","grams":700,"qty":"700 g boneless"},{"name":"Capsicum","grams":200,"qty":"2"},
  {"name":"Onion","grams":200,"qty":"2"},{"name":"Tomato","grams":200,"qty":"2"},
  {"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},{"name":"Ginger Garlic Paste","grams":20,"qty":"1 tbsp"},
  {"name":"Soy Sauce","grams":15,"qty":"1 tbsp"},{"name":"Green Chilli","grams":15,"qty":"3"},
  {"name":"Red Chilli Powder","grams":5,"qty":"1 tsp"},{"name":"Turmeric","grams":2,"qty":"½ tsp"},
  {"name":"Garam Masala","grams":3,"qty":"½ tsp"},{"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Fry chicken strips with ginger garlic paste until white.",
  "Add tomatoes, soy sauce and spices; cook until thick.",
  "Add cubed onion, capsicum and green chillies; stir fry 3–4 minutes so they stay crunchy.",
  "Sprinkle garam masala and serve."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Egg Fried Rice","urdu_name":"ایگ فرائیڈ رائس","category":"Chawal","meal_type":"Dinner","emoji":"🍳","color":"blue",
 "minutes":25,"serves":3,"outside_price_pkr":1100,
 "ingredients":[
  {"name":"Basmati Rice","grams":300,"qty":"1½ cups"},{"name":"Egg","grams":150,"qty":"3"},
  {"name":"Carrot","grams":80,"qty":"1"},{"name":"Peas","grams":80,"qty":"½ cup"},
  {"name":"Capsicum","grams":60,"qty":"½"},{"name":"Soy Sauce","grams":20,"qty":"1½ tbsp"},
  {"name":"Cooking Oil","grams":30,"qty":"2 tbsp"},{"name":"Garlic","grams":10,"qty":"3 cloves"},
  {"name":"Black Pepper","grams":2,"qty":"½ tsp"},{"name":"Salt","grams":4,"qty":"¾ tsp"}],
 "steps":["Boil rice and let it cool (leftover rice works best).",
  "Scramble the eggs in oil and set aside.",
  "Stir fry garlic, carrot, peas and capsicum on high flame.",
  "Add rice, eggs, soy sauce, pepper and salt; toss well."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Samosa","urdu_name":"آلو سموسہ","category":"Chaat","meal_type":"Snack","emoji":"🥟","color":"yellow",
 "minutes":60,"serves":6,"outside_price_pkr":600,
 "ingredients":[
  {"name":"Maida","grams":250,"qty":"2 cups"},{"name":"Potato","grams":400,"qty":"4 medium"},
  {"name":"Peas","grams":100,"qty":"½ cup"},{"name":"Onion","grams":60,"qty":"1 small"},
  {"name":"Cooking Oil","grams":150,"qty":"for dough + frying (absorbed)"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"2 tbsp"},{"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},
  {"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},{"name":"Chaat Masala","grams":4,"qty":"1 tsp"},
  {"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Knead maida with oil and salt into a stiff dough; rest 20 minutes.",
  "Make the filling: mashed potato, peas, onion, chillies, coriander and spices.",
  "Roll, cut and fold into cones, fill and seal the edges.",
  "Deep fry on medium-low flame until crisp and golden (makes 12)."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Pakoray","urdu_name":"پکوڑے","category":"Chaat","meal_type":"Snack","emoji":"🧅","color":"peach",
 "minutes":30,"serves":4,"outside_price_pkr":500,
 "ingredients":[
  {"name":"Besan","grams":200,"qty":"1½ cups"},{"name":"Onion","grams":150,"qty":"2, sliced"},
  {"name":"Potato","grams":100,"qty":"1, thin slices"},{"name":"Spinach","grams":50,"qty":"a handful"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Fresh Coriander","grams":10,"qty":"2 tbsp"},
  {"name":"Cooking Oil","grams":100,"qty":"for frying (absorbed)"},{"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},
  {"name":"Salt","grams":5,"qty":"1 tsp"}],
 "steps":["Mix besan with spices and water into a thick batter.",
  "Add onion, potato, spinach, chillies and coriander.",
  "Drop spoonfuls into hot oil and fry until crisp.",
  "Serve hot with imli or mint chutney."]
}$j$::jsonb, 'seed', null);

-- Garnish is optional: it never makes a dish 'missing' an ingredient
update public.dish_ingredients di
   set is_optional = true
  from public.ingredients i
 where i.id = di.ingredient_id
   and (i.name in ('Fresh Coriander', 'Mint') or (i.name = 'Lemon' and di.grams <= 30));

-- =====================================================================
-- ZAIQA · 05 · GRANTS
-- New Supabase projects don't expose tables to the app automatically.
-- Row Level Security (03_security.sql) still decides WHICH rows a user sees.
-- =====================================================================
grant usage on schema public to anon, authenticated;

grant select on public.categories, public.nutrient_tags, public.ingredients, public.ingredient_aliases,
                public.ingredient_tags, public.substitutes, public.health_conditions, public.condition_rules,
                public.dishes, public.dish_ingredients, public.dish_steps,
                public.v_dish_nutrition, public.v_daily_calories
  to authenticated;

grant select, insert, update, delete on public.profiles, public.profile_conditions, public.favorites,
                                        public.scans, public.scan_items, public.meal_logs
  to authenticated;

grant usage, select on all sequences in schema public to authenticated;

-- Zaiqa · 06 · real photos for the 22 starter dishes
-- Photos: Wikimedia Commons (free licences, see PHOTO_CREDITS.md), stored in this project's Storage.
-- Safe to run more than once. Dishes added later by AI scans keep their own photo.

update dishes d
set image_url = v.url
from (values
  ('Aloo Anday', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-anday.jpg'),
  ('Aloo Gobhi', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-gobhi.jpg'),
  ('Aloo Paratha', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-paratha.jpg'),
  ('Aloo Samosa', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-samosa.jpg'),
  ('Beef Nihari', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/beef-nihari.jpg'),
  ('Bhindi Masala', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/bhindi-masala.jpg'),
  ('Chana Chaat', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chana-chaat.jpg'),
  ('Chana Daal', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chana-daal.jpg'),
  ('Chicken Biryani', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chicken-biryani.jpg'),
  ('Chicken Jalfrezi', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chicken-jalfrezi.jpg'),
  ('Chicken Karahi', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chicken-karahi.jpg'),
  ('Daal Chawal', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/daal-chawal.jpg'),
  ('Desi Omelette', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/desi-omelette.jpg'),
  ('Egg Fried Rice', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/egg-fried-rice.jpg'),
  ('Halwa Puri', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/halwa-puri.jpg'),
  ('Keema Matar', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/keema-matar.jpg'),
  ('Kheer', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/kheer.jpg'),
  ('Lahori Fried Fish', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/lahori-fried-fish.jpg'),
  ('Pakoray', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/pakoray.jpg'),
  ('Sarson Ka Saag', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/sarson-ka-saag.jpg'),
  ('Sheer Khurma', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/sheer-khurma.jpg'),
  ('Yakhni Pulao', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/yakhni-pulao.jpg')
) as v(name, url)
where lower(d.name) = lower(v.name)
  and d.source = 'seed';

-- Check: every starter dish should now have a photo (expect 22)
select count(*) as dishes_with_photo from dishes where source = 'seed' and image_url is not null;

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


-- =====================================================================
-- 08_offers_ratings.sql
-- =====================================================================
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


-- =====================================================================
-- 09_store_history.sql
-- =====================================================================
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


-- =====================================================================
-- 10_rider_photo.sql
-- =====================================================================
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
