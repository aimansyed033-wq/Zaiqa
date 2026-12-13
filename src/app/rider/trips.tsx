import { router } from 'expo-router';
import { Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Empty, Stat } from '../../components/kit';
import { ErrorBox, Loading, T } from '../../components/ui';
import { rs, shopApi, timeAgo } from '../../lib/shopApi';
import { colors, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

/** Rider: delivered trips and what they earned. */
export default function RiderTrips() {
  const me = useData(() => shopApi.myRider());
  const trips = useData(() => shopApi.trips());

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 140, gap: 16 }}>
        <T w="semibold" style={{ fontSize: 28, letterSpacing: -0.6 }}>
          Earnings
        </T>
        {me.data ? (
          <>
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <Stat label="Today" value={rs(me.data.today_earned)} color="green" />
              <Stat label="All time" value={rs(me.data.total_earned)} color="yellow" />
            </View>
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <Stat label="Trips" value={String(me.data.total_trips)} color="blue" />
              <Stat label="Rating" value={me.data.rating ? `★ ${Number(me.data.rating).toFixed(1)}` : '–'} color="purple" />
            </View>
          </>
        ) : null}

        <T w="semibold" style={{ fontSize: 20 }}>
          Delivered
        </T>
        {trips.error ? <ErrorBox message={trips.error} onRetry={trips.reload} /> : null}
        {!trips.data && trips.loading ? <Loading /> : null}
        {trips.data?.length === 0 ? <Empty icon="wallet-outline" title="No trips yet" line="Delivered orders and their fees show up here." /> : null}
        {trips.data?.length ? (
          <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
            {trips.data.map((t, i) => (
              <Pressable key={t.id} onPress={() => router.push(`/order/${t.id}`)} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14, borderTopWidth: i ? 1 : 0, borderColor: colors.line }}>
                <View style={{ flex: 1 }}>
                  <T w="semibold">
                    #{t.id} · {t.store_name}
                  </T>
                  <T style={{ fontSize: 12.5, color: colors.muted }} numberOfLines={1}>
                    {t.drop_address} · {timeAgo(t.delivered_at)}
                    {t.stars ? ` · ★ ${t.stars}` : ''}
                  </T>
                  {t.comment ? (
                    <T style={{ fontSize: 12.5, color: colors.inkSoft, fontStyle: 'italic' }} numberOfLines={2}>
                      “{t.comment}”
                    </T>
                  ) : null}
                </View>
                <T w="bold" style={{ color: colors.fit }}>
                  +{rs(t.pay)}
                </T>
              </Pressable>
            ))}
          </View>
        ) : null}
      </ScrollView>
    </SafeAreaView>
  );
}
