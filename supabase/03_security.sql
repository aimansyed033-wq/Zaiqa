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
