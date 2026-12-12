// Every database call for the Shop, Orders and Rider parts. Logic lives in supabase/07_shop_rider.sql.
import { t } from './i18n';
import type { Spot } from './location';
import { supabase } from './supabase';

export type OrderStatus = 'placed' | 'accepted' | 'preparing' | 'ready' | 'assigned' | 'picked_up' | 'delivered' | 'rejected' | 'cancelled';

export const STORE_TYPES = ['Mart', 'Grocery', 'Sabzi & Fruit', 'Meat & Chicken', 'Dairy', 'Bakery'] as const;
export const VEHICLES = ['Bike', 'Cycle', 'Rickshaw', 'Car'] as const;

export type StoreCard = {
  id: number;
  name: string;
  store_type: string;
  area: string;
  city: string;
  logo_url: string | null;
  distance_km: number | null;
  eta_minutes: number;
  delivery_fee: number;
  min_order: number;
  open_now: boolean;
  products: number;
  rating: number | null;
};

export type ProductHit = {
  term: string;
  product_id: number;
  name: string;
  unit: string;
  price: number;
  image_url: string | null;
  store_id: number;
  store_name: string;
  area: string;
  distance_km: number | null;
  eta_minutes: number;
  delivery_fee: number;
  open_now: boolean;
  is_cheapest: boolean;
  is_fastest: boolean;
};

export type StoreProduct = { id: number; name: string; unit: string; price: number; stock: number; image_url: string | null; in_stock: boolean; in_cart: number };

export type StoreDetail = Omit<StoreCard, 'products'> & {
  phone: string;
  address: string;
  opens: string;
  closes: string;
  products: StoreProduct[];
};

export type Cart = {
  store: { id: number; name: string; area: string; delivery_fee: number; min_order: number; open_now: boolean; eta_minutes: number };
  items: { product_id: number; name: string; unit: string; price: number; qty: number; stock: number; ok: boolean; line: number }[];
  count: number;
  subtotal: number;
  last_address: { address: string; lat: number | null; lng: number | null; phone: string | null } | null;
};

export type OrderSummary = { id: number; status: OrderStatus; store_name: string; total: number; items: number; created_at: string; expected_at: string };

export type OrderDetail = {
  id: number;
  status: OrderStatus;
  created_at: string;
  updated_at: string;
  delivered_at: string | null;
  expected_at: string;
  eta_minutes: number;
  distance_km: number | null;
  subtotal: number;
  delivery_fee: number;
  total: number;
  note: string | null;
  me: 'customer' | 'shop' | 'rider';
  store: { id: number; name: string; phone: string; address: string; area: string; lat: number | null; lng: number | null };
  customer: { name: string; address: string; lat: number | null; lng: number | null; phone: string | null };
  rider: { name: string; phone: string | null; vehicle: string | null; vehicle_no: string | null; photo_url?: string | null } | null;
  items: { name: string; unit: string; price: number; qty: number; line: number }[];
  history: { status: OrderStatus; at: string }[];
  rating: { store_stars: number; rider_stars: number | null } | null;
};

export type MyStore = {
  id: number;
  name: string;
  store_type: string;
  phone: string;
  address: string;
  area: string;
  city: string;
  lat: number | null;
  lng: number | null;
  delivery_fee: number;
  min_order: number;
  prep_minutes: number;
  logo_url: string | null;
  is_open: boolean;
  open_now: boolean;
  opens: string;
  closes: string;
  products: number;
  new_orders: number;
  orders_today: number;
  sales_today: number;
  rating: number | null;
};

export type MyProduct = {
  id: number;
  name: string;
  unit: string;
  price: number;
  stock: number;
  is_available: boolean;
  image_url: string | null;
  ingredient: string | null;
  updated_at: string;
  old_price: number | null;
};

export type ShopOrder = {
  id: number;
  status: OrderStatus;
  created_at: string;
  total: number;
  subtotal: number;
  customer: string;
  address: string;
  phone: string;
  note: string | null;
  rider: string | null;
  items: { name: string; unit: string; qty: number }[];
};

export type MyRider = {
  name: string;
  photo_url?: string | null;
  phone: string;
  vehicle: string;
  vehicle_no: string | null;
  city: string;
  is_online: boolean;
  active_order: number | null;
  today_trips: number;
  today_earned: number;
  total_trips: number;
  total_earned: number;
  rating: number | null;
};

