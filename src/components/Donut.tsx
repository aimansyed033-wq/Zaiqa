import { View } from 'react-native';
import Svg, { Circle } from 'react-native-svg';
import { T } from './ui';

export type Slice = { value: number; color: string };

/** Ring chart with rounded segment ends and a small gap between them, like the reference report screen. */
export function Donut({
  slices,
  size = 170,
  stroke = 26,
  center,
  sub,
}: {
  slices: Slice[];
  size?: number;
  stroke?: number;
  center: string;
  sub?: string;
}) {
  const r = (size - stroke) / 2;
  const c = 2 * Math.PI * r;
  const total = slices.reduce((a, s) => a + s.value, 0) || 1;
  const gap = stroke * 0.9; // visual gap between segments (in px along the ring)
  let offset = 0;

  return (
    <View style={{ width: size, height: size, alignItems: 'center', justifyContent: 'center' }}>
      <Svg width={size} height={size} style={{ position: 'absolute', transform: [{ rotate: '-90deg' }] }}>
        {slices.map((s, i) => {
          const len = Math.max((s.value / total) * c - gap, 1);
          const el = (
            <Circle
              key={i}
              cx={size / 2}
              cy={size / 2}
              r={r}
              stroke={s.color}
              strokeWidth={stroke}
              strokeLinecap="round"
              fill="none"
              strokeDasharray={`${len} ${c}`}
              strokeDashoffset={-offset}
            />
          );
          offset += (s.value / total) * c;
          return el;
        })}
      </Svg>
      <T w="semibold" style={{ fontSize: 22 }}>
        {center}
      </T>
      {sub ? <T style={{ fontSize: 11, color: '#8A8C93', marginTop: 2 }}>{sub}</T> : null}
    </View>
  );
}
