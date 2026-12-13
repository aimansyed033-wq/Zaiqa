import { ScrollView, View } from 'react-native';
import { TopBar } from '../components/kit';
import { InfoCard } from '../components/Settings';
import { t } from '../lib/i18n';
import { colors } from '../lib/theme';

/** A short, plain privacy policy. */
export default function Privacy() {
  const parts: [string, string][] = [
    ['Your data', 'Only you see your profile, meals and food photos.'],
    ['Orders', 'The store sees your order. The rider sees your address and phone after you choose them.'],
    ['Delete', 'Delete account removes everything.'],
  ];
  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title="Privacy policy" fallback="/profile" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, paddingBottom: 60, gap: 16 }}>
        {parts.map(([title, line]) => (
          <InfoCard key={title} title={t(title)} lines={[t(line)]} />
        ))}
      </ScrollView>
    </View>
  );
}
