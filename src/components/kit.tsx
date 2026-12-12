// Small building blocks shared by the Shop, Orders and Rider screens (same look as the rest of Zaiqa).
import { Ionicons } from '@expo/vector-icons';
import { router, useFocusEffect } from 'expo-router';
import { useCallback, useEffect, useRef } from 'react';
import { Pressable, Text, TextInput, View, ViewStyle } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { t } from '../lib/i18n';
import { statusLabel, type OrderStatus } from '../lib/shopApi';
import { colors, font, pastel, PastelName, radius } from '../lib/theme';
import { CircleButton, T } from './ui';

export function Field(props: React.ComponentProps<typeof TextInput> & { label: string; hint?: string }) {
  const { label, hint, style, placeholder, ...rest } = props;
  return (
    <View style={{ gap: 6, flex: (style as ViewStyle | undefined)?.flex }}>
      <T w="medium" style={{ fontSize: 13, color: colors.inkSoft }}>
        {label}
      </T>
      <TextInput
        placeholderTextColor={colors.muted}
        placeholder={placeholder ? t(placeholder) : placeholder}
        {...rest}
        style={{
          minHeight: 52,
          borderRadius: rest.multiline ? radius.md : radius.pill,
          borderWidth: 1,
          borderColor: colors.border,
          backgroundColor: colors.card,
          paddingHorizontal: 20,
          paddingVertical: rest.multiline ? 14 : 0,
          fontFamily: font.regular,
          fontSize: 15,
          color: colors.ink,
          textAlignVertical: rest.multiline ? 'top' : 'center',
        }}
      />
      {hint ? <T style={{ fontSize: 12, color: colors.muted }}>{hint}</T> : null}
    </View>
  );
}

/** A row of pill choices; one can be picked. */
export function Choice<V extends string>({ options, value, onChange, color = 'peach' }: { options: readonly V[]; value: V; onChange: (v: V) => void; color?: PastelName }) {
  return (
    <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
      {options.map((o) => {
        const on = o === value;
        return (
          <Pressable
            key={o}
            onPress={() => onChange(o)}
            style={{ paddingHorizontal: 16, paddingVertical: 10, borderRadius: radius.pill, backgroundColor: on ? colors.solid : pastel[color].bg }}
          >
            <T w="medium" style={{ fontSize: 13, color: on ? '#fff' : colors.ink }}>
              {o}
            </T>
          </Pressable>
        );
      })}
    </View>
  );
}

/** Back button + title (+ an optional button on the right), for screens outside the tab bar. */
export function TopBar({ title, right, fallback = '/' }: { title: string; right?: React.ReactNode; fallback?: string }) {
  const insets = useSafeAreaInsets();
  return (
    <View style={{ paddingTop: insets.top + 10, paddingHorizontal: 20, paddingBottom: 10, flexDirection: 'row', alignItems: 'center', gap: 12 }}>
      <CircleButton icon="arrow-back" bg="transparent" onPress={() => (router.canGoBack() ? router.back() : router.replace(fallback as never))} />
      <T w="semibold" style={{ fontSize: 19, flex: 1 }} numberOfLines={1}>
        {title}
      </T>
      {right ?? <View style={{ width: 46 }} />}
    </View>
  );
}

const statusColor: Record<OrderStatus, PastelName> = {
  placed: 'yellow',
  accepted: 'blue',
  preparing: 'purple',
  ready: 'peach',
  assigned: 'peach',
  picked_up: 'blue',
  delivered: 'green',
  rejected: 'pink',
  cancelled: 'pink',
};

export function StatusPill({ status }: { status: OrderStatus }) {
  const p = pastel[statusColor[status]];
  return (
    <View style={{ alignSelf: 'flex-start', backgroundColor: p.bg, paddingHorizontal: 12, paddingVertical: 5, borderRadius: radius.pill }}>
      <T w="semibold" style={{ fontSize: 12, color: colors.ink }}>
        {statusLabel(status)}
      </T>
    </View>
  );
}

/** Coloured number tile (orders today, earnings…). */
export function Stat({ label, value, color }: { label: string; value: string; color: PastelName }) {
  return (
    <View style={{ flex: 1, backgroundColor: pastel[color].bg, borderRadius: radius.md, padding: 14, gap: 2 }}>
      <T w="bold" style={{ fontSize: 22, letterSpacing: -0.5 }} numberOfLines={1} adjustsFontSizeToFit>
        {value}
      </T>
      <T style={{ fontSize: 12, color: colors.inkSoft }}>{label}</T>
    </View>
  );
}

