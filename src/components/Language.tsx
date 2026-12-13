import { Ionicons } from '@expo/vector-icons';
import { router, usePathname } from 'expo-router';
import { Pressable, View } from 'react-native';
import { LANGS, setLang, useLang } from '../lib/i18n';
import { colors, radius } from '../lib/theme';
import { T } from './ui';

/** "Language: English | اردو" — used on the customer, store and rider profile screens. */
export function LanguagePicker() {
  const lang = useLang();
  const path = usePathname();

  async function pick(l: (typeof LANGS)[number]['key']) {
    if (l === lang) return;
    await setLang(l);
    // Every screen is redrawn in the new language; come back to this one
    setTimeout(() => router.replace(path as never), 0);
  }

  return (
    <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, gap: 12 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
        <Ionicons name="language-outline" size={20} color={colors.ink} />
        <T w="semibold" style={{ flex: 1 }}>
          App language
        </T>
      </View>
      <View style={{ flexDirection: 'row', backgroundColor: colors.bg, borderRadius: radius.pill, padding: 4 }}>
        {LANGS.map((l) => {
          const on = l.key === lang;
          return (
            <Pressable
              key={l.key}
              onPress={() => pick(l.key)}
              style={{ flex: 1, height: 42, borderRadius: radius.pill, backgroundColor: on ? colors.solid : 'transparent', alignItems: 'center', justifyContent: 'center' }}
            >
              <T w="semibold" style={{ color: on ? '#fff' : colors.ink, fontSize: 15 }}>
                {l.native}
              </T>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}
