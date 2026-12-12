import { Ionicons } from '@expo/vector-icons';
import { Image } from 'expo-image';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { ActivityIndicator, Animated, Platform, Pressable, StyleSheet, Text, TextProps, View, ViewStyle } from 'react-native';
import type { Health } from '../lib/api';
import { t, useLang } from '../lib/i18n';
import { colors, font, pastel, PastelName, radius, shadow } from '../lib/theme';

type Weight = keyof typeof font;

const urduFont: Record<Weight, string> = {
  regular: 'NotoNaskhArabic_400Regular',
  medium: 'NotoNaskhArabic_500Medium',
  semibold: 'NotoNaskhArabic_600SemiBold',
  bold: 'NotoNaskhArabic_700Bold',
  extrabold: 'NotoNaskhArabic_700Bold',
};
const hasUrdu = (s: string) => /[؀-ۿ]/.test(s);

/**
 * App text. Plain text inside it is translated (see lib/i18n.ts), and Urdu text gets the Urdu font.
 */
export function T({ w = 'regular', style, children, ...rest }: TextProps & { w?: Weight }) {
  useLang();
  let kids = children;
  if (typeof children === 'string') kids = t(children);
  else if (Array.isArray(children) && children.length && children.every((c) => typeof c === 'string' || typeof c === 'number')) kids = t(children.join(''));
  const urdu = typeof kids === 'string' && hasUrdu(kids);
  return (
    <Text {...rest} style={[{ fontFamily: font[w], color: colors.ink }, style, urdu ? { fontFamily: urduFont[w], letterSpacing: 0 } : null]}>
      {kids}
    </Text>
  );
}

export function Header({ name, subtitle = 'Welcome back' }: { name: string; subtitle?: string }) {
  return (
    <View style={s.header}>
      <View style={s.avatar}>
        <T w="bold" style={{ fontSize: 18, color: '#fff' }}>
          {name[0]}
        </T>
      </View>
      <View style={{ flex: 1 }}>
        <T w="semibold" style={{ fontSize: 15 }}>
          {t('Hi, {name}', { name })}
        </T>
        <T style={{ fontSize: 13, color: colors.inkSoft }}>{subtitle}</T>
      </View>
      {/* Settings: appearance, notifications, language, privacy, about */}
      <CircleButton icon="settings-outline" onPress={() => router.push('/settings')} />
    </View>
  );
}

export function CircleButton({
  icon,
  onPress,
  bg = colors.card,
  size = 46,
  outline = true,
}: {
  icon: keyof typeof Ionicons.glyphMap;
  onPress?: () => void;
  bg?: string;
  size?: number;
  outline?: boolean;
}) {
  return (
    <Pressable
      onPress={onPress}
      hitSlop={8}
      style={({ pressed }) => [
        {
          width: size,
          height: size,
          borderRadius: size / 2,
          backgroundColor: bg,
          alignItems: 'center',
          justifyContent: 'center',
          borderWidth: outline ? 1 : 0,
          borderColor: colors.border,
          opacity: pressed ? 0.7 : 1,
        },
      ]}
    >
      <Ionicons name={icon} size={size * 0.42} color={colors.ink} />
    </Pressable>
  );
}

/** A dish on a white plate: the real photo when there is one, otherwise the dish's emoji. */
export function Plate({ emoji, uri, size = 120, ring }: { emoji: string; uri?: string | null; size?: number; ring?: string }) {
  const [failed, setFailed] = useState(false);
  useEffect(() => setFailed(false), [uri]);
  return (
    <View
      style={{
        width: size,
        height: size,
        borderRadius: size / 2,
        backgroundColor: colors.card,
        alignItems: 'center',
        justifyContent: 'center',
        borderWidth: size * 0.05,
        borderColor: ring ?? colors.soft,
        ...shadow,
        shadowOpacity: 0.12,
      }}
    >
      {uri && !failed ? (
        <Image
          source={{ uri }}
          style={{ width: size * 0.86, height: size * 0.86, borderRadius: size }}
          contentFit="cover"
          transition={200}
          onError={() => setFailed(true)}
        />
      ) : (
        <Text style={{ fontSize: size * 0.48 }}>{emoji}</Text>
      )}
    </View>
  );
}

export function Pill({ label, color, active }: { label: string; color: PastelName; active?: boolean }) {
  const p = pastel[color];
  return (
    <View
      style={{
        paddingHorizontal: 18,
        paddingVertical: 10,
        borderRadius: radius.pill,
        backgroundColor: active ? colors.solid : p.bg,
      }}
    >
      <T w="medium" style={{ fontSize: 13, color: active ? '#fff' : p.deep }}>
        {label}
      </T>
    </View>
  );
}

const healthMeta: Record<Health, { label: string; color: string; bg: string; icon: keyof typeof Ionicons.glyphMap }> = {
  fit: { label: 'Fits you', get color() { return colors.fit; }, get bg() { return colors.fitBg; }, icon: 'checkmark-circle' },
  careful: { label: 'Careful', get color() { return colors.careful; }, get bg() { return colors.carefulBg; }, icon: 'alert-circle' },
  avoid: { label: 'Avoid', get color() { return colors.avoid; }, get bg() { return colors.avoidBg; }, icon: 'close-circle' },
};

