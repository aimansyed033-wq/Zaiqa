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
