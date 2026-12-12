import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { Image } from 'expo-image';
import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, Linking, Pressable, ScrollView, View } from 'react-native';
import { StatusPill, TopBar, usePoll } from '../../components/kit';
import { FareOffer, OffersList, RateCard } from '../../components/Offers';
import { OrderProgress } from '../../components/OrderProgress';
import { Button, ErrorBox, Loading, T } from '../../components/ui';
import { mapsLink } from '../../lib/location';
import { isFinished, rs, shopApi } from '../../lib/shopApi';
import { colors, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

/**
 * One order. The same screen is used by all three sides, with different buttons:
 * customer → track / cancel / rate, store → accept / pack / ready, rider → accept job / picked up / delivered.
 */
export default function OrderScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const order = useData(() => shopApi.order(Number(id)), [id]);
  const [busy, setBusy] = useState(false);
  const [now, setNow] = useState(() => Date.now());
  const [open, setOpen] = useState<boolean | null>(null);
  const [again, setAgain] = useState(false);
  usePoll(() => order.data && !isFinished(order.data.status) && order.reload(), 8000);
  useEffect(() => {
    const t = setInterval(() => setNow(Date.now()), 30000);
    return () => clearInterval(t);
  }, []);

  const o = order.data;
  const myOffer = useData(() => (o?.me === 'rider' && o.status === 'ready' ? shopApi.offers(o.id) : Promise.resolve([])), [o?.me, o?.status]);
  const back = o?.me === 'shop' ? '/seller' : o?.me === 'rider' ? '/rider' : '/orders';

  async function act(fn: () => Promise<unknown>, after?: () => void) {
    setBusy(true);
    try {
      await fn();
      await order.reload();
      after?.();
    } catch (e) {
      Alert.alert('Could not update', e instanceof Error ? e.message : String(e));
      order.reload();
    } finally {
      setBusy(false);
    }
  }

  if (!o) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.bg }}>
        <TopBar title={t('Order #{id}', { id })} fallback="/" />
        <View style={{ padding: 20 }}>{order.error ? <ErrorBox message={order.error} onRetry={order.reload} /> : order.loading ? <Loading /> : <T>Order not found, or another rider took it.</T>}</View>
      </View>
    );
  }

  const showDetails = open ?? o.me !== 'customer';

  // Same items, same store, straight into the cart
  async function orderAgain() {
    setAgain(true);
    try {
      const r = await shopApi.reorder(o!.id);
      const go = () => router.push('/cart');
      if (r.added === 0) Alert.alert('Nothing to add', 'This store does not have any of these items right now.');
      else if (r.skipped.length) Alert.alert('Some items are not available', t('Not added: {items}', { items: r.skipped.join(', ') }), [{ text: 'Open cart', onPress: go }]);
      else go();
    } catch (e) {
      Alert.alert('Could not add', e instanceof Error ? e.message : String(e));
    } finally {
      setAgain(false);
    }
  }

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title={t('Order #{id}', { id: o.id })} fallback={back} right={<View style={{ width: 46, alignItems: 'flex-end' }}><StatusPill status={o.status} /></View>} />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, gap: 16, paddingBottom: 60 }}>
        {/* Progress */}
        <OrderProgress status={o.status} expectedAt={o.expected_at} total={rs(o.total)} now={now} />

        {/* Customer picks one of the riders' fares */}
        {o.me === 'customer' && o.status === 'ready' ? <OffersList order={o} onChosen={order.reload} /> : null}

        {/* Everything else stays folded (open by default for the store and the rider, who need the addresses) */}
        <Pressable onPress={() => setOpen(!showDetails)} style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', backgroundColor: colors.card, borderRadius: radius.pill, paddingHorizontal: 20, height: 50 }}>
          <T w="semibold">Order details</T>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
            <T style={{ fontSize: 13, color: colors.muted }}>
              {t('{n} items', { n: o.items?.reduce((n, i) => n + i.qty, 0) ?? 0 }) + ' · ' + rs(o.total)}
            </T>
            <Ionicons name={showDetails ? 'chevron-up' : 'chevron-down'} size={18} color={colors.ink} />
          </View>
        </Pressable>

        {showDetails ? (
          <>
            {/* People */}
            <Person
              icon="storefront-outline"
              title={o.store.name}
              line={`${o.store.address}, ${o.store.area}`}
              phone={o.me !== 'shop' ? o.store.phone : null}
              map={o.me === 'rider' ? mapsLink(o.store.lat, o.store.lng, `${o.store.address} ${o.store.area}`) : null}
            />
            {o.me !== 'customer' ? (
              <Person
                icon="home-outline"
                title={t('Deliver to {name}', { name: o.customer.name })}
                line={o.customer.address + (o.note ? '\n' + t('Note: {note}', { note: o.note }) : '')}
                phone={o.customer.phone}
                map={o.me === 'rider' ? mapsLink(o.customer.lat, o.customer.lng, o.customer.address) : null}
              />
            ) : null}
            {o.rider && o.me !== 'rider' ? (
              <Person icon="bicycle-outline" photo={o.rider.photo_url} title={t('Rider: {name}', { name: o.rider.name })} line={[o.rider.vehicle, o.rider.vehicle_no].filter(Boolean).join(' · ')} phone={o.rider.phone} />
            ) : null}

            {/* Items and bill */}
            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 8 }}>
              {o.items?.map((i, n) => (
                <View key={n} style={{ flexDirection: 'row', justifyContent: 'space-between', gap: 10 }}>
                  <T style={{ flex: 1 }}>
                    {i.qty} × {i.name} <T style={{ color: colors.muted, fontSize: 12 }}>({i.unit})</T>
                  </T>
                  <T w="medium">{rs(i.line)}</T>
                </View>
              ))}
              <View style={{ height: 1, backgroundColor: colors.line, marginVertical: 4 }} />
              <Line label="Items" value={rs(o.subtotal)} />
              <Line label="Delivery" value={rs(o.delivery_fee)} />
              <Line label="Cash to collect" value={rs(o.total)} bold />
            </View>

          </>
        ) : null}

        {/* Buttons for each side */}
        {o.me === 'customer' && o.status === 'placed' ? (
          <Button label="Cancel order" dark={false} icon="close-circle-outline" loading={busy} onPress={() => Alert.alert('Cancel this order?', '', [{ text: 'No', style: 'cancel' }, { text: 'Cancel order', style: 'destructive', onPress: () => act(() => shopApi.cancelOrder(o.id)) }])} />
        ) : null}
        {o.me === 'customer' && o.status === 'delivered' ? <RateCard order={o} onDone={order.reload} /> : null}
        {o.me === 'customer' && isFinished(o.status) ? <Button label="Order again" icon="refresh" loading={again} onPress={orderAgain} /> : null}

        {o.me === 'shop' && o.status === 'placed' ? (
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Button style={{ flex: 1 }} dark={false} label="Reject" loading={busy} onPress={() => act(() => shopApi.shopSetStatus(o.id, 'rejected'))} />
            <Button style={{ flex: 2 }} label="Accept order" icon="checkmark" loading={busy} onPress={() => act(() => shopApi.shopSetStatus(o.id, 'accepted'))} />
          </View>
        ) : null}
        {o.me === 'shop' && o.status === 'accepted' ? <Button label="Start packing" icon="cube-outline" loading={busy} onPress={() => act(() => shopApi.shopSetStatus(o.id, 'preparing'))} /> : null}
        {o.me === 'shop' && o.status === 'preparing' ? <Button label="Packed · call a rider" icon="bicycle-outline" loading={busy} onPress={() => act(() => shopApi.shopSetStatus(o.id, 'ready'))} /> : null}

        {o.me === 'rider' && o.status === 'ready' ? (
          <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, gap: 10 }}>
            <T w="semibold" style={{ fontSize: 17 }}>
              Your fare for this delivery
            </T>
            <FareOffer orderId={o.id} storeFee={o.delivery_fee} myOffer={myOffer.data?.[0]?.fare ?? null} offers={myOffer.data?.length ?? 0} onChanged={myOffer.reload} />
          </View>
        ) : null}
        {o.me === 'rider' && o.status === 'assigned' ? <Button label="I picked up the order" icon="bag-check-outline" loading={busy} onPress={() => act(() => shopApi.riderSetStatus(o.id, 'picked_up'))} /> : null}
        {o.me === 'rider' && o.status === 'picked_up' ? (
          <Button
            label={t('Delivered · got {total} cash', { total: rs(o.total) })}
            icon="cash-outline"
            loading={busy}
            onPress={() =>
              Alert.alert('Delivered?', t('Did you hand over the order and collect {total}?', { total: rs(o.total) }), [
                { text: 'Not yet', style: 'cancel' },
                { text: 'Yes, delivered', onPress: () => act(() => shopApi.riderSetStatus(o.id, 'delivered'), () => router.replace('/rider')) },
              ])
            }
          />
        ) : null}
      </ScrollView>
    </View>
  );
}

