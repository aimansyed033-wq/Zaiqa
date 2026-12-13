import { LinearGradient } from 'expo-linear-gradient';
import { useEffect, useState } from 'react';
import { Animated, Easing, LayoutChangeEvent, Platform, Text, View, ViewStyle } from 'react-native';
import { pastel, radius } from '../lib/theme';

/*
 * A card with a glittering border (the same idea as CanvasSnap's login box).
 * The rising food around the store photo is <FoodHalo> below.
 *  1. a bright streak (red → orange → yellow → pink → white) runs round the border,
 *  2. small 4-point stars twinkle on the edge,
 * How the streak works: the card sits 3 px inside a frame. Behind the card a big
 * square with a coloured stripe keeps turning; only the 3 px edge of it shows.
 */

const BORDER = 3.5;

// Where the stars twinkle (on the border, % of the frame) and their colour
const SPARKS: { x: number; y: number; c: string; size: number }[] = [
  { x: 12, y: 0, c: '#FFD23F', size: 20 },
  { x: 46, y: 0, c: '#FF4FA3', size: 16 },
  { x: 80, y: 0, c: '#FF7A00', size: 19 },
  { x: 100, y: 22, c: '#FFD23F', size: 17 },
  { x: 100, y: 64, c: '#FF2D55', size: 20 },
  { x: 70, y: 100, c: '#FF4FA3', size: 18 },
  { x: 32, y: 100, c: '#FFD23F', size: 20 },
  { x: 0, y: 78, c: '#FF7A00', size: 17 },
  { x: 0, y: 30, c: '#FF4FA3', size: 19 },
];

function useLoop(ms: number, delay = 0) {
  const [v] = useState(() => new Animated.Value(0));
  useEffect(() => {
    const loop = Animated.loop(Animated.timing(v, { toValue: 1, duration: ms, easing: Easing.linear, useNativeDriver: Platform.OS !== 'web' }));
    const id = setTimeout(() => loop.start(), delay);
    return () => {
      clearTimeout(id);
      loop.stop();
    };
  }, [v, ms, delay]);
  return v;
}

export function GlitterCard({ children, style }: { children: React.ReactNode; style?: ViewStyle }) {
  const [size, setSize] = useState({ w: 0, h: 0 });
  const spin = useLoop(4000);
  const side = Math.ceil(Math.hypot(size.w, size.h)) + 20;

  return (
    <View onLayout={(e: LayoutChangeEvent) => setSize({ w: e.nativeEvent.layout.width, h: e.nativeEvent.layout.height })} style={{ borderRadius: radius.lg + BORDER }}>
      {/* Frame: the turning streak shows only in this 3 px edge */}
      <View style={{ borderRadius: radius.lg + BORDER, padding: BORDER, overflow: 'hidden', backgroundColor: '#FBE3D6' }}>
        {size.w > 0 ? (
          <Animated.View
            pointerEvents="none"
            style={{
              position: 'absolute',
              width: side,
              height: side,
              left: (size.w - side) / 2,
              top: (size.h - side) / 2,
              transform: [{ rotate: spin.interpolate({ inputRange: [0, 1], outputRange: ['0deg', '360deg'] }) }],
            }}
          >
            <LinearGradient
              colors={['rgba(255,45,85,0)', '#FF2D55', '#FF7A00', '#FFD23F', '#FF4FA3', '#FFFFFF']}
              locations={[0, 0.35, 0.55, 0.75, 0.9, 1]}
              start={{ x: 0.2, y: 0 }}
              end={{ x: 0.8, y: 1 }}
              style={{ position: 'absolute', left: side / 2, top: 0, width: side / 2, height: side / 2 }}
            />
          </Animated.View>
        ) : null}

        {/* The card itself */}
        <View style={[{ backgroundColor: pastel.peach.bg, borderRadius: radius.lg, overflow: 'hidden' }, style]}>
          {children}
        </View>
      </View>

      {/* Stars on the edge */}
      <View pointerEvents="none" style={{ position: 'absolute', left: 0, right: 0, top: 0, bottom: 0 }}>
        {SPARKS.map((s, i) => (
          <Spark key={i} {...s} i={i} />
        ))}
      </View>
    </View>
  );
}

