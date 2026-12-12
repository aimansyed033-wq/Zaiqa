import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { Image } from 'expo-image';
import { ImageManipulator, SaveFormat } from 'expo-image-manipulator';
import * as ImagePicker from 'expo-image-picker';
import { router } from 'expo-router';
import { useState } from 'react';
import { Alert, Pressable, ScrollView, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { MatchCard } from '../../components/DishCard';
import { Button, ErrorBox, Loading, T } from '../../components/ui';
import { api, estimateKcal, type AIDish, type AIIngredient, type Match } from '../../lib/api';
import { colors, font, pastel, PastelName, radius } from '../../lib/theme';

type Mode = 'dish' | 'ingredients';
type Phase = 'idle' | 'analyzing' | 'review' | 'saving' | 'results';

const modes: { key: Mode; title: string; sub: string; icon: keyof typeof Ionicons.glyphMap; color: PastelName }[] = [
  { key: 'dish', title: 'Snap a dish', sub: 'Get its name, recipe, calories and a YouTube tutorial', icon: 'restaurant', color: 'peach' },
  { key: 'ingredients', title: 'Snap your ingredients', sub: 'See what you can cook now, or with 2–3 more items', icon: 'basket', color: 'green' },
];

/** Shrinks the photo (faster upload + AI) and returns it as base64 JPEG. */
async function prepare(uri: string) {
  const ctx = ImageManipulator.manipulate(uri);
  ctx.resize({ width: 1024 });
  const img = await ctx.renderAsync();
  const out = await img.saveAsync({ compress: 0.6, format: SaveFormat.JPEG, base64: true });
  return { uri: out.uri, base64: out.base64 ?? '' };
}

export default function Scan() {
  const [mode, setMode] = useState<Mode>('ingredients');
  const [phase, setPhase] = useState<Phase>('idle');
  const [photo, setPhoto] = useState<string | null>(null);
  const [imageUrl, setImageUrl] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [demo, setDemo] = useState(false);

  // ingredients flow
  const [aiItems, setAiItems] = useState<{ items: AIIngredient[] } | null>(null);
  const [items, setItems] = useState<AIIngredient[]>([]);
  const [newItem, setNewItem] = useState('');
  const [haveIds, setHaveIds] = useState<number[]>([]);
  const [matches, setMatches] = useState<Match[]>([]);

  // dish flow
  const [aiDish, setAiDish] = useState<AIDish | null>(null);
  const [dishName, setDishName] = useState('');

  function reset() {
    setPhase('idle');
    setPhoto(null);
    setImageUrl(null);
    setError(null);
    setAiItems(null);
    setItems([]);
    setMatches([]);
    setAiDish(null);
  }

  function choosePhoto() {
    Alert.alert('Add a photo', undefined, [
      { text: 'Camera', onPress: () => pick(true) },
      { text: 'Gallery', onPress: () => pick(false) },
      { text: 'Cancel', style: 'cancel' },
    ]);
  }

  async function pick(fromCamera: boolean) {
    const perm = fromCamera ? await ImagePicker.requestCameraPermissionsAsync() : await ImagePicker.requestMediaLibraryPermissionsAsync();
    if (!perm.granted) {
      Alert.alert('Permission needed', 'Please allow access so Zaiqa can see the photo.');
      return;
    }
    const opts: ImagePicker.ImagePickerOptions = { mediaTypes: ['images'], quality: 1 };
    const res = fromCamera ? await ImagePicker.launchCameraAsync(opts) : await ImagePicker.launchImageLibraryAsync(opts);
    if (res.canceled) return;

    reset();
    setPhoto(res.assets[0].uri);
    setPhase('analyzing');
    try {
      const img = await prepare(res.assets[0].uri);
      // upload and AI run at the same time
      const [url, ai] = await Promise.all([
        api.uploadPhoto(img.base64),
        mode === 'dish' ? api.analyze<AIDish>('dish', img.base64) : api.analyze<{ items: AIIngredient[] }>('ingredients', img.base64),
      ]);
      setImageUrl(url);
      setDemo(!!ai.demo);
      if (mode === 'dish') {
        const d = ai as AIDish;
        if (!d.is_food || !d.name) throw new Error("Zaiqa couldn't find a dish in this photo. Try a clearer photo of the plate.");
        setAiDish(d);
        setDishName(d.name);
      } else {
        const list = (ai as { items: AIIngredient[] }).items ?? [];
        if (!list.length) throw new Error("No food items found in this photo. Try again with the items spread out.");
        setAiItems(ai as { items: AIIngredient[] });
        setItems(list);
      }
      setPhase('review');
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
      setPhase('idle');
    }
  }

  function addItem() {
    const name = newItem.trim();
    if (!name) return;
    if (!items.some((i) => i.name.toLowerCase() === name.toLowerCase())) setItems([...items, { name }]);
    setNewItem('');
  }

  async function findDishes() {
    setPhase('saving');
    setError(null);
    try {
      const saved = await api.scanIngredients(imageUrl, aiItems, items);
      const ids = saved.map((s) => s.ingredient_id);
      setHaveIds(ids);
      setMatches(await api.findDishes(ids, 3));
      setPhase('results');
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
      setPhase('review');
    }
  }

  async function saveDish() {
    if (!aiDish) return;
    setPhase('saving');
    setError(null);
    try {
      const id = await api.saveAIDish({ ...aiDish, name: dishName.trim() || aiDish.name }, imageUrl);
      reset();
      router.push(`/recipe/${id}`);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
      setPhase('review');
    }
  }

  const now = matches.filter((m) => m.missing_count === 0);
  const near = matches.filter((m) => m.missing_count > 0);
  const range = aiDish ? estimateKcal(aiDish) : null;

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 130, gap: 18 }} keyboardShouldPersistTaps="handled">
        <View style={{ flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'space-between' }}>
          <View style={{ gap: 4 }}>
            <T w="semibold" style={{ fontSize: 30, letterSpacing: -0.8 }}>
              Snap it.
            </T>
            <T style={{ color: colors.inkSoft }}>Know it. Cook it.</T>
          </View>
          {phase !== 'idle' ? (
            <Pressable onPress={reset} style={{ flexDirection: 'row', alignItems: 'center', gap: 4, padding: 6 }}>
              <Ionicons name="refresh" size={16} color={colors.inkSoft} />
              <T style={{ color: colors.inkSoft }}>New scan</T>
            </Pressable>
          ) : null}
        </View>

        {phase === 'idle'
          ? modes.map((m) => {
              const active = m.key === mode;
              return (
                <Pressable
                  key={m.key}
                  onPress={() => setMode(m.key)}
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: 14,
                    padding: 16,
                    borderRadius: radius.lg,
                    backgroundColor: pastel[m.color].bg,
                    borderWidth: 2.5,
                    borderColor: active ? colors.ink : 'transparent',
                  }}
                >
                  <View style={{ width: 52, height: 52, borderRadius: 26, backgroundColor: colors.card, alignItems: 'center', justifyContent: 'center' }}>
                    <Ionicons name={m.icon} size={24} color={colors.ink} />
                  </View>
                  <View style={{ flex: 1, gap: 2 }}>
                    <T w="semibold" style={{ fontSize: 16 }}>
                      {m.title}
                    </T>
                    <T style={{ fontSize: 12.5, color: colors.inkSoft, lineHeight: 18 }}>{m.sub}</T>
                  </View>
                  <Ionicons name={active ? 'radio-button-on' : 'radio-button-off'} size={22} color={colors.ink} />
                </Pressable>
              );
            })
          : null}

        {/* Photo: tap the box to choose camera or gallery */}
        <Pressable
          disabled={phase !== 'idle'}
          onPress={choosePhoto}
          style={{
            height: phase === 'idle' ? 240 : 200,
            borderRadius: radius.lg,
            backgroundColor: colors.card,
            borderWidth: photo ? 0 : 2,
            borderStyle: 'dashed',
            borderColor: '#D5D6DB',
            overflow: 'hidden',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          {photo ? (
            <Image source={{ uri: photo }} style={{ width: '100%', height: '100%' }} contentFit="cover" />
          ) : (
            <View style={{ alignItems: 'center', gap: 8 }}>
              <View style={{ width: 64, height: 64, borderRadius: 32, backgroundColor: colors.green, alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name="camera" size={30} color={colors.ink} />
              </View>
              <T w="semibold">Tap to add a photo</T>
              <T style={{ color: colors.muted, fontSize: 13 }}>{mode === 'dish' ? 'Photo of a cooked dish' : 'Photo of raw items at home'}</T>
            </View>
          )}
          {phase === 'analyzing' ? (
            <View style={{ position: 'absolute', inset: 0, backgroundColor: colors.glass, alignItems: 'center', justifyContent: 'center' }}>
              <Loading label={mode === 'dish' ? 'Recognising the dish…' : 'Finding ingredients…'} />
            </View>
          ) : null}
        </Pressable>

        {error ? <ErrorBox message={error} /> : null}

        {demo && phase !== 'idle' && phase !== 'analyzing' ? (
          <View style={{ flexDirection: 'row', gap: 8, backgroundColor: colors.yellow, borderRadius: radius.md, padding: 12 }}>
            <Ionicons name="information-circle" size={18} color={colors.ink} />
            <T style={{ flex: 1, fontSize: 12.5, lineHeight: 18 }}>
              Demo mode: no Gemini key is set in Supabase yet, so these are sample results, not from your photo.
            </T>
          </View>
        ) : null}

        {/* ---------- Ingredients: review ---------- */}
        {mode === 'ingredients' && (phase === 'review' || phase === 'saving') ? (
          <View style={{ gap: 14 }}>
            <T w="semibold" style={{ fontSize: 20 }}>
              Is this right?
            </T>
            <T style={{ color: colors.inkSoft, fontSize: 13 }}>Remove anything wrong and add what the photo missed.</T>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
              {items.map((i) => (
                <View
                  key={i.name}
                  style={{ flexDirection: 'row', alignItems: 'center', gap: 6, backgroundColor: colors.card, borderRadius: radius.pill, paddingLeft: 14, paddingRight: 8, paddingVertical: 8 }}
                >
                  <T w="medium" style={{ fontSize: 13 }}>
                    {i.name}
                  </T>
                  <Pressable onPress={() => setItems(items.filter((x) => x !== i))} hitSlop={8}>
                    <Ionicons name="close-circle" size={18} color={colors.muted} />
                  </Pressable>
                </View>
              ))}
            </View>
            <View style={{ flexDirection: 'row', gap: 8 }}>
              <TextInput
                value={newItem}
                onChangeText={setNewItem}
                onSubmitEditing={addItem}
                placeholder={t('Add item')}
                placeholderTextColor={colors.muted}
                returnKeyType="done"
                style={{
                  flex: 1,
                  height: 48,
                  borderRadius: radius.pill,
                  borderWidth: 1,
                  borderColor: colors.border,
                  backgroundColor: colors.card,
                  paddingHorizontal: 18,
                  fontFamily: font.regular,
                  color: colors.ink,
                }}
              />
              <Pressable onPress={addItem} style={{ width: 48, height: 48, borderRadius: 24, backgroundColor: colors.green, alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name="add" size={22} color={colors.ink} />
              </Pressable>
            </View>
            <Button label="What can I cook?" icon="sparkles" onPress={findDishes} loading={phase === 'saving'} disabled={!items.length} />
          </View>
        ) : null}

        {/* ---------- Ingredients: results ---------- */}
        {mode === 'ingredients' && phase === 'results' ? (
          <View style={{ gap: 14 }}>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
              {items.map((i) => (
                <View key={i.name} style={{ backgroundColor: colors.green, borderRadius: radius.pill, paddingHorizontal: 12, paddingVertical: 6 }}>
                  <T style={{ fontSize: 12 }}>{i.name}</T>
                </View>
              ))}
            </View>

            <T w="semibold" style={{ fontSize: 22, letterSpacing: -0.4 }}>
              Cook right now
            </T>
            {now.length ? (
              now.map((m) => <MatchCard key={m.dish_id} m={m} have={haveIds} />)
            ) : (
              <T style={{ color: colors.muted, fontSize: 13 }}>Nothing complete yet; see the dishes just a few items away below.</T>
            )}

            <T w="semibold" style={{ fontSize: 22, letterSpacing: -0.4, marginTop: 6 }}>
              Just 1–3 items away
            </T>
            {near.length ? (
              near.map((m) => <MatchCard key={m.dish_id} m={m} have={haveIds} />)
            ) : (
              <T style={{ color: colors.muted, fontSize: 13 }}>No close matches. Try adding more items.</T>
            )}
            <Button label="Scan again" icon="camera" dark={false} onPress={reset} />
          </View>
        ) : null}

        {/* ---------- Dish: review ---------- */}
        {mode === 'dish' && aiDish && (phase === 'review' || phase === 'saving') ? (
          <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 18, gap: 14 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
              <T style={{ color: colors.muted, fontSize: 12 }}>
                {aiDish.confidence ? t('{n}% sure', { n: Math.round(aiDish.confidence * 100) }) : t('AI result')}
              </T>
              <T style={{ fontSize: 28 }}>{aiDish.emoji ?? '🍽️'}</T>
            </View>
            <View style={{ gap: 4 }}>
              <T style={{ fontSize: 12, color: colors.inkSoft }}>Dish name (tap to correct)</T>
              <TextInput
                value={dishName}
                onChangeText={setDishName}
                style={{ fontFamily: font.semibold, fontSize: 26, color: colors.ink, paddingVertical: 4, borderBottomWidth: 1, borderColor: colors.line }}
              />
              {aiDish.urdu_name ? <T style={{ color: colors.muted }}>{aiDish.urdu_name}</T> : null}
            </View>
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <View style={{ flex: 1, backgroundColor: colors.peach, borderRadius: radius.md, padding: 12 }}>
                <T style={{ fontSize: 11, color: colors.inkSoft }}>Calorie range / serving</T>
                <T w="bold" style={{ fontSize: 18 }}>
                  {(range ? `${range.low}–${range.high}` : '—') + ' kcal'}
                </T>
              </View>
              <View style={{ flex: 1, backgroundColor: colors.blue, borderRadius: radius.md, padding: 12 }}>
                <T style={{ fontSize: 11, color: colors.inkSoft }}>Time · Serves</T>
                <T w="bold" style={{ fontSize: 18 }}>
                  {aiDish.minutes ?? '–'} min · {aiDish.serves ?? '–'}
                </T>
              </View>
            </View>
            <View style={{ gap: 6 }}>
              <T w="semibold">Ingredients found</T>
              <T style={{ color: colors.inkSoft, fontSize: 13, lineHeight: 19 }}>{aiDish.ingredients.map((i) => i.name).join(', ')}</T>
            </View>
            <Button label="Save & see full recipe" icon="arrow-forward" onPress={saveDish} loading={phase === 'saving'} />
          </View>
        ) : null}
      </ScrollView>
    </SafeAreaView>
  );
}
