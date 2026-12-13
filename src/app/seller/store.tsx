import { Ionicons } from '@expo/vector-icons';
import { Image } from 'expo-image';
import { router } from 'expo-router';
import { Pressable, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { FoodHalo, GlitterCard } from '../../components/GlitterCard';
import { LanguagePicker } from '../../components/Language';
import { AppearancePicker, AppInfoGroup, DeleteAccountLink } from '../../components/Settings';
import { Reviews } from '../../components/Offers';
import { Button, ErrorBox, Loading, T } from '../../components/ui';
import { t } from '../../lib/i18n';
import { rs, shopApi } from '../../lib/shopApi';
import { supabase } from '../../lib/supabase';
import { colors, pastel, PastelName, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

/** Store owner: the store's details as customers see them, Edit, and Log out. */
export default function SellerStore() {
  const store = useData(() => shopApi.myStore());
  const s = store.data;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 140, gap: 16 }}>
        <T w="semibold" style={{ fontSize: 28, letterSpacing: -0.6 }}>
          My store
        </T>
        {store.error ? <ErrorBox message={store.error} onRetry={store.reload} /> : null}
        {!s && store.loading ? <Loading /> : null}
        {s ? (
          <>
            <GlitterCard style={{ padding: 16, paddingBottom: 22, alignItems: 'center', gap: 6 }}>
              <FoodHalo>
                <View style={{ width: 90, height: 90, borderRadius: 45, backgroundColor: colors.card, overflow: 'hidden', alignItems: 'center', justifyContent: 'center' }}>
                  {s.logo_url ? <Image source={{ uri: s.logo_url }} style={{ width: 90, height: 90 }} /> : <Text style={{ fontSize: 40 }}>🏪</Text>}
                </View>
              </FoodHalo>
              <T w="bold" style={{ fontSize: 22 }}>
                {s.name}
              </T>
              <T style={{ color: colors.inkSoft }}>
                {s.store_type} · {s.area}, {s.city}
              </T>
              {s.rating ? <T w="semibold">{t('★ {r} from customers', { r: Number(s.rating).toFixed(1) })}</T> : null}
            </GlitterCard>


            {/* Options */}
            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
              <Option emoji="📜" color="purple" title="Order history" onPress={() => router.push('/seller-history')} />
              <Option emoji="✏️" color="peach" title="Edit store details" onPress={() => router.push('/seller-register')} top />
            </View>

            <LanguagePicker />
            <AppearancePicker />

            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 12 }}>
              <Row icon="call-outline" text={s.phone} />
              <Row icon="location-outline" text={`${s.address}, ${s.area}, ${s.city}`} />
              <Row icon={s.lat != null ? 'navigate' : 'alert-circle-outline'} text={s.lat != null ? 'Location saved on the map' : 'No map location yet'} />
              <Row icon="time-outline" text={s.opens === s.closes ? t('Open 24 hours') : t('Open {opens} – {closes}, every day', { opens: s.opens, closes: s.closes })} />
              <Row icon="bicycle-outline" text={t('Delivery fee {fee} (riders can offer their own fare, the customer chooses)', { fee: rs(s.delivery_fee) })} />
              <Row icon="bag-outline" text={t('Minimum order {fee}', { fee: rs(s.min_order) })} />
              <Row icon="hourglass-outline" text={t('Packing time about {n} min', { n: s.prep_minutes })} />
            </View>

            <Reviews storeId={s.id} title="What customers say" />
          </>
        ) : null}
        <AppInfoGroup />
        <Button label="Switch to customer side" icon="swap-horizontal-outline" onPress={() => router.replace('/profile')} />
        <Button
          label="Log out"
          icon="log-out-outline"
          dark={false}
          onPress={async () => {
            await supabase.auth.signOut();
            router.replace('/welcome');
          }}
        />
        <DeleteAccountLink />
      </ScrollView>
    </SafeAreaView>
  );
}

function Row({ icon, text }: { icon: keyof typeof Ionicons.glyphMap; text: string }) {
  return (
    <View style={{ flexDirection: 'row', gap: 12, alignItems: 'center' }}>
      <Ionicons name={icon} size={19} color={colors.ink} />
      <T style={{ flex: 1 }}>{text}</T>
    </View>
  );
}

/** One tappable menu row: coloured emoji, title, arrow. */
function Option({ emoji, color, title, onPress, top }: { emoji: string; color: PastelName; title: string; onPress: () => void; top?: boolean }) {
  return (
    <Pressable onPress={onPress} style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 14, padding: 16, borderTopWidth: top ? 1 : 0, borderColor: colors.line, backgroundColor: pressed ? colors.bg : colors.card })}>
      <View style={{ width: 46, height: 46, borderRadius: 23, backgroundColor: pastel[color].bg, alignItems: 'center', justifyContent: 'center' }}>
        <Text style={{ fontSize: 20 }}>{emoji}</Text>
      </View>
      <View style={{ flex: 1 }}>
        <T w="semibold" style={{ fontSize: 15.5 }}>
          {title}
        </T>
      </View>
      <Ionicons name="chevron-forward" size={18} color={colors.muted} />
    </Pressable>
  );
}