export function HealthBadge({ health, small }: { health: Health; small?: boolean }) {
  const m = healthMeta[health];
  return (
    <View
      style={{
        flexDirection: 'row',
        alignItems: 'center',
        gap: 4,
        alignSelf: 'flex-start',
        backgroundColor: small ? colors.glass : m.bg,
        paddingHorizontal: small ? 8 : 12,
        paddingVertical: small ? 4 : 6,
        borderRadius: radius.pill,
      }}
    >
      <Ionicons name={m.icon} size={small ? 13 : 16} color={m.color} />
      <T w="semibold" style={{ fontSize: small ? 11 : 13, color: m.color }}>
        {m.label}
      </T>
    </View>
  );
}

export function SectionTitle({ children, right }: { children: string; right?: React.ReactNode }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'space-between' }}>
      <T w="semibold" style={{ fontSize: 26, letterSpacing: -0.5 }}>
        {children}
      </T>
      {right}
    </View>
  );
}

export function Card({ children, style }: { children: React.ReactNode; style?: ViewStyle }) {
  return <View style={[{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18 }, shadow, style]}>{children}</View>;
}

export function Button({
  label,
  icon,
  onPress,
  dark = true,
  loading,
  disabled,
  style,
}: {
  label: string;
  icon?: keyof typeof Ionicons.glyphMap;
  onPress?: () => void;
  dark?: boolean;
  loading?: boolean;
  disabled?: boolean;
  style?: ViewStyle;
}) {
  const fg = dark ? '#fff' : colors.ink;
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled || loading}
      style={({ pressed }) => [
        {
          height: 56,
          borderRadius: radius.pill,
          backgroundColor: dark ? colors.solid : colors.card,
          borderWidth: dark ? 0 : 1,
          borderColor: colors.border,
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 8,
          paddingHorizontal: 20,
          opacity: disabled ? 0.45 : pressed ? 0.8 : 1,
        },
        style,
      ]}
    >
      {loading ? <ActivityIndicator color={fg} /> : icon ? <Ionicons name={icon} size={20} color={fg} /> : null}
      <T w="semibold" style={{ color: fg, fontSize: 15 }}>
        {label}
      </T>
    </Pressable>
  );
}

/**
 * Loading: grey "skeleton" cards that gently pulse in the shape of the coming content.
 * With a label (like the photo scan), a spinner and the text instead.
 */
export function Loading({ label, rows = 3 }: { label?: string; rows?: number }) {
  if (label) {
    return (
      <View style={{ paddingVertical: 40, alignItems: 'center', gap: 10 }}>
        <ActivityIndicator color={colors.ink} />
        <T style={{ color: colors.muted, fontSize: 13 }}>{label}</T>
      </View>
    );
  }
  return (
    <View style={{ gap: 12 }}>
      {Array.from({ length: rows }, (_, i) => (
        <SkeletonCard key={i} delay={i * 120} />
      ))}
    </View>
  );
}

function SkeletonCard({ delay }: { delay: number }) {
  const [pulse] = useState(() => new Animated.Value(0.45));
  useEffect(() => {
    const native = Platform.OS !== 'web';
    const loop = Animated.loop(
      Animated.sequence([
        Animated.delay(delay),
        Animated.timing(pulse, { toValue: 1, duration: 650, useNativeDriver: native }),
        Animated.timing(pulse, { toValue: 0.45, duration: 650, useNativeDriver: native }),
      ]),
    );
    loop.start();
    return () => loop.stop();
  }, [pulse, delay]);
  const bar = (w: `${number}%`, h: number) => <View style={{ width: w, height: h, borderRadius: h / 2, backgroundColor: colors.soft }} />;
  return (
    <Animated.View style={{ opacity: pulse, backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, flexDirection: 'row', gap: 14, alignItems: 'center' }}>
      <View style={{ width: 52, height: 52, borderRadius: 26, backgroundColor: colors.soft }} />
      <View style={{ flex: 1, gap: 9 }}>
        {bar('70%', 13)}
        {bar('45%', 10)}
      </View>
    </Animated.View>
  );
}

export function ErrorBox({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <View style={{ backgroundColor: colors.avoidBg, borderRadius: radius.md, padding: 16, gap: 10 }}>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        <Ionicons name="warning" size={18} color={colors.avoid} />
        <T style={{ flex: 1, fontSize: 13.5, lineHeight: 20, color: colors.ink }}>{message}</T>
      </View>
      {onRetry ? (
        <Pressable onPress={onRetry}>
          <T w="semibold" style={{ color: colors.avoid }}>
            Try again
          </T>
        </Pressable>
      ) : null}
    </View>
  );
}

const s = StyleSheet.create({
  header: { flexDirection: 'row', alignItems: 'center', gap: 12 },
  avatar: {
    width: 46,
    height: 46,
    borderRadius: 23,
    backgroundColor: colors.purpleDeep,
    alignItems: 'center',
    justifyContent: 'center',
  },
});
