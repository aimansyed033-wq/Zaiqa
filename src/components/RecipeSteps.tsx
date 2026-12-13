import { Ionicons } from '@expo/vector-icons';
import * as Speech from 'expo-speech';
import { useEffect, useRef, useState } from 'react';
import { Pressable, View } from 'react-native';
import { t } from '../lib/i18n';
import { colors, radius } from '../lib/theme';
import { T } from './ui';

/**
 * Cooking steps that the phone can read out loud, so you can cook without touching the screen.
 * "Read aloud" reads every step one after another; tap a step to hear just that one.
 * The step being read is highlighted.
 */
export function RecipeSteps({ steps, color }: { steps: string[]; color: string }) {
  const [current, setCurrent] = useState<number | null>(null);
  const [playing, setPlaying] = useState(false);
  const run = useRef(0); // changes on every new start, so old "done" callbacks are ignored

  useEffect(() => () => void Speech.stop(), []);

  function say(i: number, keepGoing: boolean) {
    const id = ++run.current;
    Speech.stop();
    setCurrent(i);
    setPlaying(true);
    Speech.speak(`${t('Step {n}', { n: i + 1 })}. ${steps[i]}`, {
      language: 'en-IN',
      rate: 0.92,
      onDone: () => {
        if (id !== run.current) return;
        if (keepGoing && i + 1 < steps.length) say(i + 1, true);
        else stop();
      },
      onError: () => {
        if (id === run.current) stop();
      },
    });
  }

  function stop() {
    run.current++;
    Speech.stop();
    setPlaying(false);
    setCurrent(null);
  }

  if (steps.length === 0) return null;

  return (
    <View style={{ gap: 12 }}>
      {/* Player */}
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: colors.card, borderRadius: radius.pill, padding: 6 }}>
        <Pressable
          onPress={() => (playing ? stop() : say(current ?? 0, true))}
          style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: 8, backgroundColor: colors.solid, borderRadius: radius.pill, paddingHorizontal: 18, height: 44, opacity: pressed ? 0.8 : 1 })}
        >
          <Ionicons name={playing ? 'stop' : 'volume-high'} size={18} color="#fff" />
          <T w="semibold" style={{ color: '#fff' }}>
            {playing ? 'Stop' : 'Read aloud'}
          </T>
        </Pressable>
        <T style={{ flex: 1, fontSize: 12.5, color: colors.muted }} numberOfLines={1}>
          {current !== null ? t('Step {n} of {total}', { n: current + 1, total: steps.length }) : t('Cook hands-free')}
        </T>
        {playing ? (
          <>
            <Pressable hitSlop={8} disabled={!current} onPress={() => current && say(current - 1, true)} style={{ padding: 8, opacity: current ? 1 : 0.3 }}>
              <Ionicons name="play-skip-back" size={18} color={colors.ink} />
            </Pressable>
            <Pressable
              hitSlop={8}
              disabled={current === null || current + 1 >= steps.length}
              onPress={() => current !== null && say(current + 1, true)}
              style={{ padding: 8, marginRight: 4, opacity: current !== null && current + 1 < steps.length ? 1 : 0.3 }}
            >
              <Ionicons name="play-skip-forward" size={18} color={colors.ink} />
            </Pressable>
          </>
        ) : null}
      </View>

      {steps.map((st, i) => {
        const on = current === i;
        return (
          <Pressable
            key={i}
            onPress={() => say(i, false)}
            style={{ flexDirection: 'row', gap: 14, padding: on ? 12 : 0, margin: on ? -12 : 0, borderRadius: radius.md, backgroundColor: on ? color : 'transparent' }}
          >
            <View style={{ width: 30, height: 30, borderRadius: 15, backgroundColor: on ? colors.solid : color, alignItems: 'center', justifyContent: 'center' }}>
              {on ? (
                <Ionicons name="volume-high" size={14} color="#fff" />
              ) : (
                <T w="semibold" style={{ fontSize: 13 }}>
                  {i + 1}
                </T>
              )}
            </View>
            <T w={on ? 'medium' : 'regular'} style={{ flex: 1, fontSize: 14, lineHeight: 21, color: on ? colors.ink : colors.inkSoft, paddingTop: 4 }}>
              {st}
            </T>
          </Pressable>
        );
      })}
    </View>
  );
}