export type Job = {
  order_id: number;
  store_name: string;
  store_area: string;
  store_address: string;
  to_store_km: number | null;
  trip_km: number | null;
  drop_address: string;
  items: number;
  pay: number;
  cash_to_collect: number;
  waiting_min: number;
  /** My fare offer on this job, if I sent one */
  my_offer: number | null;
  /** How many riders have offered */
  offers: number;
};

export type Trip = { id: number; store_name: string; drop_address: string; pay: number; cash: number; delivered_at: string; stars: number | null; comment: string | null };

/** A rider's fare offer on a packed order */
export type Offer = {
  rider_id: string;
  name: string;
  vehicle: string;
  photo_url?: string | null;
  fare: number;
  to_store_km: number | null;
  mine: boolean;
  rating: number | null;
  ratings: number;
  trips: number;
};

export type HistoryOrder = {
  id: number;
  status: 'delivered' | 'rejected' | 'cancelled';
  created_at: string;
  delivered_at: string | null;
  subtotal: number;
  delivery_fee: number;
  total: number;
  customer: string;
  address: string;
  rider: string | null;
  items: number;
  stars: number | null;
  comment: string | null;
};
export type HistoryDay = { day: string; orders: number; delivered: number; rejected: number; cancelled: number; sales: number };

export type MyRating = { store_stars: number; rider_stars: number | null; comment: string | null };

export type StoreReviews = {
  rating: number | null;
  count: number;
  stars: Record<'1' | '2' | '3' | '4' | '5', number>;
  latest: { stars: number; comment: string; at: string; name: string }[];
};

/** Friendly text for a database error (and a hint when 07_shop_rider.sql has not been run). */
function friendly(message: string) {
  if (/only for (rider|shop) accounts/i.test(message) || /my_sides|delete_my_account/i.test(message)) {
    return 'One account for everything is not set up yet. Run supabase/11_one_account.sql in Supabase → SQL Editor.';
  }
  if (/could not find the function|schema cache|does not exist/i.test(message)) {
    if (/reorder/i.test(message)) {
      return '"Order again" is not set up yet. Run supabase/12_reorder.sql in Supabase → SQL Editor.';
    }
    if (/shop_history|shop_days/i.test(message)) {
      return 'Store history is not set up yet. Run supabase/09_store_history.sql in Supabase → SQL Editor.';
    }
    if (/make_offer|order_offers|choose_offer|withdraw_offer|my_rating|store_reviews|my_offer/i.test(message)) {
      return 'Fare offers and reviews are not set up yet. Run supabase/08_offers_ratings.sql in Supabase → SQL Editor.';
    }
    return 'The shop part of the database is not set up yet. Run supabase/07_shop_rider.sql in Supabase → SQL Editor.';
  }
  return message;
}

async function rpc<T>(fn: string, args?: Record<string, unknown>): Promise<T> {
  const { data, error } = await supabase.rpc(fn, args);
  if (error) throw new Error(friendly(error.message));
  return data as T;
}

const at = (s?: Spot | null) => ({ p_lat: s?.lat ?? null, p_lng: s?.lng ?? null });

