import { Ionicons } from '@expo/vector-icons';
import { router, usePathname } from 'expo-router';
import { useState } from 'react';
import { Alert, Pressable, Text, View } from 'react-native';
import { LOOKS, setLook, useLook, type Look } from '../lib/appearance';
import { shopApi } from '../lib/shopApi';
import { supabase } from '../lib/supabase';
import { colors, pastel, radius, type PastelName } from '../lib/theme';
import { T } from './ui';

/** A white card that holds settings rows. */
export function SettingsGroup({ children }: { children: React.ReactNode }) {
  return <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>{children}</View>;
}

/** One settings row: coloured emoji circle, title, optional small value, arrow. */
export function SettingRow({
  emoji,
  color,
  title,
  value,
  onPress,
  top,
  danger,
}: {
  emoji: string;
  color: PastelName;
  title: string;
  value?: string;
  onPress: () => void;
  top?: boolean;
  danger?: boolean;
}) {
  return (
    <Pressable
      onPress={onPress}
      style={({ pressed }) => ({
        flexDirection: 'row',
        alignItems: 'center',
        gap: 14,
        paddingHorizontal: 16,
        paddingVertical: 13,
        borderTopWidth: top ? 1 : 0,
        borderColor: colors.line,
        backgroundColor: pressed ? colors.soft : colors.card,
      })}
    >
      <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: pastel[color].bg, alignItems: 'center', justifyContent: 'center' }}>
        <Text style={{ fontSize: 18 }}>{emoji}</Text>
      </View>
      <T w="semibold" style={{ flex: 1, fontSize: 15, color: danger ? colors.avoid : colors.ink }}>
        {title}
      </T>
      {value ? <T style={{ fontSize: 13, color: colors.muted }}>{value}</T> : null}
      <Ionicons name="chevron-forward" size={18} color={colors.muted} />
    </Pressable>
  );
}

/** "Appearance: Light | Dark | Phone" */
export function AppearancePicker() {
  const look = useLook();
  const path = usePathname();

  async function pick(l: Look) {
    if (l === look) return;
    await setLook(l);
    // Every screen is redrawn in the new colours; come back to this one
    setTimeout(() => router.replace(path as never), 0);
  }

  return (
    <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, gap: 12 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
        <Ionicons name="contrast-outline" size={20} color={colors.ink} />
        <T w="semibold" style={{ flex: 1 }}>
          Appearance
        </T>
      </View>
      <View style={{ flexDirection: 'row', backgroundColor: colors.bg, borderRadius: radius.pill, padding: 4 }}>
        {LOOKS.map((l) => {
          const on = l.key === look;
          return (
            <Pressable
              key={l.key}
              onPress={() => pick(l.key)}
              style={{
                flex: 1,
                height: 42,
                borderRadius: radius.pill,
                backgroundColor: on ? colors.solid : 'transparent',
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 6,
              }}
            >
              <Ionicons name={l.icon} size={16} color={on ? '#fff' : colors.ink} />
              <T w="semibold" style={{ color: on ? '#fff' : colors.ink, fontSize: 14 }}>
                {l.label}
              </T>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

/** A plain text page section: title + lines. Used by Help, About and Privacy. */
export function InfoCard({ title, lines, color = 'card' }: { title?: string; lines: string[]; color?: PastelName | 'card' }) {
  return (
    <View style={{ backgroundColor: color === 'card' ? colors.card : pastel[color].bg, borderRadius: radius.lg, padding: 18, gap: 8 }}>
      {title ? (
        <T w="semibold" style={{ fontSize: 16 }}>
          {title}
        </T>
      ) : null}
      {lines.map((l, i) => (
        <T key={i} style={{ color: colors.inkSoft, lineHeight: 21 }}>
          {l}
        </T>
      ))}
    </View>
  );
}

/** About Zaiqa + Privacy policy rows (customer, store and rider profiles). */
export function AppInfoGroup() {
  return (
    <SettingsGroup>
      <SettingRow emoji="ℹ️" color="blue" title="About Zaiqa" onPress={() => router.push('/about')} />
      <SettingRow emoji="🔒" color="peach" title="Privacy policy" onPress={() => router.push('/privacy')} top />
    </SettingsGroup>
  );
}

/** Red "Delete account" link with a confirm pop-up. Deletes the whole account (all three sides). */
export function DeleteAccountLink({ before }: { before?: () => Promise<unknown> }) {
  const [busy, setBusy] = useState(false);
  function ask() {
    Alert.alert('Delete your account?', 'Your profile, meals, scans, orders, and your store or rider details will be removed for good. This cannot be undone.', [
      { text: 'Cancel', style: 'cancel' },
      {
        text: 'Delete for good',
        style: 'destructive',
        onPress: async () => {
          setBusy(true);
          try {
            await before?.().catch(() => null);
            await shopApi.deleteMyAccount();
            await supabase.auth.signOut();
            router.replace('/welcome');
          } catch (e) {
            Alert.alert('Could not delete', e instanceof Error ? e.message : String(e));
          } finally {
            setBusy(false);
          }
        },
      },
    ]);
  }
  return (
    <Pressable onPress={ask} disabled={busy} style={{ alignItems: 'center', padding: 6, opacity: busy ? 0.5 : 1 }}>
      <T w="semibold" style={{ color: colors.avoid }}>
        {busy ? 'Deleting…' : 'Delete account'}
      </T>
    </Pressable>
  );
}
