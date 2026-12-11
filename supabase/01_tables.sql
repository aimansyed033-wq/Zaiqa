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
