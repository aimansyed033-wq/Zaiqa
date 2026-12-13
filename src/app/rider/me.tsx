import { Ionicons } from '@expo/vector-icons';
import { router } from 'expo-router';
import { Image } from 'expo-image';
import { Pressable, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { LanguagePicker } from '../../components/Language';
import { AppearancePicker, AppInfoGroup, DeleteAccountLink } from '../../components/Settings';
import { Button, ErrorBox, Loading, T } from '../../components/ui';
import { shopApi } from '../../lib/shopApi';
import { supabase } from '../../lib/supabase';
import { colors, pastel, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

const vehicleEmoji: Record<string, string> = { Bike: '🛵', Cycle: '🚲', Rickshaw: '🛺', Car: '🚗' };

/** Rider: my details, Edit, Log out. */
export default function RiderMe() {
  const me = useData(() => shopApi.myRider());
  const r = me.data;
  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 140, gap: 16 }}>
        <T w="semibold" style={{ fontSize: 28, letterSpacing: -0.6 }}>
          Profile
        </T>
        {me.error ? <ErrorBox message={me.error} onRetry={me.reload} /> : null}
        {!r && me.loading ? <Loading /> : null}
        {r ? (
          <>
            <View style={{ backgroundColor: pastel.blue.bg, borderRadius: radius.lg, padding: 20, alignItems: 'center', gap: 6 }}>
              <View style={{ width: 104, height: 104, borderRadius: 52, backgroundColor: colors.card, overflow: 'hidden', alignItems: 'center', justifyContent: 'center', borderWidth: 3, borderColor: colors.card }}>
                {r.photo_url ? <Image source={{ uri: r.photo_url }} style={{ width: 104, height: 104 }} contentFit="cover" /> : <Text style={{ fontSize: 48 }}>{vehicleEmoji[r.vehicle] ?? '🛵'}</Text>}
              </View>
              {!r.photo_url ? (
                <Pressable onPress={() => router.push('/rider-register')}>
                  <T w="semibold" style={{ fontSize: 13, color: colors.avoid }}>
                    Add your photo →
                  </T>
                </Pressable>
              ) : null}
              <T w="bold" style={{ fontSize: 22 }}>
                {r.name}
              </T>
              <T style={{ color: colors.inkSoft }}>
                {r.vehicle}
                {r.vehicle_no ? ` · ${r.vehicle_no}` : ''} · {r.city}
              </T>
            </View>
            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 12 }}>
              <View style={{ flexDirection: 'row', gap: 12, alignItems: 'center' }}>
                <Ionicons name="call-outline" size={19} color={colors.ink} />
                <T>{r.phone}</T>
              </View>
              <View style={{ flexDirection: 'row', gap: 12, alignItems: 'center' }}>
                <Ionicons name="cash-outline" size={19} color={colors.ink} />
                <T style={{ flex: 1 }}>You keep the delivery fee. The rest of the cash goes to the store.</T>
              </View>
            </View>
            <Button label="Edit my details" icon="create-outline" onPress={() => router.push('/rider-register')} />
          </>
        ) : null}
        <LanguagePicker />
        <AppearancePicker />
        <AppInfoGroup />

        <Button label="Switch to customer side" icon="swap-horizontal-outline" onPress={() => router.replace('/profile')} />
        <Button
          label="Log out"
          icon="log-out-outline"
          dark={false}
          onPress={async () => {
            if (r?.is_online) await shopApi.setOnline(false, null).catch(() => null);
            await supabase.auth.signOut();
            router.replace('/welcome');
          }}
        />
        <DeleteAccountLink before={() => shopApi.setOnline(false, null)} />
      </ScrollView>
    </SafeAreaView>
  );
}
