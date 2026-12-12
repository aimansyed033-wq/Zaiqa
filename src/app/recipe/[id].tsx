import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { router, useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { Alert, Linking, ScrollView, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { RecipeSteps } from '../../components/RecipeSteps';
import { Button, CircleButton, ErrorBox, HealthBadge, Loading, Pill, Plate, T } from '../../components/ui';
import { api } from '../../lib/api';
import { colors, pastel, PastelName, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

export default function Recipe() {
  const params = useLocalSearchParams<{ id: string; have?: string }>();
  const id = Number(params.id);
  const have = params.have ? params.have.split(',').map(Number).filter(Boolean) : null;
  const insets = useSafeAreaInsets();
  const [servings, setServings] = useState(1);
  const [logging, setLogging] = useState(false);

  const dish = useData(() => api.getDish(id, have), [id, params.have]);
  const today = useData(() => api.today());

  const back = () => (router.canGoBack() ? router.back() : router.replace('/'));

  if (!dish.data) {
    return (
      <View style={{ flex: 1, backgroundColor: colors.bg, paddingTop: insets.top + 10, paddingHorizontal: 20, gap: 20 }}>
        <CircleButton icon="arrow-back" bg="transparent" onPress={back} />
        {dish.error ? <ErrorBox message={dish.error} onRetry={dish.reload} /> : dish.loading ? <Loading /> : <T>Recipe not found</T>}
      </View>
    );
  }

  const d = dish.data;
  const p = pastel[d.color] ?? pastel.peach;
  const missing = d.ingredients.filter((i) => i.have === false);
  const toBuy = (missing.length ? missing : d.ingredients.filter((i) => !i.is_staple && !i.is_optional)).map((i) => i.name);
  const swaps = d.ingredients.filter((i) => i.substitutes.length && (have ? i.have === false : true));
  const left = today.data ? today.data.left - Math.round(d.kcal * servings) : null;

  const tags: { label: string; color: PastelName }[] = [
    { label: d.meal_type, color: 'green' },
    ...(d.category ? [{ label: d.category, color: 'pink' as PastelName }] : []),
    d.protein >= 25 ? { label: 'High protein', color: 'blue' } : d.kcal < 350 ? { label: 'Light', color: 'blue' } : { label: 'Filling', color: 'yellow' },
  ];

  async function toggleFav() {
    try {
      const fav = await api.toggleFavorite(d.id);
      dish.setData({ ...d, is_favorite: fav });
    } catch (e) {
      Alert.alert('Could not save', e instanceof Error ? e.message : String(e));
    }
  }

  async function ate() {
    setLogging(true);
    try {
      await api.logMeal(d.id, servings);
      await today.reload();
      Alert.alert('Added to your diary', t('{n} kcal added for today.', { n: Math.round(d.kcal * servings) }));
    } catch (e) {
      Alert.alert('Could not save', e instanceof Error ? e.message : String(e));
    } finally {
      setLogging(false);
    }
  }

  return (
    <View style={{ flex: 1, backgroundColor: p.bg }}>
      <ScrollView showsVerticalScrollIndicator={false} contentContainerStyle={{ paddingBottom: 40 }}>
        {/* Hero */}
        <View style={{ paddingTop: insets.top + 10, paddingHorizontal: 20, height: insets.top + 330 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
            <CircleButton icon="arrow-back" bg="transparent" onPress={back} />
            <T w="medium" style={{ fontSize: 17 }}>
              Recipe
            </T>
            <CircleButton icon={d.is_favorite ? 'heart' : 'heart-outline'} bg="transparent" onPress={toggleFav} />
          </View>
          <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
            <View style={{ position: 'absolute', width: 300, height: 300, borderRadius: 150, borderWidth: 1, borderColor: 'rgba(255,255,255,0.55)' }} />
            <View style={{ position: 'absolute', width: 250, height: 250, borderRadius: 125, borderWidth: 1, borderColor: 'rgba(255,255,255,0.7)' }} />
            <Plate emoji={d.emoji} uri={d.image_url} size={200} />
          </View>
        </View>

        {/* Sheet */}
        <View
          style={{
            backgroundColor: colors.card,
            borderTopLeftRadius: radius.xl,
            borderTopRightRadius: radius.xl,
            marginTop: -10,
            padding: 22,
            gap: 18,
            minHeight: 600,
          }}
        >
          <View style={{ gap: 6 }}>
            <T w="semibold" style={{ fontSize: 28, letterSpacing: -0.6 }}>
              {d.name}
            </T>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
              {d.urdu_name ? <T style={{ color: colors.muted, fontSize: 15 }}>{d.urdu_name}</T> : null}
              {d.source === 'ai' ? (
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4, backgroundColor: colors.purple, borderRadius: radius.pill, paddingHorizontal: 10, paddingVertical: 4 }}>
                  <Ionicons name="sparkles" size={12} color={colors.ink} />
                  <T w="medium" style={{ fontSize: 11 }}>
                    Added by AI scan
                  </T>
                </View>
              ) : null}
            </View>
          </View>

          {/* Stats row */}
          <View style={{ flexDirection: 'row', backgroundColor: colors.soft, borderRadius: radius.md, paddingVertical: 16 }}>
            {[
              [d.kcal, 'Kcal'],
              [d.grams, 'grams'],
              [d.minutes, 'min'],
              [d.serves, 'serve'],
            ].map(([v, l], i) => (
              <View key={String(l)} style={{ flex: 1, alignItems: 'center', gap: 4, borderLeftWidth: i ? 1 : 0, borderColor: colors.line }}>
                <T w="semibold" style={{ fontSize: 15 }}>
                  {v}
                </T>
                <T style={{ fontSize: 12, color: colors.muted }}>{l}</T>
              </View>
            ))}
          </View>

          <View style={{ flexDirection: 'row', gap: 10, flexWrap: 'wrap' }}>
            {tags.map((t) => (
              <Pill key={t.label} label={t.label} color={t.color} />
            ))}
          </View>

          {/* Diet check */}
          <View style={{ backgroundColor: colors.soft, borderRadius: radius.md, padding: 16, gap: 10 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
              <T w="semibold" style={{ fontSize: 15 }}>
                Your diet check
              </T>
              <HealthBadge health={d.health} />
            </View>
            {d.warnings.length ? (
              d.warnings.map((w) => (
                <View key={w} style={{ flexDirection: 'row', gap: 8 }}>
                  <Ionicons name="alert-circle-outline" size={16} color={d.health === 'avoid' ? colors.avoid : colors.careful} style={{ marginTop: 2 }} />
                  <T style={{ flex: 1, fontSize: 13.5, lineHeight: 20, color: colors.inkSoft }}>{w}</T>
                </View>
              ))
            ) : (
              <T style={{ fontSize: 13.5, lineHeight: 20, color: colors.inkSoft }}>Nothing in this dish clashes with your health profile.</T>
            )}
            <T style={{ fontSize: 12.5, color: colors.muted }}>
              Calorie range: {Math.round(d.kcal * 0.85)}–{Math.round(d.kcal * 1.15)} kcal per serving · P {d.protein}g · C {d.carbs}g · F {d.fat}g
            </T>
          </View>

          {/* I ate this */}
          <View style={{ backgroundColor: colors.green, borderRadius: radius.md, padding: 16, gap: 12 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
              <T w="semibold">Servings</T>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
                <CircleButton icon="remove" size={36} onPress={() => setServings((s) => Math.max(0.5, s - 0.5))} />
                <T w="bold" style={{ fontSize: 18, minWidth: 34, textAlign: 'center' }}>
                  {servings}
                </T>
                <CircleButton icon="add" size={36} onPress={() => setServings((s) => Math.min(10, s + 0.5))} />
              </View>
            </View>
            {left !== null ? (
              <T style={{ fontSize: 13, color: left < 0 ? colors.avoid : colors.inkSoft }}>
                {left < 0 ? t("This puts you {n} kcal over today's target.", { n: -left }) : t('After eating this you still have {n} kcal left today.', { n: left })}
              </T>
            ) : null}
            <Button label={t('I ate this · {n} kcal', { n: Math.round(d.kcal * servings) })} icon="restaurant" onPress={ate} loading={logging} />
          </View>

          {/* Cost */}
          <View style={{ flexDirection: 'row', gap: 12 }}>
            <View style={{ flex: 1, backgroundColor: colors.blue, borderRadius: radius.md, padding: 14, gap: 2 }}>
              <T style={{ fontSize: 12, color: colors.inkSoft }}>Cook at home</T>
              <T w="bold" style={{ fontSize: 20 }}>
                {`Rs ${d.cost_home.toLocaleString()}`}
              </T>
            </View>
            <View style={{ flex: 1, backgroundColor: colors.peach, borderRadius: radius.md, padding: 14, gap: 2 }}>
              <T style={{ fontSize: 12, color: colors.inkSoft }}>Buy outside</T>
              <T w="bold" style={{ fontSize: 20 }}>
                {d.cost_outside ? `Rs ${d.cost_outside.toLocaleString()}` : '—'}
              </T>
            </View>
          </View>
          {d.cost_outside && d.cost_outside > d.cost_home ? (
            <T style={{ fontSize: 12.5, color: colors.fit, marginTop: -8 }}>
              {t('You save Rs {n} by cooking at home ({s} servings).', { n: (d.cost_outside - d.cost_home).toLocaleString(), s: d.serves })}
            </T>
          ) : null}

          {/* Ingredients */}
          <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
            <T w="semibold" style={{ fontSize: 24, color: colors.ink, letterSpacing: -0.4 }}>
              Ingredients
            </T>
            <CircleButton icon="logo-youtube" size={42} onPress={() => Linking.openURL(d.youtube_url)} />
          </View>

          <View style={{ gap: 10 }}>
            <T style={{ color: colors.muted, fontSize: 13 }}>
              {t('{n} ingredients', { n: d.ingredients.length }) + (have ? ' · ' + (missing.length ? t('{n} missing at home', { n: missing.length }) : t('you have everything')) : '')}
            </T>
            {d.ingredients.map((i) => (
              <View key={i.id} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: colors.soft, borderRadius: radius.sm, padding: 14 }}>
                <Ionicons
                  name={i.have === false ? 'add-circle-outline' : i.have ? 'checkmark-circle' : 'ellipse'}
                  size={i.have === null ? 10 : 22}
                  color={i.have === false ? colors.careful : i.have ? colors.fit : (pastel[d.color] ?? pastel.peach).deep}
                  style={i.have === null ? { marginHorizontal: 6 } : undefined}
                />
                <View style={{ flex: 1 }}>
                  <T w="medium" style={{ fontSize: 14 }}>
                    {i.name}
                  </T>
                  {i.is_staple || i.is_optional ? (
                    <T style={{ fontSize: 11, color: colors.muted }}>{i.is_optional ? 'optional garnish' : 'kitchen basic'}</T>
                  ) : null}
                </View>
                <T style={{ color: colors.muted, fontSize: 13 }}>{i.qty}</T>
              </View>
            ))}

            {/* Shop: compare prices of what is missing (or all main ingredients) at nearby stores */}
            {toBuy.length ? (
              <Button
                label={missing.length ? t('Buy {n} missing items', { n: missing.length }) : 'Buy ingredients nearby'}
                icon="basket-outline"
                dark={!!missing.length}
                onPress={() => router.push({ pathname: '/shop', params: { q: toBuy.join(', ') } })}
                style={{ marginTop: 4 }}
              />
            ) : null}

            {swaps.length ? (
              <View style={{ backgroundColor: colors.yellow, borderRadius: radius.md, padding: 16, gap: 8, marginTop: 6 }}>
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                  <Ionicons name="swap-horizontal" size={18} color={colors.ink} />
                  <T w="semibold">Smart swaps</T>
                </View>
                {swaps.flatMap((i) =>
                  i.substitutes.map((s) => (
                    <T key={i.id + s.use} style={{ fontSize: 13.5, lineHeight: 20 }}>
                      {t('No {a}? Use {b}', { a: i.name, b: s.use }) + (s.note ? ` (${s.note.charAt(0).toLowerCase() + s.note.slice(1)})` : '') + '.'}
                    </T>
                  )),
                )}
              </View>
            ) : null}
          </View>

          {/* Recipe: cooking steps, always shown below the ingredients */}
          <T w="semibold" style={{ fontSize: 24, color: colors.ink, letterSpacing: -0.4, marginTop: 6 }}>
            Recipe
          </T>
          <View style={{ gap: 12 }}>
            {d.steps.length === 0 ? (
              <T style={{ color: colors.muted, fontSize: 13.5 }}>No cooking steps saved for this dish yet. Watch the YouTube recipe below.</T>
            ) : null}
            <RecipeSteps steps={d.steps} color={p.bg} />
            <Button label="Watch on YouTube" icon="logo-youtube" onPress={() => Linking.openURL(d.youtube_url)} style={{ marginTop: 8 }} />
          </View>
        </View>
      </ScrollView>
    </View>
  );
}
