import { Alert, ScrollView, Switch, View } from 'react-native';
import { TopBar } from '../components/kit';
import { InfoCard } from '../components/Settings';
import { T } from '../components/ui';
import { notifySupported, setNotify, useNotify, type NotifyPrefs } from '../lib/notify';
import { colors, radius } from '../lib/theme';

/** Customer: which notifications Zaiqa may show on the phone. */
export default function NotificationsScreen() {
  const prefs = useNotify();

  async function flip(key: keyof NotifyPrefs, on: boolean) {
    const ok = await setNotify(key, on);
    if (!ok) Alert.alert('Notifications are off', 'Allow notifications for Zaiqa (or Expo Go) in your phone settings, then try again.');
  }

  const row = (key: keyof NotifyPrefs, title: string, line: string, top?: boolean) => (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 16, borderTopWidth: top ? 1 : 0, borderColor: colors.line }}>
      <View style={{ flex: 1, gap: 2 }}>
        <T w="semibold" style={{ fontSize: 15 }}>
          {title}
        </T>
        <T style={{ fontSize: 12.5, color: colors.muted }}>{line}</T>
      </View>
      <Switch
        value={prefs[key]}
        disabled={!notifySupported}
        onValueChange={(v) => flip(key, v)}
        trackColor={{ true: colors.greenDeep, false: colors.line }}
        thumbColor="#fff"
      />
    </View>
  );

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title="Notifications" fallback="/profile" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, paddingBottom: 60, gap: 16 }}>
        <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
          {row('orders', 'Order updates', 'When the store packs your order, a rider picks it up, and it is delivered')}
          {row('meals', 'Meal reminders', 'A reminder at 1:30 pm and 8:30 pm to log what you ate', true)}
        </View>
        {!notifySupported ? <InfoCard color="yellow" lines={['Notifications work in the phone app, not in the web preview.']} /> : null}
      </ScrollView>
    </View>
  );
}
