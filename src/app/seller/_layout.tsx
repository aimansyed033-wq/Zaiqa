import { Redirect } from 'expo-router';
import { Tabs } from 'expo-router/js-tabs';
import { ActivityIndicator, View } from 'react-native';
import { TabBar, type TabMeta } from '../../components/TabBar';
import { Button, ErrorBox } from '../../components/ui';
import { useAuth } from '../../lib/auth';
import { useStoreOrderAlerts } from '../../lib/notify';
import { shopApi } from '../../lib/shopApi';
import { router } from 'expo-router';
import { colors } from '../../lib/theme';
import { useData } from '../../lib/useData';

const meta: TabMeta = {
  index: { label: 'Orders', icon: 'receipt-outline' },
  products: { label: 'Products', icon: 'cube-outline' },
  store: { label: 'My store', icon: 'storefront-outline' },
};

/** The store owner's own app: Orders · Products · My store. */
export default function SellerLayout() {
  const { session, loading } = useAuth();
  const store = useData(() => shopApi.myStore());
  // A notification for every new order while the store app is open
  useStoreOrderAlerts(!!store.data);

  if (loading) return <Spinner />;
  if (!session) return <Redirect href="/welcome" />;
  if (store.error) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.bg, padding: 24, justifyContent: 'center' }}>
        <ErrorBox message={store.error} onRetry={store.reload} />
        <View style={{ height: 12 }} />
        <Button label="Back to Zaiqa" dark={false} icon="arrow-back" onPress={() => router.replace('/profile')} />
      </View>
    );
  }
  if (!store.data && store.loading) return <Spinner />;
  // First time: the owner adds the store's details
  if (!store.data) return <Redirect href="/seller-register" />;

  return (
    <Tabs tabBar={(props) => <TabBar {...props} meta={meta} />} screenOptions={{ headerShown: false, sceneStyle: { backgroundColor: colors.bg } }}>
      <Tabs.Screen name="index" />
      <Tabs.Screen name="products" />
      <Tabs.Screen name="store" />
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