/** One 4-point star that flashes on and off. */
function Spark({ x, y, c, size, i }: { x: number; y: number; c: string; size: number; i: number }) {
  const t = useLoop(2000, i * 230);
  const opacity = t.interpolate({ inputRange: [0, 0.15, 0.3, 0.42, 1], outputRange: [0, 1, 1, 0, 0] });
  const scale = t.interpolate({ inputRange: [0, 0.15, 0.3, 0.42, 1], outputRange: [0.2, 1, 0.8, 0.2, 0.2] });
  const rotate = t.interpolate({ inputRange: [0, 0.42, 1], outputRange: ['0deg', '90deg', '90deg'] });
  return (
    <Animated.View style={{ position: 'absolute', left: `${x}%`, top: `${y}%`, width: size, height: size, marginLeft: -size / 2, marginTop: -size / 2, opacity, transform: [{ scale }, { rotate }] }}>
      <Text style={{ fontSize: size, lineHeight: size, color: c, textAlign: 'center', textShadowColor: c, textShadowRadius: 6 }}>✦</Text>
    </Animated.View>
  );
}

/* ------------------------------------------------------------------ */
/* Desi food rising around the store photo                             */
/* ------------------------------------------------------------------ */

// Only desi food (her pick)
const DESI = ['🍛', '🥘', '🍢', '🥟', '🍲', '🍚', '🍗', '🧆', '🍵', '🍮'];
const HALO_W = 240;
const HALO_H = 140;
const SLOTS = 6;

/**
 * Puts the store photo in the middle; desi food bubbles rise from below it to above it,
 * on its left and right, and fade away. Every time one finishes, a new random dish
 * starts at a new random spot.
 */
export function FoodHalo({ children }: { children: React.ReactNode }) {
  return (
    <View style={{ width: HALO_W, height: HALO_H, alignItems: 'center', justifyContent: 'center' }}>
      {Array.from({ length: SLOTS }, (_, i) => (
        <Rise key={i} slot={i} />
      ))}
      {children}
    </View>
  );
}

const pick = <T,>(a: T[]) => a[Math.floor(Math.random() * a.length)];
function randomRun(slot: number, delay: number) {
  // even slots on the left of the photo, odd ones on the right
  const left = slot % 2 === 0;
  const x = left ? 6 + Math.random() * 52 : HALO_W - 34 - Math.random() * 52;
  return { e: pick(DESI), x, size: 18 + Math.round(Math.random() * 8), ms: 2600 + Math.round(Math.random() * 1600), sway: (Math.random() - 0.5) * 24, delay };
}

function Rise({ slot }: { slot: number }) {
  const [v] = useState(() => new Animated.Value(0));
  const [run, setRun] = useState(() => randomRun(slot, slot * 650)); // first round: one after another

  useEffect(() => {
    let alive = true;
    v.setValue(0);
    const timer = setTimeout(() => {
      Animated.timing(v, { toValue: 1, duration: run.ms, easing: Easing.out(Easing.quad), useNativeDriver: Platform.OS !== 'web' }).start(({ finished }) => {
        // shuffle: a new dish at a new spot and speed
        if (alive && finished) setRun(randomRun(slot, Math.round(Math.random() * 500)));
      });
    }, run.delay);
    return () => {
      alive = false;
      clearTimeout(timer);
      v.stopAnimation();
    };
  }, [run, slot, v]);

  const translateY = v.interpolate({ inputRange: [0, 1], outputRange: [HALO_H - 10, -run.size] });
  const translateX = v.interpolate({ inputRange: [0, 0.5, 1], outputRange: [0, run.sway, run.sway / 3] });
  const opacity = v.interpolate({ inputRange: [0, 0.15, 0.7, 1], outputRange: [0, 1, 1, 0] });
  const scale = v.interpolate({ inputRange: [0, 0.2, 1], outputRange: [0.5, 1, 0.8] });
  return (
    <Animated.View pointerEvents="none" style={{ position: 'absolute', left: run.x, top: 0, opacity, transform: [{ translateY }, { translateX }, { scale }] }}>
      <Text style={{ fontSize: run.size }}>{run.e}</Text>
    </Animated.View>
  );
}
