import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { router } from 'expo-router';
import { useState } from 'react';
import { Alert, Pressable, ScrollView, Switch, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Empty, Stat, usePoll } from '../../components/kit';
import { FareOffer } from '../../components/Offers';
import { ErrorBox, Loading, T } from '../../components/ui';
import { myLocation, type Spot } from '../../lib/location';
import { km, rs, shopApi, type Job } from '../../lib/shopApi';
import { colors, pastel, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

/** Rider: go online, see packed orders nearby, send a fare (the customer chooses one rider). */
export default function RiderJobs() {
  const [spot, setSpot] = useState<Spot | null>(null);
  const me = useData(() => shopApi.myRider());
  const jobs = useData(() => (me.data?.is_online ? shopApi.openJobs(spot) : Promise.resolve([] as Job[])), [me.data?.is_online, spot?.lat]);
  const [busy, setBusy] = useState<number | 'online' | null>(null);
  usePoll(() => {
    me.reload();
    if (me.data?.is_online) jobs.reload();
  }, 10000);

  async function setOnline(on: boolean) {
    setBusy('online');
    try {
      const s = on ? await myLocation(true) : spot;
      if (s) setSpot(s);
      await shopApi.setOnline(on, s);
      await me.reload();
    } catch (e) {
      Alert.alert('Could not change', e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(null);
    }
  }

  const r = me.data;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 140, gap: 16 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
          <View style={{ flex: 1 }}>
            <T style={{ color: colors.inkSoft, fontSize: 13 }}>{t('Hi, {name}', { name: r?.name ?? '' })}</T>
            <T w="semibold" style={{ fontSize: 26, letterSpacing: -0.5 }}>
              {r?.is_online ? 'You are online' : 'You are offline'}
            </T>
          </View>
          <Switch value={!!r?.is_online} disabled={busy === 'online'} onValueChange={setOnline} trackColor={{ true: colors.greenDeep, false: colors.line }} thumbColor="#fff" />
        </View>

        {me.error ? <ErrorBox message={me.error} onRetry={me.reload} /> : null}
        {r ? (
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Stat label="Trips today" value={String(r.today_trips)} color="blue" />
            <Stat label="Earned today" value={rs(r.today_earned)} color="green" />
          </View>
        ) : null}

        {/* Current delivery */}
        {r?.active_order ? (
          <Pressable onPress={() => router.push(`/order/${r.active_order}`)} style={{ backgroundColor: colors.solid, borderRadius: radius.lg, padding: 18, flexDirection: 'row', alignItems: 'center', gap: 14 }}>
            <Ionicons name="bicycle" size={28} color="#fff" />
            <View style={{ flex: 1 }}>
              <T w="semibold" style={{ color: '#fff', fontSize: 16 }}>
                {t('Current delivery · #{id}', { id: r.active_order })}
              </T>
              <T style={{ color: colors.onSolidSoft, fontSize: 13 }}>Tap to see the store, the address and the next step</T>
            </View>
            <Ionicons name="chevron-forward" size={20} color="#fff" />
          </Pressable>
        ) : null}

        {!r?.is_online ? (
          <View style={{ backgroundColor: pastel.yellow.bg, borderRadius: radius.lg, padding: 18 }}>
            <T w="semibold">Go online to see orders</T>
          </View>
        ) : (
          <>
            <T w="semibold" style={{ fontSize: 20 }}>
              Ready for pickup
            </T>
            {jobs.error ? <ErrorBox message={jobs.error} onRetry={jobs.reload} /> : null}
            {!jobs.data && jobs.loading ? <Loading /> : null}
            {jobs.data?.length === 0 ? <Empty icon="hourglass-outline" title="No orders waiting" /> : null}
            {jobs.data?.map((j) => (
              <View key={j.order_id} style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, gap: 10 }}>
                <View style={{ flexDirection: 'row', alignItems: 'center' }}>
                  <T w="semibold" style={{ fontSize: 15, flex: 1 }}>
                    {t("Store's fee {fee}", { fee: rs(j.pay) })}
                  </T>
                  <T style={{ fontSize: 12.5, color: colors.muted }}>{t('#{id} · waiting {n} min', { id: j.order_id, n: j.waiting_min })}</T>
                </View>
                <Leg icon="storefront-outline" title={`${j.store_name} · ${j.store_area}`} line={j.store_address + (j.to_store_km != null ? ' · ' + t('{km} from you', { km: km(j.to_store_km) }) : '')} />
                <Leg icon="home-outline" title={t('Drop')} line={j.drop_address + (j.trip_km != null ? ' · ' + t('{km} trip', { km: km(j.trip_km) }) : '')} />
                <T style={{ fontSize: 12.5, color: colors.inkSoft }}>
                  {t('{n} items · collect {total} cash', { n: j.items, total: rs(j.cash_to_collect) })}
                </T>
                {r?.active_order ? null : <FareOffer orderId={j.order_id} storeFee={j.pay} myOffer={j.my_offer} offers={j.offers} onChanged={jobs.reload} />}
              </View>
            ))}
            {r?.active_order && jobs.data?.length ? <T style={{ fontSize: 12, color: colors.muted, textAlign: 'center' }}>Finish your current delivery to send offers on other jobs.</T> : null}
          </>
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

function Leg({ icon, title, line }: { icon: keyof typeof Ionicons.glyphMap; title: string; line: string }) {
  return (
    <View style={{ flexDirection: 'row', gap: 10 }}>
      <Ionicons name={icon} size={18} color={colors.ink} style={{ marginTop: 2 }} />
      <View style={{ flex: 1 }}>
        <T w="semibold" style={{ fontSize: 14 }}>
          {title}
        </T>
        <T style={{ fontSize: 13, color: colors.inkSoft }}>{line}</T>
      </View>
    </View>
  );
}