// A little picture for each empty screen: one big emoji and two small ones around it
const emptyArt: Partial<Record<keyof typeof Ionicons.glyphMap, [string, string, string, PastelName]>> = {
  'receipt-outline': ['🧾', '🛒', '🍅', 'yellow'],
  'bag-handle-outline': ['🛍️', '🧅', '🥚', 'peach'],
  'search-outline': ['🔍', '🍅', '🌶️', 'blue'],
  'storefront-outline': ['🏪', '🛵', '🥬', 'green'],
  'cube-outline': ['📦', '🍅', '🥔', 'purple'],
  'wallet-outline': ['👛', '🛵', '💸', 'green'],
  'hourglass-outline': ['⏳', '🛵', '📦', 'blue'],
  'time-outline': ['🗓️', '🧾', '✨', 'pink'],
  'notifications-outline': ['🔔', '🧾', '🛒', 'yellow'],
  'file-tray-outline': ['🗂️', '📦', '✨', 'blue'],
};

/**
 * Empty screen: a small emoji picture, a title, an optional line and an optional button
 * that takes you where you can fill it (for example "Go to Shop").
 */
export function Empty({
  icon,
  title,
  line,
  action,
}: {
  icon: keyof typeof Ionicons.glyphMap;
  title: string;
  line?: string;
  action?: { label: string; onPress: () => void };
}) {
  const art = emptyArt[icon];
  return (
    <View style={{ alignItems: 'center', paddingVertical: 30, gap: 8 }}>
      {art ? (
        <View style={{ width: 132, height: 112, alignItems: 'center', justifyContent: 'center', marginBottom: 4 }}>
          <View style={{ width: 96, height: 96, borderRadius: 48, backgroundColor: pastel[art[3]].bg, alignItems: 'center', justifyContent: 'center' }}>
            <Text style={{ fontSize: 44 }}>{art[0]}</Text>
          </View>
          <View style={[emptyBubble, { left: 0, top: 6 }]}>
            <Text style={{ fontSize: 20 }}>{art[1]}</Text>
          </View>
          <View style={[emptyBubble, { right: 0, bottom: 4 }]}>
            <Text style={{ fontSize: 20 }}>{art[2]}</Text>
          </View>
        </View>
      ) : (
        <View style={{ width: 64, height: 64, borderRadius: 32, backgroundColor: colors.card, alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name={icon} size={28} color={colors.muted} />
        </View>
      )}
      <T w="semibold" style={{ fontSize: 16 }}>
        {title}
      </T>
      {line ? <T style={{ color: colors.muted, fontSize: 13, textAlign: 'center', maxWidth: 280 }}>{line}</T> : null}
      {action ? (
        <Pressable onPress={action.onPress} style={({ pressed }) => ({ marginTop: 8, backgroundColor: colors.solid, borderRadius: radius.pill, paddingHorizontal: 22, paddingVertical: 12, opacity: pressed ? 0.8 : 1 })}>
          <T w="semibold" style={{ color: '#fff' }}>
            {action.label}
          </T>
        </Pressable>
      ) : null}
    </View>
  );
}

const emptyBubble = {
  position: 'absolute' as const,
  width: 40,
  height: 40,
  borderRadius: 20,
  get backgroundColor() {
    return colors.card;
  },
  alignItems: 'center' as const,
  justifyContent: 'center' as const,
};

/** − 2 + */
export function Stepper({ value, onChange, max = 50, busy }: { value: number; onChange: (v: number) => void; max?: number; busy?: boolean }) {
  const btn = { width: 34, height: 34, borderRadius: 17, alignItems: 'center' as const, justifyContent: 'center' as const };
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', backgroundColor: colors.solid, borderRadius: radius.pill, padding: 3, opacity: busy ? 0.6 : 1 }}>
      <Pressable disabled={busy} onPress={() => onChange(value - 1)} style={btn} hitSlop={4}>
        <Ionicons name={value <= 1 ? 'trash-outline' : 'remove'} size={17} color="#fff" />
      </Pressable>
      <T w="bold" style={{ color: '#fff', minWidth: 22, textAlign: 'center' }}>
        {value}
      </T>
      <Pressable disabled={busy || value >= max} onPress={() => onChange(value + 1)} style={[btn, { opacity: value >= max ? 0.4 : 1 }]} hitSlop={4}>
        <Ionicons name="add" size={17} color="#fff" />
      </Pressable>
    </View>
  );
}

/** Runs fn every `ms` while the screen is open (orders change on other phones). */
export function usePoll(fn: () => void, ms = 10000) {
  const ref = useRef(fn);
  useEffect(() => {
    ref.current = fn;
  });
  useFocusEffect(
    useCallback(() => {
      const t = setInterval(() => ref.current(), ms);
      return () => clearInterval(t);
    }, [ms]),
  );
}
