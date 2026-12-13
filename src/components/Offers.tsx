import { Ionicons } from '@expo/vector-icons';
import { t } from '../lib/i18n';
import { Image } from 'expo-image';
import { useEffect, useState } from 'react';
import { Alert, Pressable, Text, TextInput, View } from 'react-native';
import { km, rs, shopApi, type OrderDetail } from '../lib/shopApi';
import { colors, font, pastel, radius } from '../lib/theme';
import { useData } from '../lib/useData';
import { usePoll } from './kit';
import { Button, T } from './ui';

const vehicleEmoji: Record<string, string> = { Bike: '🛵', Cycle: '🚲', Car: '🚗', Rickshaw: '🛺' };

/* ------------------------------------------------------------------ */
/* RIDER: send a fare for a packed order                               */
/* ------------------------------------------------------------------ */

/**
 * The store's fee is the starting fare. The rider can accept it as it is,
 * or move it up/down and send their own fare. The customer then chooses one rider.
 */
export function FareOffer({ orderId, storeFee, myOffer, offers, disabled, onChanged }: { orderId: number; storeFee: number; myOffer: number | null; offers: number; disabled?: boolean; onChanged: () => void }) {
  const [fare, setFare] = useState(Number(myOffer ?? storeFee));
  const [editing, setEditing] = useState(myOffer == null);
  const [busy, setBusy] = useState(false);
  const fee = Number(storeFee);

  useEffect(() => {
    if (myOffer != null) {
      setFare(Number(myOffer));
      setEditing(false);
    }
  }, [myOffer]);

  async function send(value: number | null) {
    setBusy(true);
    try {
      await shopApi.makeOffer(orderId, value);
      setEditing(false);
      onChanged();
    } catch (e) {
      Alert.alert('Could not send', e instanceof Error ? e.message : String(e));
      onChanged();
    } finally {
      setBusy(false);
    }
  }

  async function takeBack() {
    setBusy(true);
    try {
      await shopApi.withdrawOffer(orderId);
      setEditing(true);
      onChanged();
    } finally {
      setBusy(false);
    }
  }

  const others = Math.max(0, offers - (myOffer != null ? 1 : 0));

  // Already offered: show it and wait for the customer
  if (myOffer != null && !editing) {
    return (
      <View style={{ backgroundColor: pastel.green.bg, borderRadius: radius.md, padding: 14, gap: 10 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <Ionicons name="hourglass-outline" size={20} color={colors.ink} />
          <View style={{ flex: 1 }}>
            <T w="semibold">{t('Your offer: {fare}', { fare: rs(myOffer) })}</T>
            <T style={{ fontSize: 12.5, color: colors.inkSoft }}>
              {t('Waiting for the customer to choose') + (others ? t(' · {n} other riders offered', { n: others }) : '')}
            </T>
          </View>
        </View>
        <View style={{ flexDirection: 'row', gap: 8 }}>
          <Pressable disabled={busy} onPress={() => setEditing(true)} style={smallBtn}>
            <T w="semibold" style={{ fontSize: 13 }}>
              Change fare
            </T>
          </Pressable>
          <Pressable disabled={busy} onPress={takeBack} style={smallBtn}>
            <T w="semibold" style={{ fontSize: 13, color: colors.avoid }}>
              Take back
            </T>
          </Pressable>
        </View>
      </View>
    );
  }

  const step = (d: number) => setFare((f) => Math.min(2000, Math.max(20, f + d)));

  return (
    <View style={{ gap: 10 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', backgroundColor: colors.bg, borderRadius: radius.pill, padding: 5 }}>
        <Pressable onPress={() => step(-10)} style={roundBtn} hitSlop={4}>
          <Ionicons name="remove" size={20} color={colors.ink} />
        </Pressable>
        <View style={{ flex: 1, alignItems: 'center' }}>
          <T style={{ fontSize: 11.5, color: colors.muted }}>{fare === fee ? t("Store's fee") : fare > fee ? t("Rs {n} more than store's fee", { n: fare - fee }) : t("Rs {n} less than store's fee", { n: fee - fare })}</T>
          <T w="bold" style={{ fontSize: 22, letterSpacing: -0.5 }}>
            {rs(fare)}
          </T>
        </View>
        <Pressable onPress={() => step(10)} style={roundBtn} hitSlop={4}>
          <Ionicons name="add" size={20} color={colors.ink} />
        </Pressable>
      </View>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        {[20, 40, 60].map((d) => (
          <Pressable key={d} onPress={() => setFare(Math.min(2000, fee + d))} style={[smallBtn, { flex: 1, backgroundColor: fare === fee + d ? colors.solid : colors.bg }]}>
            <T w="semibold" style={{ fontSize: 12.5, color: fare === fee + d ? '#fff' : colors.ink }}>
              +{d}
            </T>
          </Pressable>
        ))}
        {fare !== fee ? (
          <Pressable onPress={() => setFare(fee)} style={[smallBtn, { flex: 1, backgroundColor: colors.bg }]}>
            <T w="semibold" style={{ fontSize: 12.5 }}>
              Reset
            </T>
          </Pressable>
        ) : null}
      </View>
      <Button
        style={{ height: 48 }}
        disabled={disabled}
        loading={busy}
        icon={fare === fee ? 'checkmark' : 'paper-plane-outline'}
        label={fare === fee ? t('Accept at {fare}', { fare: rs(fare) }) : t('Offer {fare}', { fare: rs(fare) })}
        onPress={() => send(fare === fee ? null : fare)}
      />
      {offers > 0 && myOffer == null ? (
        <T style={{ fontSize: 12, color: colors.muted, textAlign: 'center' }}>
          {t('{n} riders have offered already', { n: offers })}
        </T>
      ) : null}
    </View>
  );
}

/* ------------------------------------------------------------------ */
/* CUSTOMER: choose a rider from the offers                            */
/* ------------------------------------------------------------------ */

export function OffersList({ order, onChosen }: { order: OrderDetail; onChosen: () => void }) {
  const offers = useData(() => shopApi.offers(order.id), [order.id]);
  const [busy, setBusy] = useState<string | null>(null);
  usePoll(() => offers.reload(), 5000);
  const list = offers.data ?? [];

  function choose(riderId: string, name: string, fare: number) {
    const total = Number(order.subtotal) + Number(fare);
    Alert.alert(t('Choose {name}?', { name }), t('Delivery {fare}. You will pay {total} in cash.', { fare: rs(fare), total: rs(total) }), [
      { text: 'Not yet', style: 'cancel' },
      {
        text: 'Choose',
        onPress: async () => {
          setBusy(riderId);
          try {
            await shopApi.chooseOffer(order.id, riderId);
            onChosen();
          } catch (e) {
            Alert.alert('Could not choose', e instanceof Error ? e.message : String(e));
            offers.reload();
          } finally {
            setBusy(null);
          }
        },
      },
    ]);
  }

  return (
    <View style={{ gap: 10 }}>
      <View style={{ flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'space-between' }}>
        <T w="semibold" style={{ fontSize: 20 }}>
          Choose your rider
        </T>
        <T style={{ fontSize: 12.5, color: colors.muted }}>{t("Store's fee {fee}", { fee: rs(order.delivery_fee) })}</T>
      </View>

      {offers.error ? <T style={{ color: colors.avoid, fontSize: 13 }}>{offers.error}</T> : null}

      {list.length === 0 && !offers.error ? (
        <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          <Text style={{ fontSize: 26 }}>⏳</Text>
          <View style={{ flex: 1 }}>
            <T w="semibold">Waiting for riders</T>
            <T style={{ fontSize: 13, color: colors.inkSoft }}>Riders near the store are seeing your order. Their fares will show up here.</T>
          </View>
        </View>
      ) : null}

      {list.map((o, i) => (
        <View key={o.rider_id} style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 14, flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          <View style={{ width: 54, height: 54, borderRadius: 27, backgroundColor: pastel.blue.bg, alignItems: 'center', justifyContent: 'center', overflow: 'hidden' }}>
            {o.photo_url ? <Image source={{ uri: o.photo_url }} style={{ width: 54, height: 54 }} contentFit="cover" /> : <Text style={{ fontSize: 24 }}>{vehicleEmoji[o.vehicle] ?? '🛵'}</Text>}
          </View>
          <View style={{ flex: 1, gap: 2 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <T w="semibold" numberOfLines={1} style={{ flexShrink: 1 }}>
                {o.name}
              </T>
              {i === 0 && list.length > 1 ? <Tag label="Cheapest" bg={pastel.green.bg} /> : null}
            </View>
            <T style={{ fontSize: 12.5, color: colors.inkSoft }} numberOfLines={1}>
              {(o.rating ? `★ ${Number(o.rating).toFixed(1)}` : t('New rider')) + ' · ' + t('{n} trips', { n: o.trips }) + (o.to_store_km != null ? t(' · {km} from store', { km: km(o.to_store_km) }) : '')}
            </T>
          </View>
          <View style={{ alignItems: 'flex-end', gap: 6 }}>
            <T w="bold" style={{ fontSize: 17 }}>
              {rs(o.fare)}
            </T>
            <Pressable disabled={!!busy} onPress={() => choose(o.rider_id, o.name, o.fare)} style={{ backgroundColor: colors.solid, borderRadius: radius.pill, paddingHorizontal: 14, height: 34, alignItems: 'center', justifyContent: 'center', opacity: busy && busy !== o.rider_id ? 0.4 : 1 }}>
              <T w="semibold" style={{ color: '#fff', fontSize: 13 }}>
                {busy === o.rider_id ? '…' : 'Choose'}
              </T>
            </Pressable>
          </View>
        </View>
      ))}
    </View>
  );
}

/* ------------------------------------------------------------------ */
/* CUSTOMER: rate the store and the rider                              */
/* ------------------------------------------------------------------ */

const storeWords = ['', 'Bad', 'Not good', 'Okay', 'Good', 'Excellent'];

export function RateCard({ order, onDone }: { order: OrderDetail; onDone: () => void }) {
  const mine = useData(() => shopApi.myRating(order.id), [order.id]);
  const [store, setStore] = useState(order.rating?.store_stars ?? 0);
  const [rider, setRider] = useState(order.rating?.rider_stars ?? 0);
  const [comment, setComment] = useState('');
  const [editing, setEditing] = useState(!order.rating);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (mine.data?.comment) setComment(mine.data.comment);
  }, [mine.data?.comment]);

  async function save() {
    setSaving(true);
    try {
      await shopApi.rateOrder(order.id, store, rider || null, comment);
      setEditing(false);
      onDone();
      mine.reload();
    } catch (e) {
      Alert.alert('Could not save', e instanceof Error ? e.message : String(e));
    } finally {
      setSaving(false);
    }
  }

  // Already rated: a small summary
  if (!editing && order.rating) {
    return (
      <View style={{ backgroundColor: pastel.yellow.bg, borderRadius: radius.lg, padding: 18, gap: 8 }}>
        <T w="semibold" style={{ fontSize: 17 }}>
          Thanks for rating! 💛
        </T>
        <T>
          {order.store.name}: {'★'.repeat(order.rating.store_stars)}
          {order.rating.rider_stars && order.rider ? `   ·   ${order.rider.name}: ${'★'.repeat(order.rating.rider_stars)}` : ''}
        </T>
        {mine.data?.comment ? <T style={{ color: colors.inkSoft, fontStyle: 'italic' }}>“{mine.data.comment}”</T> : null}
        <Pressable onPress={() => setEditing(true)}>
          <T w="semibold" style={{ fontSize: 13 }}>
            Change rating →
          </T>
        </Pressable>
      </View>
    );
  }

  return (
    <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 14 }}>
      <T w="semibold" style={{ fontSize: 18 }}>
        How was your order?
      </T>
      <StarRow emoji="🏪" who={order.store.name} what="Items and packing" value={store} onChange={setStore} />
      {order.rider ? <StarRow emoji="🛵" who={order.rider.name} what="Delivery" value={rider} onChange={setRider} /> : null}
      <TextInput
        value={comment}
        onChangeText={setComment}
        placeholder={t('Anything to tell others? (optional)')}
        placeholderTextColor={colors.muted}
        multiline
        maxLength={300}
        style={{ fontFamily: font.regular, fontSize: 14, color: colors.ink, backgroundColor: colors.bg, borderRadius: radius.md, padding: 14, minHeight: 70, textAlignVertical: 'top' }}
      />
      <Button label={order.rating ? 'Update rating' : 'Send rating'} icon="star" disabled={!store} loading={saving} onPress={save} />
    </View>
  );
}

function StarRow({ emoji, who, what, value, onChange }: { emoji: string; who: string; what: string; value: number; onChange: (v: number) => void }) {
  return (
    <View style={{ gap: 8 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
        <Text style={{ fontSize: 18 }}>{emoji}</Text>
        <View style={{ flex: 1 }}>
          <T w="semibold" numberOfLines={1}>
            {who}
          </T>
          <T style={{ fontSize: 12, color: colors.muted }}>{what}</T>
        </View>
        {value ? (
          <T w="semibold" style={{ fontSize: 12.5, color: colors.inkSoft }}>
            {storeWords[value]}
          </T>
        ) : null}
      </View>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        {[1, 2, 3, 4, 5].map((n) => (
          <Pressable key={n} onPress={() => onChange(n)} hitSlop={4} style={{ flex: 1, height: 44, borderRadius: 12, backgroundColor: n <= value ? pastel.yellow.bg : colors.bg, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name={n <= value ? 'star' : 'star-outline'} size={22} color={n <= value ? colors.yellowDeep : colors.muted} />
          </Pressable>
        ))}
      </View>
    </View>
  );
}

function Tag({ label, bg }: { label: string; bg: string }) {
  return (
    <View style={{ backgroundColor: bg, borderRadius: radius.pill, paddingHorizontal: 7, paddingVertical: 2 }}>
      <T w="semibold" style={{ fontSize: 10.5 }}>
        {label}
      </T>
    </View>
  );
}

const smallBtn = { height: 36, borderRadius: radius.pill, get backgroundColor() { return colors.card; }, paddingHorizontal: 14, alignItems: 'center' as const, justifyContent: 'center' as const };
const roundBtn = { width: 44, height: 44, borderRadius: 22, get backgroundColor() { return colors.card; }, alignItems: 'center' as const, justifyContent: 'center' as const };

/* ------------------------------------------------------------------ */
/* Store reviews (customer store page + the store owner's own screen)  */
/* ------------------------------------------------------------------ */

export function Reviews({ storeId, title = 'Ratings & reviews' }: { storeId: number; title?: string }) {
  const r = useData(() => shopApi.storeReviews(storeId), [storeId]);
  const d = r.data;
  if (!d) return null;
  return (
    <View style={{ gap: 10 }}>
      <T w="semibold" style={{ fontSize: 20 }}>
        {title}
      </T>
      {d.count === 0 ? (
        <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18 }}>
          <T style={{ color: colors.inkSoft }}>No ratings yet. Customers rate a store after their order is delivered.</T>
        </View>
      ) : (
        <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 14 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 18 }}>
            <View style={{ alignItems: 'center' }}>
              <T w="bold" style={{ fontSize: 38, letterSpacing: -1 }}>
                {Number(d.rating).toFixed(1)}
              </T>
              <T style={{ color: colors.yellowDeep }}>{'★'.repeat(Math.round(Number(d.rating)))}</T>
              <T style={{ fontSize: 12, color: colors.muted }}>
                {t('{n} ratings', { n: d.count })}
              </T>
            </View>
            <View style={{ flex: 1, gap: 4 }}>
              {(['5', '4', '3', '2', '1'] as const).map((k) => (
                <View key={k} style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                  <T style={{ fontSize: 12, width: 10 }}>{k}</T>
                  <View style={{ flex: 1, height: 6, borderRadius: 3, backgroundColor: colors.bg, overflow: 'hidden' }}>
                    <View style={{ width: `${(d.stars[k] / d.count) * 100}%`, height: 6, backgroundColor: colors.yellowDeep }} />
                  </View>
                </View>
              ))}
            </View>
          </View>
          {d.latest.map((x, i) => (
            <View key={i} style={{ borderTopWidth: 1, borderColor: colors.line, paddingTop: 12, gap: 4 }}>
              <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
                <T w="semibold">{x.name}</T>
                <T style={{ color: colors.yellowDeep }}>{'★'.repeat(x.stars)}</T>
              </View>
              <T style={{ color: colors.inkSoft, fontSize: 13.5 }}>{x.comment}</T>
            </View>
          ))}
        </View>
      )}
    </View>
  );
}
