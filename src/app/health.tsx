import { Ionicons } from '@expo/vector-icons';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, Pressable, ScrollView, Text, TextInput, View } from 'react-native';
import { TopBar } from '../components/kit';
import { Button, ErrorBox, Loading, T } from '../components/ui';
import { t as tr } from '../lib/i18n';
import { api } from '../lib/api';
import { colors, font, pastel, PastelName, radius } from '../lib/theme';
import { useData } from '../lib/useData';

const chipColors: PastelName[] = ['peach', 'pink', 'yellow', 'green'];

function Chip({ label, on, color, onPress }: { label: string; on: boolean; color: PastelName; onPress: () => void }) {
  return (
    <Pressable
      onPress={onPress}
      style={{
        flexDirection: 'row',
        alignItems: 'center',
        gap: 6,
        paddingHorizontal: 16,
        paddingVertical: 10,
        borderRadius: radius.pill,
        backgroundColor: on ? colors.solid : pastel[color].bg,
      }}
    >
      {on ? <Ionicons name="checkmark" size={14} color="#fff" /> : null}
      <T w="medium" style={{ fontSize: 13, color: on ? '#fff' : colors.ink }}>
        {label}
      </T>
    </Pressable>
  );
}

function CustomChip({ label, onRemove }: { label: string; onRemove: () => void }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingLeft: 16, paddingRight: 10, paddingVertical: 10, borderRadius: radius.pill, backgroundColor: colors.solid }}>
      <T w="medium" style={{ fontSize: 13, color: '#fff' }}>
        {label}
      </T>
      <Pressable onPress={onRemove} hitSlop={8}>
        <Ionicons name="close-circle" size={16} color="#fff" />
      </Pressable>
    </View>
  );
}

/** A small box to type your own condition / allergy */
function AddBox({ placeholder, onAdd }: { placeholder: string; onAdd: (v: string) => Promise<boolean> }) {
  const [v, setV] = useState('');
  const [busy, setBusy] = useState(false);
  async function add() {
    if (v.trim().length < 2 || busy) return;
    setBusy(true);
    if (await onAdd(v.trim())) setV('');
    setBusy(false);
  }
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, height: 48, borderRadius: radius.pill, borderWidth: 1, borderColor: colors.border, backgroundColor: colors.card, paddingLeft: 18, paddingRight: 6 }}>
      <TextInput
        value={v}
        onChangeText={setV}
        onSubmitEditing={add}
        placeholder={tr(placeholder)}
        placeholderTextColor={colors.muted}
        returnKeyType="done"
        style={{ flex: 1, fontFamily: font.regular, fontSize: 14, color: colors.ink }}
      />
      <Pressable onPress={add} disabled={busy} style={{ height: 36, paddingHorizontal: 14, borderRadius: 18, backgroundColor: colors.solid, flexDirection: 'row', alignItems: 'center', gap: 4, opacity: v.trim().length < 2 ? 0.4 : 1 }}>
        <Ionicons name="add" size={16} color="#fff" />
        <T w="semibold" style={{ color: '#fff', fontSize: 13 }}>
          Add
        </T>
      </Pressable>
    </View>
  );
}

