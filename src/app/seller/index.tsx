import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { router } from 'expo-router';
import { useState } from 'react';
import { Alert, Pressable, ScrollView, Switch, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Empty, usePoll } from '../../components/kit';
import { Button, ErrorBox, Loading, T } from '../../components/ui';
import { rs, shopApi, type OrderStatus, type ShopOrder } from '../../lib/shopApi';
import { colors, pastel, PastelName, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

// Orders are grouped by what the store has to do next
type Lane = 'new' | 'packing' | 'rider' | 'done';
const LANES: { key: Lane; label: string; emoji: string; color: PastelName }[] = [
  { key: 'new', label: 'New', emoji: '🔔', color: 'yellow' },
  { key: 'packing', label: 'Packing', emoji: '🛍️', color: 'purple' },
  { key: 'rider', label: 'With rider', emoji: '🛵', color: 'blue' },
  { key: 'done', label: 'Done', emoji: '✅', color: 'green' },
];
const laneOf = (s: OrderStatus): Lane =>
  s === 'placed' ? 'new' : s === 'accepted' || s === 'preparing' ? 'packing' : s === 'ready' || s === 'assigned' || s === 'picked_up' ? 'rider' : 'done';
const stageOf: Record<OrderStatus, number> = { placed: 0, accepted: 0, preparing: 1, ready: 1, assigned: 2, picked_up: 2, delivered: 3, rejected: -1, cancelled: -1 };

const minsSince = (iso: string) => Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 60000));

/** Store owner: every order is a ticket with one big "next step" button. */
export default function SellerOrders() {
  const store = useData(() => shopApi.myStore());
  const orders = useData(() => shopApi.shopOrders());
  const [lane, setLane] = useState<Lane>('new');
  const [busy, setBusy] = useState<number | null>(null);
  usePoll(() => {
    orders.reload();
    store.reload();
  }, 10000);

  async function move(o: ShopOrder, status: 'accepted' | 'rejected' | 'preparing' | 'ready') {
    setBusy(o.id);
    try {
      await shopApi.shopSetStatus(o.id, status);
      await Promise.all([orders.reload(), store.reload()]);
    } catch (e) {
      Alert.alert('Could not update', e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(null);
    }
  }

  async function toggleOpen(v: boolean) {
    try {
      await shopApi.setStoreOpen(v);
      store.reload();
    } catch (e) {
      Alert.alert('Could not change', e instanceof Error ? e.message : String(e));
    }
  }

  const s = store.data;
  const all = orders.data ?? [];
  const list = all.filter((o) => laneOf(o.status) === lane);
  const count = (l: Lane) => all.filter((o) => laneOf(o.status) === l).length;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ paddingBottom: 140, gap: 16 }}>
        {/* Store bar */}
        <View style={{ paddingHorizontal: 20, paddingTop: 20, flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          <View style={{ flex: 1 }}>
            <T w="semibold" style={{ fontSize: 26, letterSpacing: -0.6 }} numberOfLines={1}>
              {s?.name ?? ' '}
            </T>
            {s ? (
              <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 4, marginTop: 2 }}>
                <Ionicons name="location-outline" size={14} color={colors.inkSoft} style={{ marginTop: 2 }} />
                <T style={{ fontSize: 13, color: colors.inkSoft, flex: 1, lineHeight: 18 }} numberOfLines={2}>
                  {`${s.address}, ${s.area}`}
                </T>
              </View>
            ) : null}
          </View>
          {s ? (
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, backgroundColor: s.open_now ? colors.solid : colors.card, borderRadius: radius.pill, paddingLeft: 12, paddingRight: 4, height: 40 }}>
              <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: s.open_now ? colors.greenDeep : colors.avoid }} />
              <T w="semibold" style={{ fontSize: 13, color: s.open_now ? '#fff' : colors.ink }}>
                {s.open_now ? 'Open' : 'Closed'}
              </T>
              <Switch value={s.is_open} onValueChange={toggleOpen} trackColor={{ true: colors.greenDeep, false: colors.line }} thumbColor="#fff" style={{ transform: [{ scale: 0.8 }] }} />
            </View>
          ) : null}
        </View>
        {s && s.is_open && !s.open_now ? (
          <T style={{ fontSize: 12.5, color: colors.muted, marginTop: -10, paddingHorizontal: 20 }}>
            {t('Outside your hours ({opens}–{closes}), so customers see you as closed.', { opens: s.opens, closes: s.closes })}
          </T>
        ) : null}

        {/* Lanes */}
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ paddingHorizontal: 20, gap: 10 }}>
          {LANES.map((l) => {
            const on = l.key === lane;
            const n = count(l.key);
            return (
              <Pressable
                key={l.key}
                onPress={() => setLane(l.key)}
                style={{ width: 96, borderRadius: radius.md, padding: 12, gap: 6, backgroundColor: on ? colors.solid : pastel[l.color].bg }}
              >
                <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' }}>
                  <Text style={{ fontSize: 18 }}>{l.emoji}</Text>
                  <T w="bold" style={{ fontSize: 20, color: on ? '#fff' : colors.ink }}>
                    {n}
                  </T>
                </View>
                <T w="semibold" style={{ fontSize: 12.5, color: on ? '#fff' : colors.ink }}>
                  {l.label}
                </T>
              </Pressable>
            );
          })}
        </ScrollView>

        <View style={{ paddingHorizontal: 20, gap: 14 }}>
          {orders.error ? <ErrorBox message={orders.error} onRetry={orders.reload} /> : null}
          {!orders.data && orders.loading ? <Loading /> : null}
          {orders.data && list.length === 0 ? (
            <Empty
              icon={lane === 'new' ? 'notifications-outline' : 'file-tray-outline'}
              title={lane === 'new' ? 'No new orders' : lane === 'packing' ? 'Nothing to pack' : lane === 'rider' ? 'No orders with riders' : 'No finished orders yet'}
              line={lane === 'new' ? 'New orders show up here by themselves.' : undefined}
            />
          ) : null}
          {list.map((o) => (
            <Ticket key={o.id} o={o} busy={busy === o.id} onMove={(st) => move(o, st)} />
          ))}
        </View>
      </ScrollView>
    </SafeAreaView>
  );
}

