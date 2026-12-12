import { Ionicons } from '@expo/vector-icons';
import { t as tr } from '../../lib/i18n';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Pressable, RefreshControl, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { usePoll } from '../../components/kit';
import { OrderProgress } from '../../components/OrderProgress';
import { Header, T } from '../../components/ui';
import { api } from '../../lib/api';
import { isFinished, rs, shopApi } from '../../lib/shopApi';
import { colors, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

/**
 * Home: the order on its way (live progress), or a card that opens Shop.
 * Same layout as the second design (zip). Recipes are found through Snap and favourites.
 */
export default function Home() {
  const today = useData(() => api.today());
  const orders = useData(() => shopApi.myOrders());
  const active = (orders.data ?? []).filter((o) => !isFinished(o.status));

  // keep the order cards moving while something is on the way
  usePoll(() => active.length > 0 && orders.reload(), 15000);
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 30000);
    return () => clearInterval(id);
  }, []);

  const t = today.data;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView
        contentContainerStyle={{ padding: 20, paddingBottom: 130, gap: 22 }}
        showsVerticalScrollIndicator={false}
        refreshControl={
          <RefreshControl
            refreshing={false}
            onRefresh={() => {
              today.reload();
              orders.reload();
            }}
          />
        }
      >
        <Header name={t?.name ?? ''} />

        {/* Orders on the way */}
        <View style={{ gap: 12 }}>
          <T w="semibold" style={{ fontSize: 20 }}>
            {active.length > 1 ? tr('Your orders ({n})', { n: active.length }) : 'Your order'}
          </T>
          {active.map((o) => (
            <Pressable key={o.id} onPress={() => router.push(`/order/${o.id}`)} style={{ gap: 8 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingHorizontal: 4 }}>
                <T w="medium" style={{ fontSize: 14, flex: 1 }} numberOfLines={1}>
                  {o.store_name}
                </T>
                <T style={{ fontSize: 12.5, color: colors.muted }}>{tr('Order #{id} · {n} items', { id: o.id, n: o.items })}</T>
              </View>
              <OrderProgress status={o.status} expectedAt={o.expected_at} total={rs(o.total)} now={now} />
            </Pressable>
          ))}
          {orders.data && active.length === 0 ? (
            <Pressable
              onPress={() => router.navigate('/shop')}
              style={{ flexDirection: 'row', alignItems: 'center', gap: 14, backgroundColor: colors.card, borderRadius: radius.lg, padding: 18 }}
            >
              <View style={{ width: 52, height: 52, borderRadius: 26, backgroundColor: colors.yellow, alignItems: 'center', justifyContent: 'center' }}>
                <Text style={{ fontSize: 24 }}>🛵</Text>
              </View>
              <View style={{ flex: 1, gap: 2 }}>
                <T w="semibold">No order on the way</T>
                <T style={{ fontSize: 13, color: colors.muted }}>Order ingredients from a store near you.</T>
              </View>
              <Ionicons name="chevron-forward" size={18} color={colors.muted} />
            </Pressable>
          ) : null}
        </View>

      </ScrollView>
    </SafeAreaView>
  );
}
