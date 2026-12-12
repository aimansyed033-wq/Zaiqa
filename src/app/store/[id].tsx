import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { Image } from 'expo-image';
import { router, useLocalSearchParams } from 'expo-router';
import { Linking, Pressable, ScrollView, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Empty, Stepper, TopBar } from '../../components/kit';
import { Reviews } from '../../components/Offers';
import { Button, ErrorBox, Loading, T } from '../../components/ui';
import { lastLocation } from '../../lib/location';
import { km, rs, shopApi } from '../../lib/shopApi';
import { colors, pastel, radius } from '../../lib/theme';
import { useCart } from '../../lib/useCart';
import { useData } from '../../lib/useData';

/** One store: its details and every product it sells. */
export default function StorePage() {
  const { id, found } = useLocalSearchParams<{ id: string; found?: string }>();
  const wanted = (found ?? '').split(',').map(Number).filter(Boolean);
  const insets = useSafeAreaInsets();
  const store = useData(() => shopApi.store(Number(id), lastLocation()), [id]);
  const { cart, qtyOf, set, busy } = useCart();

  const s = store.data;
  const ordered = s ? [...s.products.filter((p) => wanted.includes(p.id)), ...s.products.filter((p) => !wanted.includes(p.id))] : [];
  const wantedCount = s ? s.products.filter((p) => wanted.includes(p.id)).length : 0;
  const inThisCart = cart.data?.store.id === Number(id) ? cart.data : null;

  async function change(productId: number, qty: number) {
    await set(productId, qty);
    store.reload();
  }

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title={s?.name ?? 'Store'} fallback="/shop" right={s?.phone ? <Pressable onPress={() => Linking.openURL(`tel:${s.phone}`)} hitSlop={8} style={{ width: 46, alignItems: 'center' }}><Ionicons name="call-outline" size={22} color={colors.ink} /></Pressable> : undefined} />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, paddingBottom: 130, gap: 16 }}>
        {store.error ? <ErrorBox message={store.error} onRetry={store.reload} /> : null}
        {!s && store.loading ? <Loading /> : null}
        {s ? (
          <>
            <View style={{ backgroundColor: pastel.peach.bg, borderRadius: radius.lg, padding: 18, gap: 10 }}>
              <View style={{ flexDirection: 'row', gap: 14, alignItems: 'center' }}>
                <View style={{ width: 60, height: 60, borderRadius: 30, backgroundColor: colors.card, overflow: 'hidden', alignItems: 'center', justifyContent: 'center' }}>
                  {s.logo_url ? <Image source={{ uri: s.logo_url }} style={{ width: 60, height: 60 }} /> : <Text style={{ fontSize: 28 }}>🏪</Text>}
                </View>
                <View style={{ flex: 1 }}>
                  <T w="semibold" style={{ fontSize: 18 }}>
                    {s.name}
                  </T>
                  <T style={{ fontSize: 13, color: colors.inkSoft }}>
                    {s.store_type} · {s.address}, {s.area}
                  </T>
                </View>
              </View>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 14 }}>
                <Info icon="time-outline" text={s.open_now ? t('{n} min delivery', { n: s.eta_minutes }) : t('Closed · opens {t}', { t: s.opens })} />
                {s.distance_km != null ? <Info icon="navigate-outline" text={km(s.distance_km)} /> : null}
                <Info icon="bicycle-outline" text={t('Delivery {fee}', { fee: rs(s.delivery_fee) })} />
                {Number(s.min_order) > 0 ? <Info icon="bag-outline" text={t('Min order {fee}', { fee: rs(s.min_order) })} /> : null}
                {s.rating ? <Info icon="star" text={Number(s.rating).toFixed(1)} /> : null}
                <Info icon="sunny-outline" text={s.opens === s.closes ? 'Open 24 hours' : `${s.opens} – ${s.closes}`} />
              </View>
            </View>

            <T w="semibold" style={{ fontSize: 20 }}>
              {wanted.length ? 'You searched' : 'Products'}
            </T>
            {s.products.length === 0 ? <Empty icon="cube-outline" title="No products yet" /> : null}
            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
              {ordered.map((p, i) => {
                const divider = wanted.length > 0 && i === wantedCount;
                const q = cart.loading && !cart.data ? p.in_cart : qtyOf(p.id);
                return (
                  <View key={p.id}>
                  {divider ? (
                    <View style={{ backgroundColor: colors.bg, paddingHorizontal: 14, paddingVertical: 10 }}>
                      <T w="semibold" style={{ fontSize: 13, color: colors.inkSoft }}>
                        {t('Everything else at {name}', { name: s.name })}
                      </T>
                    </View>
                  ) : null}
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14, borderTopWidth: i && !divider ? 1 : 0, borderColor: colors.line, opacity: p.in_stock ? 1 : 0.5, backgroundColor: wanted.includes(p.id) ? pastel.green.bg : colors.card }}>
                    <View style={{ width: 46, height: 46, borderRadius: 14, backgroundColor: colors.bg, overflow: 'hidden', alignItems: 'center', justifyContent: 'center' }}>
                      {p.image_url ? <Image source={{ uri: p.image_url }} style={{ width: 46, height: 46 }} /> : <Ionicons name="leaf-outline" size={20} color={colors.muted} />}
                    </View>
                    <View style={{ flex: 1 }}>
                      <T w="semibold">{p.name}</T>
                      <T style={{ fontSize: 12.5, color: colors.muted }}>
                        {p.unit}
                        {p.in_stock ? (p.stock <= 5 ? t(' · only {n} left', { n: p.stock }) : '') : t(' · out of stock')}
                      </T>
                    </View>
                    <T w="bold" style={{ marginRight: 6 }}>
                      {rs(p.price)}
                    </T>
                    {!p.in_stock || !s.open_now ? null : q ? (
                      <Stepper value={q} max={p.stock} onChange={(v) => change(p.id, v)} busy={busy === p.id} />
                    ) : (
                      <Pressable onPress={() => change(p.id, 1)} disabled={busy === p.id} style={{ width: 38, height: 38, borderRadius: 19, backgroundColor: colors.solid, alignItems: 'center', justifyContent: 'center' }}>
                        <Ionicons name="add" size={20} color="#fff" />
                      </Pressable>
                    )}
                  </View>
                  </View>
                );
              })}
            </View>

            <Reviews storeId={s.id} />
          </>
        ) : null}
      </ScrollView>

      {inThisCart ? (
        <View style={{ position: 'absolute', left: 20, right: 20, bottom: insets.bottom + 16 }}>
          <Button label={`View cart · ${inThisCart.count} items · ${rs(inThisCart.subtotal)}`} icon="bag-handle-outline" onPress={() => router.push('/cart')} />
        </View>
      ) : null}
    </View>
  );
}

function Info({ icon, text }: { icon: keyof typeof Ionicons.glyphMap; text: string }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
      <Ionicons name={icon} size={15} color={colors.ink} />
      <T style={{ fontSize: 13 }}>{text}</T>
    </View>
  );
}
