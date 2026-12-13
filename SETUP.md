# Zaiqa — Setup Guide

**Snap it. Know it. Cook it.** Expo (React Native) app + Supabase (PostgreSQL) + Gemini AI.

Nothing needs to be installed on your laptop. Everything below is done in the browser and on your phone.

---

## 1. Supabase project (one time, ~10 min)

1. Go to **supabase.com** → sign in → **New project**. Name it `zaiqa`, choose a database password, and pick the region **Singapore** or **Mumbai** (closest to Pakistan).
2. Once it is ready, open **SQL Editor** → **New query**.
3. Open `supabase/zaiqa_setup.sql`, copy **all** of it, paste it in the editor, and click **Run**.
   You should see *Success*. (It is safe to run again; it rebuilds Zaiqa's tables.)
4. **Authentication → Sign In / Providers → Email**: turn **off** "Confirm email"
   so you can log in right after signing up while testing.
5. **Project Settings → API** (or **Connect**): copy the **Project URL** and the **anon / publishable key**.
   Send these two to Claude. (The anon key is meant to be inside apps, so it is safe to share.)

## 2. AI function (one time, ~5 min)

1. In Supabase open **Edge Functions → Deploy a new function → Via Editor**.
2. Name it exactly **`analyze-photo`**.
3. Delete the sample code, paste all of `supabase/functions/analyze-photo/index.ts`, and click **Deploy**.
4. Get a free Gemini key at **aistudio.google.com/apikey** (Create API key).
5. In Supabase: **Edge Functions → Secrets** → add `GEMINI_API_KEY` = your key → Save.

> Without the key the app still works in **demo mode** (sample AI results), so you can test everything else first.

## 3. Open the app on your phone (Expo Go)

1. Install **Expo Go** from the Play Store / App Store.
2. Create a free account at **expo.dev**, and log in to Expo Go with the same account.
3. Claude publishes the app with **EAS Update** and gives you a link / QR code. Open it in Expo Go.
4. After every change Claude publishes again. Close and reopen the app in Expo Go to get the new version.

---

## What is where

| Folder / file | What it is |
|---|---|
| `supabase/01_tables.sql` | 17 tables + 2 views (catalogue, health rules, users, dishes, scans, meal diary) |
| `supabase/02_functions.sql` | Triggers + all SQL functions the app calls (matching, health check, calories, reports) |
| `supabase/03_security.sql` | Row Level Security (each user only sees their own data) + photo storage |
| `supabase/04_seed.sql` | 6 categories, 10 health conditions/allergies, 18 rules, 61 ingredients, ~200 Urdu/English aliases, 23 swaps, 22 desi dishes |
| `supabase/05_grants.sql` | Table permissions for the app (new Supabase projects need these) |
| `supabase/06_dish_photos.sql` | Real photos for the 22 starter dishes (stored in Storage, credits in `PHOTO_CREDITS.md`) |
| `supabase/07_shop_rider.sql` | Shop, orders and riders: 11 tables, triggers, checkout transaction, price comparison, RLS |
| `supabase/08_offers_ratings.sql` | Riders send fare offers and the customer chooses one; store reviews with comments |
| `supabase/09_store_history.sql` | Store order history (paged) and sales per day (GROUP BY + COUNT FILTER) |
| `supabase/10_rider_photo.sql` | Rider profile photo (riders.photo_url), shown to customers |
| `supabase/11_one_account.sql` | One account for everything: every account is a customer and can become a rider or open a store from Profile; Delete account |
| `supabase/12_reorder.sql` | "Order again": puts an old order's items back in the cart (skips what ran out) |
| `supabase/zaiqa_setup.sql` | All the numbered files in one, to paste into Supabase |
| `supabase/functions/analyze-photo` | Edge Function: sends the photo to Gemini and returns what it sees |
| `src/app/` | Customer screens: welcome, login, Home, Recipe, Statistic (report), Scan, Shop, store, cart, orders, order |
| `src/app/seller/`, `seller-*.tsx` | Store owner screens: Orders, Products, My store, register, add product |
| `src/app/rider/`, `rider-register.tsx` | Rider screens: Jobs, Earnings, Profile, register |
| `src/lib/shopApi.ts` | Every database call for shops, orders and riders |
| `src/lib/api.ts` | Every database call the app makes |

## How the database does the work

- **AI only detects.** Gemini says "tomato, onion, egg". SQL does the rest.
- `scan_ingredients` maps words like *tamatar*, *anday*, *dahi* to one ingredient through **ingredient_aliases**. Unknown items are inserted (`source='ai'`, `is_verified=false`), so the database grows by itself.
- `find_dishes` compares your items with every recipe: **missing = 0 → "Cook right now"**, **1–3 → "Just 1–3 items away"**. Kitchen basics (salt, oil, spices, ginger, garlic, green chilli) and garnish are assumed.
- `dish_health` joins your conditions → **condition_rules** → **nutrient_tags** → **ingredient_tags** → the dish's ingredients. New AI ingredients get warnings automatically because rules point at tags, not ingredients. It also warns when one serving is over 40% of your daily target.
- Calories, macros and home cost are **calculated** from grams × per-100 g values (`v_dish_nutrition` view). The meal-diary **trigger** fills in calories itself.
- `save_ai_dish` saves a scanned dish through the same `insert_dish` function the seed data uses, all in one transaction.

## Three sides: customer, store, rider

Every account is a customer, and the app always opens on the customer side.
From **Profile → Earn with Zaiqa** the same account can **Become a rider** (adds a `riders` row) or **Open your store** (adds a `stores` row).
The rider and store screens have **Switch to customer side** to come back.

1. Run `supabase/07_shop_rider.sql` in the SQL Editor (once). It ends with "Zaiqa shop + rider tables are ready".
   Then run `supabase/08_offers_ratings.sql` (once). It ends with "Zaiqa fare offers + ratings are ready".
   Then run `supabase/09_store_history.sql` (once). It ends with "Zaiqa store history is ready".
   Then run `supabase/10_rider_photo.sql` (once). It ends with "Zaiqa rider photos are ready".
   Then run `supabase/11_one_account.sql` (once). Without it, "Become a rider" and "Open your store" show a message asking for this file.
   Then run `supabase/12_reorder.sql` (once). It ends with "Zaiqa "Order again" is ready".
2. To test, use one account for everything, or make separate accounts for the customer, the store and the rider.
3. Store: add the store (tap "Use my location" at the store), then add products.
4. Customer: Shop tab → add to cart → place order.
5. Store: Accept → Start packing → Packed.
6. Rider: go online → Accept job → Picked up → Delivered.

## Publish a new version (from a computer with Node.js)

```bash
npx eas-cli login          # once, with your own Expo account
bash scripts/publish.sh "Shop, store and rider sides"
```
Then fully close Expo Go and open the same `channel-name=main` link again.
