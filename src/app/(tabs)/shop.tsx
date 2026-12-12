import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { Image } from 'expo-image';
import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useMemo, useState } from 'react';
import { Pressable, ScrollView, Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Empty } from '../../components/kit';
import { CircleButton, ErrorBox, Loading, T } from '../../components/ui';
import { myLocation, type Spot } from '../../lib/location';
import { km, rs, shopApi, type ProductHit, type StoreCard } from '../../lib/shopApi';
import { colors, font, pastel, PastelName, radius, shadow } from '../../lib/theme';
import { useCart } from '../../lib/useCart';
import { useData } from '../../lib/useData';

const typeEmoji: Record<string, string> = { Mart: '🛒', Grocery: '🧺', 'Sabzi & Fruit': '🥬', 'Meat & Chicken': '🍗', Dairy: '🥛', Bakery: '🥖' };
const typeColor: PastelName[] = ['peach', 'green', 'blue', 'purple', 'yellow', 'pink'];

/** A store found by a search, with the items it has from that search. */
type Found = { store: StoreCard; has: string[]; ids: number[]; terms: number };

/**
 * Customer Shop tab.
 * Empty search: stores near you. Search "tomato": only the stores that sell tomato.
 * The customer opens the store they like and buys there.
 */
export default function Shop() {
  const params = useLocalSearchParams<{ q?: string }>();
  const [spot, setSpot] = useState<Spot | null>(null);
  const [asked, setAsked] = useState(false);
  const [query, setQuery] = useState(params.q ?? '');
  const [typed, setTyped] = useState(params.q ?? '');
  const { cart } = useCart();

  // "Buy missing items" on a recipe opens this tab with ?q=tomato, onion
  useEffect(() => {
    if (params.q) {
      setTyped(params.q);
      setQuery(params.q);
    }
  }, [params.q]);

  useEffect(() => {
    myLocation().then((s) => {
      setSpot(s);
      setAsked(true);
    });
  }, []);

  const stores = useData(() => (asked ? shopApi.nearbyStores(spot) : Promise.resolve([] as StoreCard[])), [asked, spot?.lat]);
  const hits = useData(() => (query.trim().length >= 2 ? shopApi.searchProducts(query, spot) : Promise.resolve([] as ProductHit[])), [query, spot?.lat]);

  const terms = query.split(',').map((t) => t.trim()).filter((t) => t.length >= 2);

  // Product matches -> one entry per store (stores with more of the items first, then open, then nearest)
  const found = useMemo<Found[]>(() => {
    const byStore = new Map<number, Found>();
    for (const h of hits.data ?? []) {
      let f = byStore.get(h.store_id);
      if (!f) {
        const full = stores.data?.find((s) => s.id === h.store_id);
        f = {
          store: full ?? {
            id: h.store_id,
            name: h.store_name,
            store_type: 'Mart',
            area: h.area,
            city: '',
            logo_url: null,
            distance_km: h.distance_km,
            eta_minutes: h.eta_minutes,
            delivery_fee: h.delivery_fee,
            min_order: 0,
            open_now: h.open_now,
            products: 0,
            rating: null,
          },
          has: [],
          ids: [],
          terms: 0,
        };
        byStore.set(h.store_id, f);
      }
      if (!f.has.includes(h.name)) f.has.push(h.name);
      if (!f.ids.includes(h.product_id)) f.ids.push(h.product_id);
    }
    for (const f of byStore.values()) f.terms = new Set((hits.data ?? []).filter((h) => h.store_id === f.store.id).map((h) => h.term)).size;
    return [...byStore.values()].sort(
      (a, b) =>
        b.terms - a.terms ||
        Number(b.store.open_now) - Number(a.store.open_now) ||
        (a.store.distance_km ?? 9999) - (b.store.distance_km ?? 9999),
    );
  }, [hits.data, stores.data]);

  const count = cart.data?.count ?? 0;
  const searching = query.trim().length >= 2;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 140, gap: 18 }} keyboardShouldPersistTaps="handled">
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <View style={{ flex: 1 }}>
            <T w="semibold" style={{ fontSize: 28, letterSpacing: -0.6 }}>
              Shop
            </T>
            <Pressable onPress={async () => setSpot(await myLocation(true))} style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
              <Ionicons name={spot ? 'location' : 'location-outline'} size={14} color={spot ? colors.fit : colors.muted} />
              <T style={{ fontSize: 13, color: colors.inkSoft }}>{spot ? 'Stores near you' : asked ? 'Location off · tap to use GPS' : 'Finding you…'}</T>
            </Pressable>
          </View>
          <CircleButton icon="receipt-outline" onPress={() => router.push('/orders')} />
          <View>
            <CircleButton icon="bag-handle-outline" bg={count ? colors.solid : colors.card} onPress={() => router.push('/cart')} />
            {count ? (
              <View style={{ position: 'absolute', top: -4, right: -4, backgroundColor: colors.peachDeep, borderRadius: 10, minWidth: 20, height: 20, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 5 }}>
                <T w="bold" style={{ color: '#fff', fontSize: 11 }}>
                  {count}
                </T>
              </View>
            ) : null}
          </View>
        </View>

        {/* Search */}
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: colors.card, borderRadius: radius.pill, paddingHorizontal: 18, height: 54 }}>
          <Ionicons name="search" size={20} color={colors.muted} />
          <TextInput
            value={typed}
            onChangeText={setTyped}
            onSubmitEditing={() => setQuery(typed)}
            returnKeyType="search"
            placeholder={t('Which item? tomato, anday, aata…')}
            placeholderTextColor={colors.muted}
            style={{ flex: 1, fontFamily: font.regular, fontSize: 15, color: colors.ink }}
          />
          {typed ? (
            <Pressable
              hitSlop={10}
              onPress={() => {
                setTyped('');
                setQuery('');
                router.setParams({ q: '' });
              }}
            >
              <Ionicons name="close-circle" size={20} color={colors.muted} />
            </Pressable>
          ) : null}
        </View>
        {typed !== query && typed.trim().length >= 2 ? (
          <Pressable onPress={() => setQuery(typed)} style={{ marginTop: -8 }}>
            <T w="semibold" style={{ fontSize: 13 }}>
              {t('Find stores that have “{q}” →', { q: typed })}
            </T>
          </Pressable>
        ) : null}

        {searching ? (
          <>
            <T w="semibold" style={{ fontSize: 22 }}>
              {hits.data ? t(terms.length > 1 ? (found.length === 1 ? '{n} store has these items' : '{n} stores have these items') : found.length === 1 ? '{n} store has “{q}”' : '{n} stores have “{q}”', { n: found.length, q: terms[0] ?? query }) : t('Searching…')}
            </T>
            {hits.error ? <ErrorBox message={hits.error} onRetry={hits.reload} /> : null}
            {!hits.data && hits.loading ? <Loading /> : null}
            {hits.data && found.length === 0 ? (
              <Empty icon="search-outline" title="No store has it yet" line="Stores add their own products. Try another name, like “pyaz” or “onion”." />
            ) : null}
            {found.map((f, i) => (
              <StoreRow
                key={f.store.id}
                s={f.store}
                i={i}
                extra={t('Has: {list}', { list: f.has.slice(0, 3).join(', ') + (f.has.length > 3 ? '…' : '') }) + (terms.length > 1 ? ' · ' + t('{a} of {b} items', { a: f.terms, b: terms.length }) : '')}
                onPress={() => router.push({ pathname: '/store/[id]', params: { id: String(f.store.id), found: f.ids.join(',') } })}
              />
            ))}
          </>
        ) : (
          <>
            <T w="semibold" style={{ fontSize: 22 }}>
              {spot ? 'Stores near you' : 'All stores'}
            </T>
            {stores.error ? <ErrorBox message={stores.error} onRetry={stores.reload} /> : null}
            {(!stores.data && stores.loading) || !asked ? <Loading /> : null}
            {stores.data?.length === 0 ? <Empty icon="storefront-outline" title="No stores yet" line="When marts in your area join Zaiqa, they show up here." /> : null}
            {stores.data?.map((s, i) => (
              <StoreRow key={s.id} s={s} i={i} onPress={() => router.push(`/store/${s.id}`)} />
            ))}
          </>
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

function StoreRow({ s, i, extra, onPress }: { s: StoreCard; i: number; extra?: string; onPress: () => void }) {
  return (
    <Pressable onPress={onPress} style={[{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 14, flexDirection: 'row', gap: 14, alignItems: 'center', opacity: s.open_now ? 1 : 0.6 }, shadow]}>
      <View style={{ width: 64, height: 64, borderRadius: 32, backgroundColor: pastel[typeColor[i % typeColor.length]].bg, alignItems: 'center', justifyContent: 'center', overflow: 'hidden' }}>
        {s.logo_url ? <Image source={{ uri: s.logo_url }} style={{ width: 64, height: 64 }} contentFit="cover" /> : <Text style={{ fontSize: 30 }}>{typeEmoji[s.store_type] ?? '🛒'}</Text>}
      </View>
      <View style={{ flex: 1, gap: 3 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <T w="semibold" style={{ fontSize: 16, flexShrink: 1 }} numberOfLines={1}>
            {s.name}
          </T>
          {s.rating ? <T style={{ fontSize: 12, color: colors.inkSoft }}>★ {Number(s.rating).toFixed(1)}</T> : null}
        </View>
        <T style={{ fontSize: 12.5, color: colors.inkSoft }} numberOfLines={1}>
          {s.store_type} · {s.area}
          {s.distance_km != null ? ` · ${km(s.distance_km)}` : ''}
        </T>
        {extra ? (
          <T w="medium" style={{ fontSize: 12.5, color: colors.fit }} numberOfLines={1}>
            {extra}
          </T>
        ) : null}
        <View style={{ flexDirection: 'row', gap: 6, flexWrap: 'wrap', marginTop: 2 }}>
          <Badge label={s.open_now ? t('{n} min', { n: s.eta_minutes }) : 'Closed'} color={s.open_now ? 'green' : 'pink'} />
          <Badge label={t('Delivery {fee}', { fee: rs(s.delivery_fee) })} color="yellow" />
          {Number(s.min_order) > 0 ? <Badge label={t('Min {fee}', { fee: rs(s.min_order) })} color="purple" /> : null}
        </View>
      </View>
      <Ionicons name="chevron-forward" size={18} color={colors.muted} />
    </Pressable>
  );
}

function Badge({ label, color }: { label: string; color: PastelName }) {
  return (
    <View style={{ backgroundColor: pastel[color].bg, paddingHorizontal: 9, paddingVertical: 3, borderRadius: radius.pill }}>
      <T w="semibold" style={{ fontSize: 11, color: colors.ink }}>
        {label}
      </T>
    </View>
  );
}