/** One order as a receipt-style ticket. */
function Ticket({ o, busy, onMove }: { o: ShopOrder; busy: boolean; onMove: (s: 'accepted' | 'rejected' | 'preparing' | 'ready') => void }) {
  const l = LANES.find((x) => x.key === laneOf(o.status))!;
  const waited = minsSince(o.created_at);
  const late = o.status === 'placed' && waited >= 5;
  const stage = stageOf[o.status];
  const qty = o.items.reduce((n, i) => n + i.qty, 0);
  const stopped = o.status === 'rejected' || o.status === 'cancelled';

  return (
    <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
      {/* Head */}
      <Pressable onPress={() => router.push(`/order/${o.id}`)} style={{ backgroundColor: stopped ? colors.avoidBg : pastel[l.color].bg, paddingHorizontal: 16, paddingVertical: 12, flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        <T w="extrabold" style={{ fontSize: 26, letterSpacing: -0.8 }}>
          #{o.id}
        </T>
        <View style={{ flex: 1 }}>
          <T w="semibold" numberOfLines={1}>
            {o.customer}
          </T>
          <T style={{ fontSize: 12, color: colors.inkSoft }} numberOfLines={1}>
            {o.address}
          </T>
        </View>
        <View style={{ alignItems: 'flex-end' }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4, backgroundColor: late ? colors.avoid : colors.glass, borderRadius: radius.pill, paddingHorizontal: 8, paddingVertical: 3 }}>
            <Ionicons name="time-outline" size={12} color={late ? '#fff' : colors.ink} />
            <T w="semibold" style={{ fontSize: 11.5, color: late ? '#fff' : colors.ink }}>
              {waited < 60 ? t('{n} min', { n: waited }) : t('{n} h', { n: Math.round(waited / 60) })}
            </T>
          </View>
        </View>
      </Pressable>

      {/* Items */}
      <View style={{ padding: 16, gap: 8 }}>
        {o.items.map((i, n) => (
          <View key={n} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
            <View style={{ minWidth: 30, height: 26, borderRadius: 8, backgroundColor: colors.bg, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 6 }}>
              <T w="bold" style={{ fontSize: 13 }}>
                {i.qty}×
              </T>
            </View>
            <T style={{ flex: 1 }}>
              {i.name} <T style={{ fontSize: 12, color: colors.muted }}>{i.unit}</T>
            </T>
          </View>
        ))}
        {o.note ? (
          <View style={{ flexDirection: 'row', gap: 6, backgroundColor: pastel.yellow.bg, borderRadius: 10, padding: 10 }}>
            <Ionicons name="chatbubble-ellipses-outline" size={15} color={colors.ink} />
            <T style={{ fontSize: 12.5, flex: 1 }}>{o.note}</T>
          </View>
        ) : null}
      </View>

      {/* Tear line */}
      <View style={{ marginHorizontal: 16, borderTopWidth: 1.5, borderStyle: 'dashed', borderColor: colors.line }} />

      {/* Foot */}
      <View style={{ padding: 16, gap: 12 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
          <T style={{ color: colors.inkSoft, fontSize: 13 }}>
            {t('{n} items · {total} of items', { n: qty, total: rs(o.subtotal) })}
          </T>
          {!stopped ? (
            <View style={{ flexDirection: 'row', gap: 4 }}>
              {[0, 1, 2, 3].map((i) => (
                <View key={i} style={{ width: 22, height: 6, borderRadius: 3, backgroundColor: i <= stage ? colors.ink : colors.line }} />
              ))}
            </View>
          ) : (
            <T w="semibold" style={{ fontSize: 12.5, color: colors.avoid }}>
              {o.status === 'rejected' ? 'Rejected' : 'Cancelled by customer'}
            </T>
          )}
        </View>

        {o.status === 'placed' ? (
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Pressable
              disabled={busy}
              onPress={() =>
                Alert.alert(t('Reject order #{id}?', { id: o.id }), 'The items go back into your stock.', [
                  { text: 'No', style: 'cancel' },
                  { text: 'Reject', style: 'destructive', onPress: () => onMove('rejected') },
                ])
              }
              style={{ width: 50, height: 50, borderRadius: 25, borderWidth: 1, borderColor: colors.border, alignItems: 'center', justifyContent: 'center' }}
            >
              <Ionicons name="close" size={22} color={colors.avoid} />
            </Pressable>
            <Button style={{ flex: 1, height: 50 }} label="Accept order" icon="checkmark" loading={busy} onPress={() => onMove('accepted')} />
          </View>
        ) : null}
        {o.status === 'accepted' ? <Button style={{ height: 50 }} label="Start packing" icon="cube-outline" loading={busy} onPress={() => onMove('preparing')} /> : null}
        {o.status === 'preparing' ? <Button style={{ height: 50 }} label="Packed · call a rider" icon="bicycle-outline" loading={busy} onPress={() => onMove('ready')} /> : null}
        {o.status === 'ready' || o.status === 'assigned' || o.status === 'picked_up' ? (
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: pastel.blue.bg, borderRadius: radius.pill, paddingHorizontal: 16, height: 46 }}>
            <Text style={{ fontSize: 18 }}>🛵</Text>
            <T w="medium" style={{ fontSize: 13.5, flex: 1 }}>
              {o.status === 'ready' ? t('Finding a rider…') : t(o.status === 'assigned' ? '{name} is coming to pick up' : '{name} is delivering', { name: o.rider ?? t('Rider') })}
            </T>
          </View>
        ) : null}
      </View>
    </View>
  );
}
