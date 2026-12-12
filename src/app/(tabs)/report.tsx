import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { router } from 'expo-router';
import { Pressable, ScrollView, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Donut } from '../../components/Donut';
import { ErrorBox, Header, Loading, T } from '../../components/ui';
import { api } from '../../lib/api';
import { colors, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

const dayName = (iso: string) => ['S', 'M', 'T', 'W', 'T', 'F', 'S'][new Date(iso + 'T12:00:00').getDay()];
const fmt = (iso: string) => new Date(iso + 'T12:00:00').toLocaleDateString('en-GB', { day: 'numeric', month: 'short' });

/** Report tab: this week's calories, carbs, protein and fats, and a bar per day. Favourite recipes are in Profile → Favourites. */
export default function Report() {
  const week = useData(() => api.week());
  const today = useData(() => api.today());

  const r = week.data;
  const target = r?.target ?? 2000;
  const max = Math.max(...(r?.days.map((d) => d.kcal) ?? [0]), target);
  // donut shows where the week's calories came from (protein/carbs = 4 kcal/g, fat = 9 kcal/g)
  const legend = r
    ? [
        { label: 'Calories', value: `${r.kcal.toLocaleString()} kcal`, color: colors.greenDeep, n: r.kcal * 0.25 },
        { label: 'Carbohydrates', value: `${r.carbs} g`, color: colors.blueDeep, n: r.carbs * 4 },
        { label: 'Protein', value: `${r.protein} g`, color: colors.peachDeep, n: r.protein * 4 },
        { label: 'Fats', value: `${r.fat} g`, color: colors.purpleDeep, n: r.fat * 9 },
      ]
    : [];
  const empty = r && r.meals === 0;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 130, gap: 22 }} showsVerticalScrollIndicator={false}>
        <Header name={today.data?.name ?? ''} />

        <View style={{ gap: 6 }}>
          <View style={{ flexDirection: 'row', alignItems: 'baseline', gap: 10 }}>
            <T w="semibold" style={{ fontSize: 30, letterSpacing: -0.8 }}>
              Report
            </T>
            <T style={{ color: colors.muted, fontSize: 13 }}>on this week</T>
          </View>
          {r ? (
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <T style={{ color: colors.inkSoft, fontSize: 13 }}>
                from {fmt(r.from)} – {fmt(r.to)}
              </T>
              <Ionicons name="chevron-down" size={14} color={colors.inkSoft} />
            </View>
          ) : null}
        </View>

        {week.error ? <ErrorBox message={week.error} onRetry={week.reload} /> : null}
        {!r && week.loading ? <Loading /> : null}

        {r ? (
          <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
            <View style={{ gap: 16 }}>
              {legend.map((l) => (
                <View key={l.label} style={{ flexDirection: 'row', gap: 8 }}>
                  <View style={{ width: 11, height: 11, borderRadius: 6, backgroundColor: l.color, marginTop: 3 }} />
                  <View>
                    <T w="medium" style={{ fontSize: 13 }}>
                      {l.label}
                    </T>
                    <T style={{ fontSize: 11, color: colors.muted }}>{l.value}</T>
                  </View>
                </View>
              ))}
            </View>
            <Donut
              slices={empty ? [{ value: 1, color: colors.soft }] : legend.map((l) => ({ value: l.n, color: l.color }))}
              center={t('7 days')}
              sub={t('{n} meals', { n: r.meals })}
              size={180}
            />
          </View>
        ) : null}

        {empty ? (
          <Pressable onPress={() => router.navigate('/')} style={{ backgroundColor: colors.yellow, borderRadius: radius.md, padding: 16, flexDirection: 'row', gap: 10 }}>
            <Ionicons name="bulb-outline" size={18} color={colors.ink} />
            <T style={{ flex: 1, fontSize: 13.5, lineHeight: 20 }}>
              No meals this week yet. Open any recipe and tap “I ate this” to fill your diary.
            </T>
          </Pressable>
        ) : null}

        {/* Daily bars vs target */}
        {r ? (
          <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 14 }}>
            <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' }}>
              <T w="semibold" style={{ fontSize: 15 }}>
                Daily calories
              </T>
              <T style={{ fontSize: 12, color: colors.muted }}>target {target}</T>
            </View>
            <View style={{ flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'space-between', height: 130 }}>
              {r.days.map((d, i) => {
                const over = d.kcal > target;
                const isToday = i === r.days.length - 1;
                return (
                  <View key={d.date} style={{ alignItems: 'center', gap: 6, flex: 1 }}>
                    <T style={{ fontSize: 9, color: colors.muted }}>{d.kcal ? d.kcal : ''}</T>
                    <View
                      style={{
                        width: 22,
                        height: Math.max((d.kcal / max) * 90, 6),
                        borderRadius: 11,
                        backgroundColor: isToday ? colors.solid : over ? colors.peachDeep : d.kcal ? colors.greenDeep : colors.soft,
                      }}
                    />
                    <T w={isToday ? 'semibold' : 'regular'} style={{ fontSize: 11, color: isToday ? colors.ink : colors.muted }}>
                      {dayName(d.date)}
                    </T>
                  </View>
                );
              })}
            </View>
            <View style={{ flexDirection: 'row', gap: 14 }}>
              <Legend color={colors.greenDeep} label="within target" />
              <Legend color={colors.peachDeep} label="over target" />
              <Legend color={colors.ink} label="today" />
            </View>
          </View>
        ) : null}

      </ScrollView>
    </SafeAreaView>
  );
}

function Legend({ color, label }: { color: string; label: string }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
      <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: color }} />
      <T style={{ fontSize: 11, color: colors.muted }}>{label}</T>
    </View>
  );
}
