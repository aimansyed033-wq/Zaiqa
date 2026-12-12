import { router } from 'expo-router';
import { Pressable, ScrollView, View } from 'react-native';
import { Empty, StatusPill, TopBar, usePoll } from '../components/kit';
import { ErrorBox, Loading, T } from '../components/ui';
import { isFinished, rs, shopApi, timeAgo } from '../lib/shopApi';
import { colors, radius } from '../lib/theme';
import { useData } from '../lib/useData';

/** Customer: all my orders, newest first. */
export default function Orders() {
  const orders = useData(() => shopApi.myOrders());
  usePoll(() => orders.data?.some((o) => !isFinished(o.status)) && orders.reload(), 15000);

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title="My orders" fallback="/shop" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, gap: 12, paddingBottom: 60 }}>
        {orders.error ? <ErrorBox message={orders.error} onRetry={orders.reload} /> : null}
        {!orders.data && orders.loading ? <Loading /> : null}
        {orders.data?.length === 0 ? <Empty icon="receipt-outline" title="No orders yet" line="Order ingredients from a store in the Shop tab." action={{ label: 'Go to Shop', onPress: () => router.replace('/shop') }} /> : null}
        {orders.data?.map((o) => (
          <Pressable key={o.id} onPress={() => router.push(`/order/${o.id}`)} style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, gap: 8 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
              <T w="semibold" style={{ fontSize: 16, flex: 1 }} numberOfLines={1}>
                {o.store_name}
              </T>
              <StatusPill status={o.status} />
            </View>
            <T style={{ fontSize: 13, color: colors.inkSoft }}>
              Order #{o.id} · {o.items} items · {rs(o.total)} · {timeAgo(o.created_at)}
            </T>
          </Pressable>
        ))}
      </ScrollView>
    </View>
  );
}
