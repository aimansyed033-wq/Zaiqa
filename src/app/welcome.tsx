import { Image } from 'expo-image';
import { Redirect, router } from 'expo-router';
import { Pressable, Text, View, useWindowDimensions } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { T } from '../components/ui';
import { useAuth } from '../lib/auth';
import { useLang } from '../lib/i18n';
import { colors } from '../lib/theme';

// The painting sits on white paper, so this screen keeps its own paper colours in light and dark mode
const paper = '#FAF9F5';
const ink = '#121212';
const muted = '#7A7B80';
const serif = 'InstrumentSerif_400Regular';
const serifItalic = 'InstrumentSerif_400Regular_Italic';
const art = require('../../assets/welcome-spread.jpg');
const artRatio = 2592 / 1650; // height ÷ width of the painting

/**
 * First screen. Zaiqa is a cooking app first, so the big button is for cooks.
 * Every account is a customer; the same account can become a rider or open a store from Profile.
 * The painted spread of dishes is the background; the name and heading sit on the empty paper on the left.
 */
export default function Welcome() {
  const { session } = useAuth();
  const lang = useLang();
  const { width, height } = useWindowDimensions();
  const insets = useSafeAreaInsets();
  if (session) return <Redirect href="/" />;

  // the painting fills the screen down to the button (about 165 points are left for the button and link);
  // when it is wider than the screen its empty paper on the left simply runs off the edge
  const artH = height - insets.bottom - 165;
  const artW = artH / artRatio;
  const small = height < 720;
  const headSize = small ? 34 : 40;

  return (
    <View style={{ flex: 1, backgroundColor: paper }}>
      {/* The painting, right-aligned, its empty paper on the left */}
      <Image source={art} style={{ position: 'absolute', top: 0, right: 0, width: artW, height: artH }} contentFit="cover" />

      {/* Name */}
      <View style={{ position: 'absolute', top: insets.top + (small ? 4 : 16), left: 24 }}>
        <Text
          style={{
            fontFamily: 'NotoNastaliqUrdu_600SemiBold',
            fontSize: small ? 46 : 54,
            color: colors.fit,
            lineHeight: small ? 100 : 118,
            textAlign: 'left',
            writingDirection: 'ltr',
          }}
        >
          زائقہ
        </Text>
        <T w="bold" style={{ fontSize: 10, letterSpacing: 1.6, color: muted, marginTop: 2 }}>
          SNAP · COOK · ORDER
        </T>
      </View>

      {/* Heading on the paper, at the bottom-left of the painting */}
      <View style={{ position: 'absolute', left: 24, top: artH - headSize * 3.3 - 6, width: width * 0.42 }}>
        {lang === 'ur' ? (
          <T w="bold" style={{ fontSize: 26, lineHeight: 48, color: ink }}>
            Snap it. Know it. Cook it.
          </T>
        ) : (
          <Text style={{ fontFamily: serif, fontSize: headSize, lineHeight: headSize * 1.08, color: ink }}>
            Snap it.{'\n'}
            <Text style={{ fontFamily: serifItalic, color: colors.fit }}>Know</Text> it.{'\n'}Cook it.
          </Text>
        )}
      </View>

      {/* Get started + log in link */}
      <View style={{ position: 'absolute', left: 24, right: 24, bottom: insets.bottom + 8 }}>
        <Pressable
          onPress={() => router.push({ pathname: '/login', params: { mode: 'signup' } })}
          style={({ pressed }) => ({
            height: 60,
            borderRadius: 999,
            backgroundColor: ink,
            alignItems: 'center',
            justifyContent: 'center',
            opacity: pressed ? 0.85 : 1,
          })}
        >
          <T w="bold" style={{ color: '#fff', fontSize: 16 }}>
            Get started
          </T>
        </Pressable>

        <Pressable onPress={() => router.push('/login')} hitSlop={10} style={{ alignSelf: 'center', paddingVertical: 16 }}>
          <Text>
            <T style={{ color: muted, fontSize: 14.5 }}>Already have an account? </T>
            <T w="bold" style={{ fontSize: 14.5, color: ink }}>
              Log in
            </T>
          </Text>
        </Pressable>
      </View>
    </View>
  );
}
