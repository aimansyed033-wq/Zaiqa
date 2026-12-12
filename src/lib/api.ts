// Every call to the database goes through here. All logic lives in SQL functions (supabase/02_functions.sql).
import { decode } from 'base64-arraybuffer';
import type { PastelName } from './theme';
import { supabase } from './supabase';

export type Health = 'fit' | 'careful' | 'avoid';

export type DishListItem = {
  id: number;
  name: string;
  urdu_name: string | null;
  emoji: string;
  color: PastelName;
  image_url: string | null;
  category: string | null;
  meal_type: string;
  kcal: number;
  minutes: number;
  source: 'seed' | 'ai';
  health: Health;
  is_favorite: boolean;
};

export type DishIngredient = {
  id: number;
  name: string;
  qty: string;
  grams: number;
  is_staple: boolean;
  is_optional: boolean;
  have: boolean | null;
  substitutes: { use: string; note: string | null }[];
};

export type DishDetail = {
  id: number;
  name: string;
  urdu_name: string | null;
  category: string | null;
  meal_type: string;
  emoji: string;
  color: PastelName;
  image_url: string | null;
  minutes: number;
  serves: number;
  source: 'seed' | 'ai';
  is_verified: boolean;
  youtube_url: string;
  kcal: number;
  grams: number;
  protein: number;
  carbs: number;
  fat: number;
  cost_home: number;
  cost_outside: number | null;
  health: Health;
  warnings: string[];
  is_favorite: boolean;
  ingredients: DishIngredient[];
  steps: string[];
};

export type Match = {
  dish_id: number;
  dish_name: string;
  emoji: string;
  color: PastelName;
  image_url: string | null;
  kcal: number;
  minutes: number;
  have_count: number;
  missing_count: number;
  missing: string[];
  health: Health;
};

export type Category = { id: number; name: string; emoji: string; color: PastelName };

export type Today = {
  name: string;
  target: number;
  eaten: number;
  left: number;
  meals: { id: number; dish_id: number; name: string; emoji: string; color: PastelName; kcal: number; servings: number }[];
};

export type Week = {
  from: string;
  to: string;
  target: number;
  days: { date: string; kcal: number }[];
  kcal: number;
  protein: number;
  carbs: number;
  fat: number;
  meals: number;
};

export type Profile = {
  id: string;
  full_name: string;
  target: number;
  selected: number[];
  options: { id: number; name: string; kind: 'condition' | 'allergy' }[];
  /** conditions / allergies the user typed in themselves */
  custom?: { id: number; name: string; kind: 'condition' | 'allergy' }[];
};

/** Edit profile screen */
export type Account = { full_name: string; phone: string | null; email: string | null; avatar_url?: string | null; address: string | null; lat: number | null; lng: number | null };

/** What the AI returns for one ingredient (also what we send back to SQL). */
export type AIIngredient = {
  name: string;
  confidence?: number;
  kcal_per_100g?: number;
  protein_g?: number;
  carbs_g?: number;
  fat_g?: number;
  price_per_kg?: number;
  tags?: string[];
  grams?: number;
  qty?: string;
  optional?: boolean;
};

export type AIDish = {
  demo?: boolean;
  is_food: boolean;
  name: string;
  urdu_name?: string;
  category?: string;
  meal_type?: string;
  emoji?: string;
  minutes?: number;
  serves?: number;
  outside_price_pkr?: number;
  confidence?: number;
  ingredients: AIIngredient[];
  steps: string[];
  substitutes?: { ingredient: string; substitute: string; note?: string }[];
};

async function rpc<T>(fn: string, args?: Record<string, unknown>): Promise<T> {
  const { data, error } = await supabase.rpc(fn, args);
  if (error) throw new Error(error.message);
  return data as T;
}