function Person({ icon, photo, title, line, phone, map }: { icon: keyof typeof Ionicons.glyphMap; photo?: string | null; title: string; line?: string; phone?: string | null; map?: string | null }) {
  return (
    <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, flexDirection: 'row', alignItems: 'center', gap: 12 }}>
      <View style={{ width: photo ? 52 : 42, height: photo ? 52 : 42, borderRadius: 26, backgroundColor: colors.bg, alignItems: 'center', justifyContent: 'center', overflow: 'hidden' }}>
        {photo ? <Image source={{ uri: photo }} style={{ width: 52, height: 52 }} contentFit="cover" /> : <Ionicons name={icon} size={20} color={colors.ink} />}
      </View>
      <View style={{ flex: 1 }}>
        <T w="semibold">{title}</T>
        {line ? <T style={{ fontSize: 13, color: colors.inkSoft }}>{line}</T> : null}
      </View>
      {map ? (
        <Pressable onPress={() => Linking.openURL(map)} hitSlop={6} style={iconBtn}>
          <Ionicons name="navigate" size={18} color="#fff" />
        </Pressable>
      ) : null}
      {phone ? (
        <Pressable onPress={() => Linking.openURL(`tel:${phone}`)} hitSlop={6} style={iconBtn}>
          <Ionicons name="call" size={18} color="#fff" />
        </Pressable>
      ) : null}
    </View>
  );
}

const iconBtn = { width: 40, height: 40, borderRadius: 20, get backgroundColor() { return colors.solid; }, alignItems: 'center' as const, justifyContent: 'center' as const };

function Line({ label, value, bold }: { label: string; value: string; bold?: boolean }) {
  return (
    <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
      <T w={bold ? 'bold' : 'regular'} style={{ color: bold ? colors.ink : colors.inkSoft }}>
        {label}
      </T>
      <T w={bold ? 'bold' : 'semibold'}>{value}</T>
    </View>
  );
}