export default function Health() {
  const prof = useData(() => api.profile());
  const today = useData(() => api.today());
  const [name, setName] = useState('');
  const [target, setTarget] = useState(2000);
  const [selected, setSelected] = useState<number[]>([]);
  const [saving, setSaving] = useState(false);
  const [dirty, setDirty] = useState(false);

  useEffect(() => {
    if (prof.data && !dirty) {
      setName(prof.data.full_name);
      setTarget(prof.data.target);
      setSelected(prof.data.selected);
    }
  }, [prof.data, dirty]);

  const change = <T,>(fn: (v: T) => void) => (v: T) => {
    setDirty(true);
    fn(v);
  };
  const toggle = (id: number) => change(setSelected)(selected.includes(id) ? selected.filter((x) => x !== id) : [...selected, id]);

  async function save() {
    setSaving(true);
    try {
      await api.saveProfile(name, target, selected);
      setDirty(false);
      await Promise.all([prof.reload(), today.reload()]);
      Alert.alert('Saved', 'Every dish now checks against your new health profile.');
    } catch (e) {
      Alert.alert('Could not save', e instanceof Error ? e.message : String(e));
    } finally {
      setSaving(false);
    }
  }

  async function removeMeal(id: number) {
    try {
      await api.deleteMeal(id);
      today.reload();
    } catch (e) {
      Alert.alert('Could not remove', e instanceof Error ? e.message : String(e));
    }
  }

  const custom = prof.data?.custom ?? [];

  async function addCustom(kind: 'condition' | 'allergy', text: string) {
    try {
      const r = await api.addCustomHealth(kind, text);
      // a known one (e.g. "Diabetes") is simply ticked
      if (r.known && r.id != null && !selected.includes(r.id)) setSelected([...selected, r.id]);
      await prof.reload();
      return true;
    } catch (e) {
      Alert.alert('Could not save', e instanceof Error ? e.message : String(e));
      return false;
    }
  }

  async function removeCustom(id: number) {
    try {
      await api.removeCustomHealth(id);
      prof.reload();
    } catch (e) {
      Alert.alert('Could not remove', e instanceof Error ? e.message : String(e));
    }
  }

  const conditions = prof.data?.options.filter((o) => o.kind === 'condition') ?? [];
  const allergies = prof.data?.options.filter((o) => o.kind === 'allergy') ?? [];
  const t = today.data;
  const pct = t ? Math.min(100, (t.eaten / Math.max(t.target, 1)) * 100) : 0;
  const over = t ? t.left < 0 : false;

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title="Health & diet" fallback="/profile" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, paddingBottom: 60, gap: 22 }} keyboardShouldPersistTaps="handled">
        {/* Calories left today */}
        <Pressable
          onPress={() => router.push('/stats')}
          style={{ flexDirection: 'row', alignItems: 'center', gap: 14, backgroundColor: colors.solid, borderRadius: radius.lg, padding: 18 }}
        >
          <View style={{ flex: 1 }}>
            <T style={{ color: '#BDBEC4', fontSize: 12 }}>{over ? 'Over your target today' : 'Calories left today'}</T>
            <T w="bold" style={{ color: over ? colors.peachDeep : '#fff', fontSize: 30, letterSpacing: -0.5 }}>
              {t ? Math.abs(t.left) : '–'} <Text style={{ fontSize: 14, fontFamily: font.medium, color: '#BDBEC4' }}>kcal</Text>
            </T>
            <View style={{ height: 8, borderRadius: 4, backgroundColor: '#333', marginTop: 10, overflow: 'hidden' }}>
              <View
                style={{
                  width: `${pct}%`,
                  height: '100%',
                  backgroundColor: over ? colors.peachDeep : colors.greenDeep,
                  borderRadius: 4,
                }}
              />
            </View>
            <T style={{ color: '#8F9097', fontSize: 11, marginTop: 6 }}>
              {t ? tr('{eaten} eaten of {target} · {n} meals', { eaten: t.eaten, target: t.target, n: t.meals.length }) : ' '}
            </T>
          </View>
          <Pressable
            onPress={() => router.navigate('/scan')}
            style={{ width: 58, height: 58, borderRadius: 29, backgroundColor: colors.green, alignItems: 'center', justifyContent: 'center' }}
          >
            <Ionicons name="camera" size={24} color={colors.ink} />
          </Pressable>
        </Pressable>
        {prof.error ? <ErrorBox message={prof.error} onRetry={prof.reload} /> : null}
        {!prof.data && prof.loading ? <Loading /> : null}

        {prof.data ? (
          <>
            <View style={{ backgroundColor: colors.green, borderRadius: radius.lg, padding: 20, gap: 12 }}>
              <T w="medium" style={{ color: colors.inkSoft }}>
                Daily calorie target (your diet plan)
              </T>
              <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
                <Pressable onPress={() => change(setTarget)(Math.max(800, target - 100))} style={stepBtn()}>
                  <Ionicons name="remove" size={22} color={colors.ink} />
                </Pressable>
                <T w="bold" style={{ fontSize: 40, letterSpacing: -1 }}>
                  {target}
                  <Text style={{ fontSize: 15, fontFamily: font.medium, color: colors.inkSoft }}> kcal</Text>
                </T>
                <Pressable onPress={() => change(setTarget)(Math.min(5000, target + 100))} style={stepBtn()}>
                  <Ionicons name="add" size={22} color={colors.ink} />
                </Pressable>
              </View>
              <T style={{ fontSize: 12, color: colors.inkSoft }}>Tip: about 1,600–1,800 for weight loss, 2,000–2,400 to maintain.</T>
            </View>

            <View style={{ gap: 12 }}>
              <T w="semibold" style={{ fontSize: 20 }}>
                Health conditions
              </T>
              <T style={{ color: colors.muted, fontSize: 13 }}>Zaiqa warns you when a dish doesn't suit these.</T>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
                {conditions.map((c, i) => (
                  <Chip key={c.id} label={c.name} color={chipColors[i % chipColors.length]} on={selected.includes(c.id)} onPress={() => toggle(c.id)} />
                ))}
                {custom
                  .filter((c) => c.kind === 'condition')
                  .map((c) => (
                    <CustomChip key={c.id} label={c.name} onRemove={() => removeCustom(c.id)} />
                  ))}
              </View>
              <AddBox placeholder="Type a condition" onAdd={(v) => addCustom('condition', v)} />
            </View>

            <View style={{ gap: 12 }}>
              <T w="semibold" style={{ fontSize: 20 }}>
                Allergies
              </T>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
                {allergies.map((a) => (
                  <Chip key={a.id} label={a.name} color="blue" on={selected.includes(a.id)} onPress={() => toggle(a.id)} />
                ))}
                {custom
                  .filter((c) => c.kind === 'allergy')
                  .map((c) => (
                    <CustomChip key={c.id} label={c.name} onRemove={() => removeCustom(c.id)} />
                  ))}
              </View>
              <AddBox placeholder="Type an allergy" onAdd={(v) => addCustom('allergy', v)} />
              <T style={{ color: colors.muted, fontSize: 12 }}>A typed allergy is checked against every dish's ingredients.</T>
            </View>

            <Button label={dirty ? 'Save my profile' : 'Saved'} icon={dirty ? 'save-outline' : 'checkmark'} onPress={save} loading={saving} disabled={!dirty} />
          </>
        ) : null}

        {/* Today's diary */}
        <View style={{ gap: 12 }}>
          <View style={{ flexDirection: 'row', alignItems: 'baseline', justifyContent: 'space-between' }}>
            <T w="semibold" style={{ fontSize: 20 }}>
              Today's meals
            </T>
            {today.data ? (
              <T style={{ color: colors.muted, fontSize: 13 }}>
                {today.data.eaten} / {today.data.target} kcal
              </T>
            ) : null}
          </View>
          {today.data?.meals.length ? (
            <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
              {today.data.meals.map((m, i) => (
                <Pressable
                  key={m.id}
                  onPress={() => router.push(`/recipe/${m.dish_id}`)}
                  style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14, borderTopWidth: i ? 1 : 0, borderColor: colors.line }}
                >
                  <View style={{ width: 42, height: 42, borderRadius: 21, backgroundColor: (pastel[m.color] ?? pastel.peach).bg, alignItems: 'center', justifyContent: 'center' }}>
                    <Text style={{ fontSize: 20 }}>{m.emoji}</Text>
                  </View>
                  <View style={{ flex: 1 }}>
                    <T w="medium">{m.name}</T>
                    <T style={{ fontSize: 12, color: colors.muted }}>
                      {Number(m.servings)} serving{Number(m.servings) === 1 ? '' : 's'} · {m.kcal} kcal
                    </T>
                  </View>
                  <Pressable onPress={() => removeMeal(m.id)} hitSlop={10}>
                    <Ionicons name="trash-outline" size={18} color={colors.muted} />
                  </Pressable>
                </Pressable>
              ))}
            </View>
          ) : (
            <T style={{ color: colors.muted, fontSize: 13 }}>Nothing logged today. Open a recipe and tap “I ate this”.</T>
          )}
        </View>

      </ScrollView>
    </View>
  );
}

const stepBtn = () => ({
  width: 48,
  height: 48,
  borderRadius: 24,
  backgroundColor: colors.card,
  alignItems: 'center' as const,
  justifyContent: 'center' as const,
});