export const shopApi = {
  // customer
  nearbyStores: (spot: Spot | null, search?: string) => rpc<StoreCard[]>('nearby_stores', { ...at(spot), p_search: search || null }),
  searchProducts: (query: string, spot: Spot | null) => rpc<ProductHit[]>('search_products', { p_query: query, ...at(spot) }),
  store: (id: number, spot: Spot | null) => rpc<StoreDetail | null>('store_detail', { p_store: id, ...at(spot) }),
  /** Sets the quantity (0 removes). Throws Error('OTHER_STORE:<name>') when the cart holds another store. */
  setCart: (productId: number, qty: number, replace = false) => rpc<number>('add_to_cart', { p_product: productId, p_qty: qty, p_replace: replace }),
  clearCart: () => rpc<null>('clear_cart'),
  cart: (spot: Spot | null) => rpc<Cart | null>('my_cart', at(spot)),
  placeOrder: (address: string, spot: Spot | null, phone: string, note: string) =>
    rpc<number>('place_order', { p_address: address, ...at(spot), p_phone: phone, p_note: note || null }),
  myOrders: () => rpc<OrderSummary[]>('my_orders'),
  /** Puts an old order's items back in the cart (12_reorder.sql) */
  reorder: (id: number) => rpc<{ added: number; skipped: string[] }>('reorder', { p_order: id }),
  order: (id: number) => rpc<OrderDetail | null>('order_detail', { p_order: id }),
  cancelOrder: (id: number) => rpc<null>('cancel_order', { p_order: id }),
  rateOrder: (id: number, storeStars: number, riderStars: number | null, comment: string) =>
    rpc<null>('rate_order', { p_order: id, p_store_stars: storeStars, p_rider_stars: riderStars, p_comment: comment.trim() || null }),
  myRating: (id: number) => rpc<MyRating | null>('my_rating', { p_order: id }),
  storeReviews: (storeId: number) => rpc<StoreReviews>('store_reviews', { p_store: storeId }),
  /** Customer: fare offers from riders (rider: only their own) */
  offers: (id: number) => rpc<Offer[]>('order_offers', { p_order: id }),
  chooseOffer: (id: number, riderId: string) => rpc<null>('choose_offer', { p_order: id, p_rider: riderId }),

  // shop
  shopHistory: (status: string | null, before: string | null) => rpc<HistoryOrder[]>('shop_history', { p_status: status, p_before: before, p_limit: 40 }),
  shopDays: (days = 30) => rpc<HistoryDay[]>('shop_days', { p_days: days }),
  myStore: () => rpc<MyStore | null>('my_store'),
  registerStore: (p: Record<string, unknown>) => rpc<number>('register_store', { p }),
  setStoreOpen: (open: boolean) => rpc<null>('set_store_open', { p_open: open }),
  myProducts: () => rpc<MyProduct[]>('my_products'),
  saveProduct: (p: Record<string, unknown>) => rpc<number>('upsert_product', { p }),
  deleteProduct: (id: number) => rpc<null>('delete_product', { p_id: id }),
  shopOrders: () => rpc<ShopOrder[]>('shop_orders'),
  shopSetStatus: (id: number, status: 'accepted' | 'rejected' | 'preparing' | 'ready') => rpc<null>('shop_set_status', { p_order: id, p_status: status }),

  // rider
  myRider: () => rpc<MyRider | null>('my_rider'),
  /** Has this account opened a store / become a rider? (11_one_account.sql) */
  mySides: () => rpc<{ rider: boolean; shop: boolean }>('my_sides'),
  deleteMyAccount: () => rpc<null>('delete_my_account'),
  registerRider: (p: Record<string, unknown>) => rpc<null>('register_rider', { p }),
  setOnline: (online: boolean, spot: Spot | null) => rpc<null>('set_rider_online', { p_online: online, ...at(spot) }),
  openJobs: (spot: Spot | null) => rpc<Job[]>('open_jobs', at(spot)),
  /** Send my fare (null = the store's delivery fee). The customer chooses one rider. */
  makeOffer: (id: number, fare: number | null) => rpc<null>('make_offer', { p_order: id, p_fare: fare }),
  withdrawOffer: (id: number) => rpc<null>('withdraw_offer', { p_order: id }),
  riderSetStatus: (id: number, status: 'picked_up' | 'delivered') => rpc<null>('rider_set_status', { p_order: id, p_status: status }),
  trips: () => rpc<Trip[]>('rider_trips'),
};

/** Labels and colours for each order status, in the order they happen. */
export const STATUS_STEPS: { key: OrderStatus; label: string; customer: string }[] = [
  { key: 'placed', label: 'New', customer: 'Order placed' },
  { key: 'accepted', label: 'Accepted', customer: 'Store accepted' },
  { key: 'preparing', label: 'Packing', customer: 'Packing your items' },
  { key: 'ready', label: 'Ready', customer: 'Packed, choose a rider' },
  { key: 'assigned', label: 'Rider coming', customer: 'Rider is going to the store' },
  { key: 'picked_up', label: 'On the way', customer: 'On the way to you' },
  { key: 'delivered', label: 'Delivered', customer: 'Delivered' },
];

export const statusLabel = (s: OrderStatus) =>
  s === 'rejected' ? 'Rejected' : s === 'cancelled' ? 'Cancelled' : (STATUS_STEPS.find((x) => x.key === s)?.label ?? s);

export const isFinished = (s: OrderStatus) => s === 'delivered' || s === 'rejected' || s === 'cancelled';

export const rs = (n: number | string | null | undefined) => `Rs ${Math.round(Number(n ?? 0)).toLocaleString('en-US')}`;
export const km = (n: number | string | null | undefined) => (n == null ? '' : `${Number(n) < 1 ? Math.round(Number(n) * 1000) + ' m' : Number(n).toFixed(1) + ' km'}`);
export const timeAgo = (iso: string) => {
  const m = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 60000));
  if (m < 1) return t('just now');
  if (m < 60) return t('{n} min ago', { n: m });
  const h = Math.round(m / 60);
  return h < 24 ? t('{n} h ago', { n: h }) : new Date(iso).toLocaleDateString();
};
