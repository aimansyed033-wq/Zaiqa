import { Ionicons } from '@expo/vector-icons';
import { Image } from 'expo-image';
import { router, usePathname } from 'expo-router';
import { useState } from 'react';
import { ActivityIndicator, Alert, Pressable, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { LanguagePicker } from '../../components/Language';
import { DeleteAccountLink } from '../../components/Settings';
import { T } from '../../components/ui';
import { api } from '../../lib/api';
import { LOOKS, setLook, useLook, type Look } from '../../lib/appearance';
import { useAuth } from '../../lib/auth';
import { pickAndUpload } from '../../lib/photo';
import { shopApi } from '../../lib/shopApi';
import { supabase } from '../../lib/supabase';
import { colors, pastel, PastelName, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

type Row = { icon: keyof typeof Ionicons.glyphMap; label: string; color: PastelName; go: () => void };

/** One line of the menu: a round coloured icon, the label and an arrow. */
function MenuRow({ icon, label, color, onPress, top, open }: { icon: keyof typeof Ionicons.glyphMap; label: string; color: PastelName | 'danger'; onPress: () => void; top?: boolean; open?: boolean }) {
  return (
    <Pressable
      onPress={onPress}
      style={{ flexDirection: 'row', alignItems: 'center', gap: 14, padding: 16, borderTopWidth: top ? 1 : 0, borderColor: colors.line }}
    >
      <View
        style={{
          width: 44,
          height: 44,
          borderRadius: 22,
          backgroundColor: color === 'danger' ? colors.avoidBg : pastel[color].bg,
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <Ionicons name={icon} size={21} color={colors.ink} />
      </View>
      <T w="semibold" style={{ fontSize: 15.5, flex: 1 }}>
        {label}
      </T>
      {open === undefined ? (
        color === 'danger' ? null : <Ionicons name="chevron-forward" size={18} color={colors.muted} />
      ) : (
        <Ionicons name={open ? 'chevron-up' : 'chevron-down'} size={18} color={colors.muted} />
      )}
    </Pressable>
  );
}

/**
 * Customer profile (layout from the second design): photo, a short menu, language, delete account.
 * "Earn with Zaiqa" opens the rider and store sides of the same account, with no new log-in.
 * Light/dark and language are here too; notifications open from the bell on Home.
 */
export default function Profile() {
  const { session } = useAuth();
  const acc = useData(() => api.account());
  const sides = useData(() => shopApi.mySides().catch(() => ({ rider: false, shop: false })));
  const name = acc.data?.full_name ?? '';
  const avatar = acc.data?.avatar_url ?? null;
  const [busy, setBusy] = useState(false);
  const [earnOpen, setEarnOpen] = useState(false);
  const look = useLook();
  const path = usePathname();

  async function pickLook(l: Look) {
    if (l === look) return;
    await setLook(l);
    // Every screen is redrawn in the new colours; come back to this one
    setTimeout(() => router.replace(path as never), 0);
  }

  async function setPhoto(url: string | null) {
    setBusy(true);
    try {
      await api.setAvatar(url);
      acc.reload();
    } catch (e) {
      Alert.alert('Could not save photo', e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  async function pick(camera: boolean) {
    setBusy(true);
    const url = await pickAndUpload(camera).catch(() => null);
    setBusy(false);
    if (url) setPhoto(url);
  }

  // Like WhatsApp: tap the picture to take one, choose one, or remove it
  function changePhoto() {
    Alert.alert('Profile photo', undefined, [
      { text: 'Camera', onPress: () => pick(true) },
      { text: 'Gallery', onPress: () => pick(false) },
      ...(avatar ? [{ text: 'Remove photo', style: 'destructive' as const, onPress: () => setPhoto(null) }] : []),
      { text: 'Cancel', style: 'cancel' as const },
    ]);
  }

  const rows: Row[] = [
    { icon: 'create-outline', label: 'Edit profile', color: 'peach', go: () => router.push('/edit-profile') },
    { icon: 'heart-outline', label: 'Health & diet', color: 'pink', go: () => router.push('/health') },
    { icon: 'bookmark-outline', label: 'Favourites', color: 'purple', go: () => router.push('/favourites') },
    { icon: 'receipt-outline', label: 'History', color: 'yellow', go: () => router.push('/orders') },
    { icon: 'pie-chart-outline', label: 'Report', color: 'green', go: () => router.navigate('/report') },
  ];

  async function logout() {
    await supabase.auth.signOut();
    router.replace('/welcome');
  }

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 130, gap: 22 }}>
        {/* Who is logged in */}
        <View style={{ alignItems: 'center', gap: 8, paddingTop: 10 }}>
          <Pressable onPress={changePhoto} disabled={busy}>
            <View style={{ width: 96, height: 96, borderRadius: 48, backgroundColor: colors.green, alignItems: 'center', justifyContent: 'center', overflow: 'hidden' }}>
              {avatar ? (
                <Image source={{ uri: avatar }} style={{ width: 96, height: 96 }} contentFit="cover" />
              ) : name ? (
                <Text style={{ fontSize: 38, color: colors.ink }}>{name.trim().charAt(0).toUpperCase()}</Text>
              ) : (
                <Ionicons name="person" size={44} color={colors.ink} />
              )}
              {busy ? (
                <View style={{ position: 'absolute', top: 0, left: 0, right: 0, bottom: 0, backgroundColor: 'rgba(0,0,0,0.35)', alignItems: 'center', justifyContent: 'center' }}>
                  <ActivityIndicator color="#fff" />
                </View>
              ) : null}
            </View>
            <View
              style={{
                position: 'absolute',
                right: -2,
                bottom: -2,
                width: 34,
                height: 34,
                borderRadius: 17,
                backgroundColor: colors.solid,
                borderWidth: 3,
                borderColor: colors.bg,
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Ionicons name="camera" size={15} color="#fff" />
            </View>
          </Pressable>
          <T w="bold" style={{ fontSize: 22 }}>
            {name || ' '}
          </T>
          <T style={{ color: colors.muted, fontSize: 13 }}>{acc.data?.email ?? session?.user.email ?? ''}</T>
        </View>

        {/* Menu */}
        <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
          {rows.map((r, i) => (
            <MenuRow key={r.label} icon={r.icon} label={r.label} color={r.color} onPress={r.go} top={i > 0} />
          ))}

          {/* Earn with Zaiqa: rider and store sides of the same account */}
          <MenuRow icon="wallet-outline" label="Earn with Zaiqa" color="blue" onPress={() => setEarnOpen(!earnOpen)} top open={earnOpen} />
          {earnOpen ? (
            <View style={{ paddingHorizontal: 16, paddingBottom: 14, gap: 10 }}>
              {[
                { emoji: '🛵', label: sides.data?.rider ? 'Rider mode' : 'Become a rider', go: () => router.push('/rider') },
                { emoji: '🏪', label: sides.data?.shop ? 'My store' : 'Open your store', go: () => router.push('/seller') },
              ].map((s) => (
                <Pressable
                  key={s.label}
                  onPress={s.go}
                  style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: colors.soft, borderRadius: radius.md, paddingVertical: 12, paddingHorizontal: 14, marginLeft: 58 }}
                >
                  <Text style={{ fontSize: 20 }}>{s.emoji}</Text>
                  <T w="medium" style={{ flex: 1, fontSize: 14.5 }}>
                    {s.label}
                  </T>
                  <Ionicons name="arrow-forward" size={16} color={colors.inkSoft} />
                </Pressable>
              ))}
            </View>
          ) : null}

          <MenuRow icon="log-out-outline" label="Log out" color="danger" onPress={logout} top />
        </View>

        {/* Light / dark */}
        <View style={{ gap: 10 }}>
          <T w="semibold" style={{ fontSize: 16 }}>
            Appearance
          </T>
          <View style={{ flexDirection: 'row', gap: 10 }}>
            {LOOKS.filter((m) => m.key !== 'system').map((m) => {
              const sel = look === m.key;
              return (
                <Pressable
                  key={m.key}
                  onPress={() => pickLook(m.key)}
                  style={{ flex: 1, alignItems: 'center', gap: 8, paddingVertical: 16, borderRadius: radius.md, backgroundColor: sel ? colors.solid : colors.card }}
                >
                  <Ionicons name={m.icon} size={22} color={sel ? '#fff' : colors.ink} />
                  <T w="semibold" style={{ fontSize: 13.5, color: sel ? '#fff' : colors.ink }}>
                    {m.label}
                  </T>
                </Pressable>
              );
            })}
          </View>
        </View>

        <LanguagePicker />

        <DeleteAccountLink />
      </ScrollView>
    </SafeAreaView>
  );
}
