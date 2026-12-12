import { Ionicons } from '@expo/vector-icons';
import { t } from '../lib/i18n';
import { useEffect, useState } from 'react';
import { Animated, Easing, Text, View } from 'react-native';
import type { OrderStatus } from '../lib/shopApi';
import { colors, pastel, PastelName, radius } from '../lib/theme';
import { T } from './ui';

// Four simple stages instead of a long list of steps
const STAGES: { label: string; emoji: string; color: PastelName }[] = [
  { label: 'Confirmed', emoji: '🧾', color: 'yellow' },
  { label: 'Packing', emoji: '🛍️', color: 'purple' },
  { label: 'On the way', emoji: '🛵', color: 'blue' },
  { label: 'Delivered', emoji: '🏠', color: 'green' },
];

const stageOf: Record<OrderStatus, number> = {
  placed: 0,
  accepted: 0,
  preparing: 1,
  ready: 1,
  assigned: 2,
  picked_up: 2,
  delivered: 3,
  rejected: 0,
  cancelled: 0,
};

const headline: Record<OrderStatus, [string, string]> = {
  placed: ['Order sent', 'Waiting for the store to accept it'],
  accepted: ['Order confirmed', 'The store will start packing soon'],
  preparing: ['Packing your items', 'The store is getting everything ready'],
  ready: ['Packed and ready', 'Riders are sending their fares'],
  assigned: ['Rider is on the way to the store', 'Your order will be picked up soon'],
  picked_up: ['On the way to you', 'Keep the cash ready'],
  delivered: ['Delivered', 'Enjoy your cooking!'],
  rejected: ['Store could not take it', 'Nothing was charged. Try another store.'],
  cancelled: ['Order cancelled', 'Nothing was charged.'],
};

/** One card: big ETA, the current stage, and a 4-part progress bar (the current part keeps filling). */
export function OrderProgress({ status, expectedAt, total, now }: { status: OrderStatus; expectedAt: string; total: string; now: number }) {
  const stopped = status === 'rejected' || status === 'cancelled';
  const done = status === 'delivered';
  const stage = stageOf[status];
  const s = STAGES[stage];
  const bg = stopped ? colors.avoidBg : pastel[s.color].bg;
  const mins = Math.round((new Date(expectedAt).getTime() - now) / 60000);

  // The current part of the bar fills again and again while we wait
  const [fill] = useState(() => new Animated.Value(0));
  useEffect(() => {
    if (stopped || done) return;
    const loop = Animated.loop(
      Animated.sequence([
        Animated.timing(fill, { toValue: 1, duration: 1600, easing: Easing.inOut(Easing.quad), useNativeDriver: false }),
        Animated.timing(fill, { toValue: 0, duration: 0, useNativeDriver: false }),
      ]),
    );
    loop.start();
    return () => loop.stop();
  }, [fill, stopped, done, status]);

  return (
    <View style={{ backgroundColor: bg, borderRadius: radius.lg, padding: 20, gap: 18 }}>
      {/* Time */}
      {!stopped && !done ? (
        <View style={{ flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'space-between' }}>
          <View>
            <T style={{ fontSize: 13, color: colors.inkSoft }}>Arriving in</T>
            <T w="bold" style={{ fontSize: 42, letterSpacing: -1.2, lineHeight: 48 }}>
              {mins > 0 ? t('{n} min', { n: mins }) : t('Any minute')}
            </T>
          </View>
          <View style={{ backgroundColor: colors.glass, borderRadius: radius.pill, paddingHorizontal: 12, paddingVertical: 6, flexDirection: 'row', alignItems: 'center', gap: 5 }}>
            <Ionicons name="cash-outline" size={14} color={colors.ink} />
            <T w="semibold" style={{ fontSize: 12.5 }}>
              {t('{total} cash', { total })}
            </T>
          </View>
        </View>
      ) : null}

      {/* Stage */}
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}>
        <View style={{ width: 64, height: 64, borderRadius: 32, backgroundColor: colors.card, alignItems: 'center', justifyContent: 'center' }}>
          <Text style={{ fontSize: 30 }}>{stopped ? '✖️' : s.emoji}</Text>
        </View>
        <View style={{ flex: 1, gap: 2 }}>
          <T w="bold" style={{ fontSize: 19, letterSpacing: -0.3 }}>
            {headline[status][0]}
          </T>
          <T style={{ fontSize: 13.5, color: colors.inkSoft }}>{headline[status][1]}</T>
        </View>
      </View>

      {/* Bar */}
      {!stopped ? (
        <View style={{ gap: 8 }}>
          <View style={{ flexDirection: 'row', gap: 6 }}>
            {STAGES.map((_, i) => (
              <View key={i} style={{ flex: 1, height: 8, borderRadius: 4, backgroundColor: colors.glass, overflow: 'hidden' }}>
                {i < stage || (i === stage && done) ? (
                  <View style={{ flex: 1, backgroundColor: colors.ink }} />
                ) : i === stage ? (
                  <Animated.View style={{ height: 8, backgroundColor: colors.ink, width: fill.interpolate({ inputRange: [0, 1], outputRange: ['0%', '100%'] }) }} />
                ) : null}
              </View>
            ))}
          </View>
          <View style={{ flexDirection: 'row', gap: 6 }}>
            {STAGES.map((st, i) => (
              <T key={st.label} w={i === stage ? 'semibold' : 'regular'} style={{ flex: 1, fontSize: 11.5, color: i <= stage ? colors.ink : colors.muted }}>
                {st.label}
              </T>
            ))}
          </View>
        </View>
      ) : null}
    </View>
  );
}