export const api = {
  categories: async () => {
    const { data, error } = await supabase.from('categories').select('*').order('id');
    if (error) throw new Error(error.message);
    return data as Category[];
  },
  listDishes: (search?: string, category?: string | null, favorites = false) =>
    rpc<DishListItem[]>('list_dishes', { p_search: search || null, p_category: category || null, p_favorites: favorites }),
  getDish: (id: number, have?: number[] | null) => rpc<DishDetail | null>('get_dish', { p_dish: id, p_have: have?.length ? have : null }),
  findDishes: (ids: number[], maxMissing = 3) => rpc<Match[]>('find_dishes', { p_ingredient_ids: ids, p_max_missing: maxMissing }),
  scanIngredients: (imageUrl: string | null, ai: unknown, items: AIIngredient[]) =>
    rpc<{ ingredient_id: number; ingredient_name: string; is_new: boolean }[]>('scan_ingredients', {
      p_image_url: imageUrl,
      p_ai: ai,
      p_items: items,
    }),
  saveAIDish: (dish: AIDish, imageUrl: string | null) => rpc<number>('save_ai_dish', { p_dish: dish, p_image_url: imageUrl }),
  logMeal: (dishId: number, servings = 1) => rpc<number>('log_meal', { p_dish: dishId, p_servings: servings }),
  deleteMeal: (id: number) => rpc<null>('delete_meal', { p_id: id }),
  today: () => rpc<Today | null>('today_summary'),
  week: () => rpc<Week>('weekly_report'),
  toggleFavorite: (dishId: number) => rpc<boolean>('toggle_favorite', { p_dish: dishId }),
  profile: () => rpc<Profile | null>('get_profile'),
  saveProfile: (name: string, target: number, conditionIds: number[]) =>
    rpc<null>('save_profile', { p_full_name: name, p_target: target, p_condition_ids: conditionIds }),
  addCustomHealth: (kind: 'condition' | 'allergy', name: string) => rpc<{ known: boolean; id?: number }>('add_custom_health', { p_kind: kind, p_name: name }),
  removeCustomHealth: (id: number) => rpc<null>('remove_custom_health', { p_id: id }),
  account: () => rpc<Account | null>('get_account'),
  saveAccount: (a: { name: string; phone: string; address: string; lat: number | null; lng: number | null }) =>
    rpc<null>('save_account', { p_full_name: a.name, p_phone: a.phone, p_address: a.address, p_lat: a.lat, p_lng: a.lng }),
  /** Set (or remove with null) the profile picture. */
  setAvatar: (url: string | null) => rpc<null>('set_avatar', { p_url: url }),

  /** Uploads a JPEG (base64) to the 'scans' bucket; returns its public URL, or null if the upload fails. */
  uploadPhoto: async (base64: string): Promise<string | null> => {
    const { data: u } = await supabase.auth.getUser();
    if (!u.user) return null;
    const path = `${u.user.id}/${Date.now()}.jpg`;
    const { error } = await supabase.storage.from('scans').upload(path, decode(base64), { contentType: 'image/jpeg' });
    if (error) return null;
    return supabase.storage.from('scans').getPublicUrl(path).data.publicUrl;
  },

  /** Sends the photo to the Edge Function, which asks Gemini what is in it. */
  analyze: async <T>(mode: 'dish' | 'ingredients', base64: string): Promise<T & { demo?: boolean }> => {
    const { data, error } = await supabase.functions.invoke('analyze-photo', {
      body: { mode, image_base64: base64, mime_type: 'image/jpeg' },
    });
    if (error) {
      let msg = error.message;
      try {
        const body = await (error as { context?: Response }).context?.json();
        if (body?.error) msg = body.error;
      } catch {
        /* keep the original message */
      }
      if (/not found|404/i.test(msg)) msg = 'The AI function "analyze-photo" is not deployed in Supabase yet.';
      throw new Error(msg);
    }
    if (data?.error) throw new Error(data.error);
    return data as T & { demo?: boolean };
  },
};

/** Calorie range for one serving of an AI dish, before it is saved (the saved value comes from SQL). */
export function estimateKcal(d: AIDish) {
  const total = (d.ingredients ?? []).reduce((s, i) => s + ((i.grams ?? 0) * (i.kcal_per_100g ?? 0)) / 100, 0);
  const per = total / Math.max(d.serves ?? 2, 1);
  return { low: Math.round(per * 0.85), high: Math.round(per * 1.15) };
}
