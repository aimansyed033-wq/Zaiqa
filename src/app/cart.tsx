import { Ionicons } from '@expo/vector-icons';
import { t } from '../lib/i18n';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, KeyboardAvoidingView, Platform, Pressable, ScrollView, View } from 'react-native';
import { Empty, Field, Stepper, TopBar } from '../components/kit';
import { Button, ErrorBox, Loading, T } from '../components/ui';
import { myLocation, placeName, type Spot } from '../lib/location';
import { rs, shopApi } from '../lib/shopApi';
import { colors, pastel, radius } from '../lib/theme';
import { useCart } from '../lib/useCart';

/** Cart → address → Cash on Delivery → place order (one database transaction). */
export default function CartScreen() {
  const { cart, set, busy } = useCart();
  const [address, setAddress] = useState('');
  const [phone, setPhone] = useState('');
  const [note, setNote] = useState('');
  const [spot, setSpot] = useState<Spot | null>(null);
  const [locating, setLocating] = useState(false);
  const [placing, setPlacing] = useState(false);
  const [filled, setFilled] = useState(false);

  // Fill in the last address used, once
  useEffect(() => {
    const last = cart.data?.last_address;
    if (cart.data && !filled) {
      setFilled(true);
      if (last) {
        setAddress(last.address);
        setPhone(last.phone ?? '');
        if (last.lat != null && last.lng != null) setSpot({ lat: last.lat, lng: last.lng });
      }
    }
  }, [cart.data, filled]);

  async function addGps() {
    setLocating(true);
    const s = await myLocation(true);
    setLocating(false);
    if (!s) {
      Alert.alert('Location is off', 'Allow location for Expo Go in your phone settings, or just type your address.');
      return;
    }
    setSpot(s);
    if (!address.trim()) {
      const p = await placeName(s);
      if (p.line) setAddress(p.line);
    }
  }

  async function place() {
    setPlacing(true);
    try {
      const id = await shopApi.placeOrder(address, spot, phone, note);
      router.replace(`/order/${id}`);
    } catch (e) {
      Alert.alert('Could not place order', e instanceof Error ? e.message : String(e));
      cart.reload();
    } finally {
      setPlacing(false);
    }
  }

  const c = cart.data;
  const subtotal = Number(c?.subtotal ?? 0);
  const fee = Number(c?.store.delivery_fee ?? 0);
  const short = c ? Number(c.store.min_order) - subtotal : 0;
  const allOk = c?.items.every((i) => i.ok) ?? false;

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.bg }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <TopBar
        title="Your cart"
        fallback="/shop"
        right={
          c ? (
            <Pressable
              hitSlop={8}
              onPress={() =>
                Alert.alert('Empty the cart?', '', [
                  { text: 'No', style: 'cancel' },
                  { text: 'Empty', style: 'destructive', onPress: async () => (await shopApi.clearCart(), cart.reload()) },
                ])
              }
              style={{ width: 46, alignItems: 'center' }}
            >
              <Ionicons name="trash-outline" size={21} color={colors.ink} />
            </Pressable>
          ) : undefined
        }
      />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, paddingBottom: 60, gap: 16 }} keyboardShouldPersistTaps="handled">
        {cart.error ? <ErrorBox message={cart.error} onRetry={cart.reload} /> : null}
        {!c && cart.loading ? <Loading /> : null}
        {!c && !cart.loading && !cart.error ? (
          <>
            <Empty icon="bag-handle-outline" title="Your cart is empty" line="Find a store in the Shop tab and add what you need." action={{ label: 'Go to Shop', onPress: () => router.replace('/shop') }} />
          </>
        ) : null}

        {c ? (
          <>
            <Pressable onPress={() => router.push(`/store/${c.store.id}`)} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
              <T w="semibold" style={{ fontSize: 18, flex: 1 }}>
                {c.store.name} <T style={{ color: colors.muted, fontSize: 13 }}>· {c.store.area}</T>
              </T>
              <T w="semibold" style={{ fontSize: 13 }}>
                + Add more
              </T>
            </Pressable>
            {!c.store.open_now ? <ErrorBox message={t('{store} is closed right now. You can order when it opens.', { store: c.store.name })} /> : null}

            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
              {c.items.map((i, n) => (
                <View key={i.product_id} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14, borderTopWidth: n ? 1 : 0, borderColor: colors.line }}>
                  <View style={{ flex: 1 }}>
                    <T w="semibold">{i.name}</T>
                    <T style={{ fontSize: 12.5, color: i.ok ? colors.muted : colors.avoid }}>
                      {i.unit} · {rs(i.price)}
                      {i.ok ? '' : i.stock ? t(' · only {n} left', { n: i.stock }) : t(' · out of stock')}
                    </T>
                  </View>
                  <Stepper value={i.qty} max={i.stock} onChange={(v) => set(i.product_id, v)} busy={busy === i.product_id} />
                  <T w="bold" style={{ minWidth: 70, textAlign: 'right' }}>
                    {rs(i.line)}
                  </T>
                </View>
              ))}
            </View>

            {/* Address */}
            <T w="semibold" style={{ fontSize: 18 }}>
              Deliver to
            </T>
            <Field label="Address" value={address} onChangeText={setAddress} placeholder="House 12, Street 4, Gulberg III" multiline />
            <Pressable onPress={addGps} style={{ flexDirection: 'row', alignItems: 'center', gap: 8, marginTop: -6 }}>
              <Ionicons name={spot ? 'checkmark-circle' : 'locate-outline'} size={18} color={spot ? colors.fit : colors.ink} />
              <T w="semibold" style={{ fontSize: 13 }}>
                {locating ? 'Finding you…' : spot ? 'Location added (helps the rider)' : 'Use my location'}
              </T>
            </Pressable>
            <Field label="Phone for the rider" value={phone} onChangeText={setPhone} placeholder="03xx xxxxxxx" keyboardType="phone-pad" />
            <Field label="Note (optional)" value={note} onChangeText={setNote} placeholder="Ring the bell, gate is green…" />

            {/* Payment */}
            <View style={{ backgroundColor: pastel.green.bg, borderRadius: radius.md, padding: 16, flexDirection: 'row', alignItems: 'center', gap: 12 }}>
              <Ionicons name="cash-outline" size={24} color={colors.ink} />
              <View style={{ flex: 1 }}>
                <T w="semibold">Cash on Delivery</T>
                <T style={{ fontSize: 12.5, color: colors.inkSoft }}>Pay the rider when your order arrives</T>
              </View>
              <Ionicons name="radio-button-on" size={22} color={colors.ink} />
            </View>

            {/* Bill */}
            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 8 }}>
              <Row label="Items" value={rs(subtotal)} />
              <Row label="Delivery fee" value={rs(fee)} />
              <View style={{ height: 1, backgroundColor: colors.line, marginVertical: 4 }} />
              <Row label="Total (cash)" value={rs(subtotal + fee)} bold />
              <T style={{ fontSize: 12, color: colors.muted }}>Arrives in about {c.store.eta_minutes} minutes</T>
            </View>

            {short > 0 ? <ErrorBox message={t('Add {short} more. Minimum order at {store} is {min}.', { short: rs(short), store: c.store.name, min: rs(c.store.min_order) })} /> : null}
            <Button
              label={t('Place order · {total}', { total: rs(subtotal + fee) })}
              icon="checkmark-circle-outline"
              onPress={place}
              loading={placing}
              disabled={!c.store.open_now || short > 0 || !allOk || !address.trim() || !phone.trim()}
            />
          </>
        ) : null}
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

function Row({ label, value, bold }: { label: string; value: string; bold?: boolean }) {
  return (
    <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
      <T w={bold ? 'bold' : 'regular'} style={{ fontSize: bold ? 17 : 14, color: bold ? colors.ink : colors.inkSoft }}>
        {label}
      </T>
      <T w={bold ? 'bold' : 'semibold'} style={{ fontSize: bold ? 17 : 14 }}>
        {value}
      </T>
    </View>
  );
}
