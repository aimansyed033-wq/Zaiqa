import {
  PlusJakartaSans_400Regular,
  PlusJakartaSans_500Medium,
  PlusJakartaSans_600SemiBold,
  PlusJakartaSans_700Bold,
  PlusJakartaSans_800ExtraBold,
  useFonts,
} from '@expo-google-fonts/plus-jakarta-sans';
import {
  NotoNaskhArabic_400Regular,
  NotoNaskhArabic_500Medium,
  NotoNaskhArabic_600SemiBold,
  NotoNaskhArabic_700Bold,
} from '@expo-google-fonts/noto-naskh-arabic';
import { InstrumentSerif_400Regular, InstrumentSerif_400Regular_Italic } from '@expo-google-fonts/instrument-serif';
import { NotoNastaliqUrdu_600SemiBold } from '@expo-google-fonts/noto-nastaliq-urdu';
import { Stack } from 'expo-router';
import { useEffect, useState } from 'react';
import { StatusBar } from 'expo-status-bar';
import { ActivityIndicator, ScrollView, View } from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { T } from '../components/ui';
import { AuthProvider } from '../lib/auth';
import { loadLook, useDark } from '../lib/appearance';
import { loadLang, useLang } from '../lib/i18n';
import { loadNotify } from '../lib/notify';
import { isConfigured } from '../lib/supabase';
import { colors, radius } from '../lib/theme';

function SetupNeeded() {
  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }}>
      <ScrollView contentContainerStyle={{ padding: 24, gap: 16 }}>
        <T w="bold" style={{ fontSize: 30 }}>
          Zaiqa
        </T>
        <View style={{ backgroundColor: colors.yellow, borderRadius: radius.md, padding: 18, gap: 8 }}>
          <T w="semibold">Supabase is not connected yet</T>
          <T style={{ lineHeight: 21 }}>
            Put your Supabase Project URL and anon key in the .env file (EXPO_PUBLIC_SUPABASE_URL and
            EXPO_PUBLIC_SUPABASE_ANON_KEY), then publish the app again.
          </T>
        </View>
      </ScrollView>
    </SafeAreaView>
  );
}

export default function RootLayout() {
  const [loaded] = useFonts({
    PlusJakartaSans_400Regular,
    PlusJakartaSans_500Medium,
    PlusJakartaSans_600SemiBold,
    PlusJakartaSans_700Bold,
    PlusJakartaSans_800ExtraBold,
    NotoNaskhArabic_400Regular,
    NotoNaskhArabic_500Medium,
    NotoNaskhArabic_600SemiBold,
    NotoNaskhArabic_700Bold,
    InstrumentSerif_400Regular,
    InstrumentSerif_400Regular_Italic,
    NotoNastaliqUrdu_600SemiBold,
  });
  // The saved language and look are read once before the first screen
  const [langReady, setLangReady] = useState(false);
  useEffect(() => {
    Promise.all([loadLang(), loadLook(), loadNotify()]).finally(() => setLangReady(true));
  }, []);
  const lang = useLang();
  const dark = useDark();

  if (!loaded || !langReady) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.bg, alignItems: 'center', justifyContent: 'center' }}>
        <ActivityIndicator color={colors.ink} />
      </View>
    );
  }

  return (
    <SafeAreaProvider>
      <StatusBar style={dark ? 'light' : 'dark'} />
      {!isConfigured ? (
        <SetupNeeded />
      ) : (
        <AuthProvider>
          {/* key: changing the language or light/dark redraws every screen */}
          <Stack key={`${lang}-${dark ? 'dark' : 'light'}`} screenOptions={{ headerShown: false, contentStyle: { backgroundColor: colors.bg } }}>
            <Stack.Screen name="(tabs)" />
            <Stack.Screen name="login" />
            <Stack.Screen name="recipe/[id]" options={{ animation: 'slide_from_bottom' }} />
          </Stack>
        </AuthProvider>
      )}
    </SafeAreaProvider>
  );
}
