import { Redirect } from 'expo-router';
import { Tabs } from 'expo-router/js-tabs';
import { ActivityIndicator, View } from 'react-native';
import { TabBar, type TabMeta } from '../../components/TabBar';
import { Button, ErrorBox } from '../../components/ui';
import { useAuth } from '../../lib/auth';
import { shopApi } from '../../lib/shopApi';
import { router } from 'expo-router';
import { colors } from '../../lib/theme';
import { useData } from '../../lib/useData';

const meta: TabMeta = {
  index: { label: 'Rides', icon: 'bicycle-outline' },
  trips: { label: 'Earnings', icon: 'wallet-outline' },
  me: { label: 'Profile', icon: 'person-outline' },
};

/** The rider's own app: Rides · Earnings · Profile. */
export default function RiderLayout() {
  const { session, loading } = useAuth();
  const rider = useData(() => shopApi.myRider());

  if (loading) return <Spinner />;
  if (!session) return <Redirect href="/welcome" />;
  if (rider.error) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.bg, padding: 24, justifyContent: 'center', gap: 12 }}>
        <ErrorBox message={rider.error} onRetry={rider.reload} />
        <Button label="Back to Zaiqa" dark={false} icon="arrow-back" onPress={() => router.replace('/profile')} />
      </View>
    );
  }
  if (!rider.data && rider.loading) return <Spinner />;
  // First time: the rider adds phone and vehicle
  if (!rider.data) return <Redirect href="/rider-register" />;

  return (
    <Tabs tabBar={(props) => <TabBar {...props} meta={meta} />} screenOptions={{ headerShown: false, sceneStyle: { backgroundColor: colors.bg } }}>
      <Tabs.Screen name="index" />
      <Tabs.Screen name="trips" />
      <Tabs.Screen name="me" />
    </Tabs>
  );
}

function Spinner() {
  return (
    <View style={{ flex: 1, backgroundColor: colors.bg, alignItems: 'center', justifyContent: 'center' }}>
      <ActivityIndicator color={colors.ink} />
    </View>
  );
}
