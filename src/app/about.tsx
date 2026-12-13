import Constants from 'expo-constants';
import { ScrollView, Text, View } from 'react-native';
import { TopBar } from '../components/kit';
import { InfoCard } from '../components/Settings';
import { T } from '../components/ui';
import { t } from '../lib/i18n';
import { colors, pastel, radius } from '../lib/theme';

/** About Zaiqa: what it is, the version, and what it is built with. */
export default function About() {
  const version = Constants.expoConfig?.version ?? '1.0.0';
  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title="About Zaiqa" fallback="/profile" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, paddingBottom: 60, gap: 16 }}>
        <View style={{ backgroundColor: pastel.peach.bg, borderRadius: radius.lg, padding: 24, alignItems: 'center', gap: 6 }}>
          <Text style={{ fontSize: 48 }}>🍛</Text>
          <T w="bold" style={{ fontSize: 30, letterSpacing: -0.8 }}>
            Zaiqa
          </T>
          <T style={{ color: colors.inkSoft }}>Snap it. Know it. Cook it.</T>
          <T style={{ color: colors.muted, fontSize: 13 }}>{t('Version {v}', { v: version })}</T>
        </View>
        <InfoCard
          title={t('What Zaiqa does')}
          lines={[
            t('Snap your food to know what it is and how many calories it has.'),
            t('Find desi recipes from what you already have, with steps.'),
            t('Plan your diet and get warnings for your health conditions.'),
            t('Order missing ingredients from stores nearby; riders deliver them.'),
          ]}
        />
      </ScrollView>
    </View>
  );
}
