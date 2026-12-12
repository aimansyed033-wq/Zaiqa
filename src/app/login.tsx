import { Ionicons } from '@expo/vector-icons';
import { Redirect, router, useLocalSearchParams } from 'expo-router';
import { t, useLang } from '../lib/i18n';
import { useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Button, ErrorBox, T } from '../components/ui';
import { useAuth } from '../lib/auth';
import { supabase } from '../lib/supabase';
import { colors, font, radius } from '../lib/theme';

function Field(props: React.ComponentProps<typeof TextInput> & { label: string }) {
  const { label, ...rest } = props;
  return (
    <View style={{ gap: 6 }}>
      <T w="medium" style={{ fontSize: 13, color: colors.inkSoft }}>
        {label}
      </T>
      <TextInput
        placeholderTextColor={colors.muted}
        {...rest}
        style={{
          height: 54,
          borderRadius: radius.pill,
          borderWidth: 1,
          borderColor: colors.border,
          backgroundColor: colors.card,
          paddingHorizontal: 20,
          fontFamily: font.regular,
          fontSize: 15,
          color: colors.ink,
        }}
      />
    </View>
  );
}

/**
 * Log in / create account, in the same "desi editorial" look as the front page:
 * back button, Urdu calligraphy, serif greeting, and a privacy note at the bottom.
 * One account for everything: rider and store are opened later from Profile.
 */
export default function Login() {
  const { session } = useAuth();
  const lang = useLang();
  const params = useLocalSearchParams<{ mode?: string }>();
  const [mode, setMode] = useState<'login' | 'signup'>(params.mode === 'signup' ? 'signup' : 'login');
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);

  if (session && !busy) return <Redirect href="/" />;

  async function submit() {
    setError(null);
    setInfo(null);
    if (!email.includes('@') || password.length < 6) {
      setError('Enter a valid email and a password of at least 6 characters.');
      return;
    }
    setBusy(true);
    try {
      if (mode === 'login') {
        const { error } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
        if (error) throw error;
      } else {
        const { data, error } = await supabase.auth.signUp({
          email: email.trim(),
          password,
          options: { data: { full_name: name.trim() } },
        });
        if (error) throw error;
        if (!data.session) {
          setInfo('Account created. Check your email to confirm it, then log in. (Or turn off "Confirm email" in Supabase → Authentication → Sign In / Providers.)');
          setMode('login');
        }
      }
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }}>
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <ScrollView contentContainerStyle={{ padding: 24, paddingTop: 10, gap: 16, flexGrow: 1 }} keyboardShouldPersistTaps="handled">
          {/* Back */}
          <Pressable
            onPress={() => (router.canGoBack() ? router.back() : router.replace('/welcome'))}
            hitSlop={8}
            style={{
              width: 42,
              height: 42,
              borderRadius: 21,
              borderWidth: 1,
              borderColor: colors.border,
              backgroundColor: colors.card,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <Ionicons name="chevron-back" size={20} color={colors.ink} />
          </Pressable>

          {/* Calligraphy + greeting */}
          <View style={{ marginTop: 4, marginBottom: 10 }}>
            <Text
              style={{
                fontFamily: 'NotoNastaliqUrdu_600SemiBold',
                fontSize: 52,
                color: colors.fit,
                lineHeight: 112,
                alignSelf: 'flex-start',
                textAlign: 'left',
                writingDirection: 'ltr',
              }}
            >
              زائقہ
            </Text>
            {lang === 'ur' ? (
              <T w="bold" style={{ fontSize: 30, lineHeight: 52 }}>
                {mode === 'login' ? 'Welcome back.' : 'Join Zaiqa.'}
              </T>
            ) : (
              <Text style={{ fontFamily: 'InstrumentSerif_400Regular', fontSize: 42, lineHeight: 44, color: colors.ink }}>
                {mode === 'login' ? 'Welcome ' : 'Join '}
                <Text style={{ fontFamily: 'InstrumentSerif_400Regular_Italic', color: colors.fit }}>{mode === 'login' ? 'back' : 'Zaiqa'}</Text>.
              </Text>
            )}
            <T style={{ color: colors.inkSoft, fontSize: 14, marginTop: 6 }}>Snap it. Know it. Cook it.</T>
          </View>

          {mode === 'signup' ? <Field label="Your name" value={name} onChangeText={setName} placeholder="Ayesha" /> : null}
          <Field
            label="Email"
            value={email}
            onChangeText={setEmail}
            placeholder="you@example.com"
            autoCapitalize="none"
            keyboardType="email-address"
            autoComplete="email"
          />
          <Field label="Password" value={password} onChangeText={setPassword} placeholder="At least 6 characters" secureTextEntry />

          {error ? <ErrorBox message={error} /> : null}
          {info ? (
            <View style={{ backgroundColor: colors.green, borderRadius: radius.md, padding: 14 }}>
              <T style={{ fontSize: 13.5, lineHeight: 20 }}>{info}</T>
            </View>
          ) : null}

          <Button label={mode === 'login' ? 'Log in' : 'Create account'} onPress={submit} loading={busy} />

          <Pressable onPress={() => setMode(mode === 'login' ? 'signup' : 'login')} style={{ alignItems: 'center', padding: 8 }}>
            <T style={{ color: colors.inkSoft }}>
              {mode === 'login' ? 'New here? ' : 'Already have an account? '}
              <T w="semibold">{mode === 'login' ? 'Create an account' : 'Log in'}</T>
            </T>
          </Pressable>

          {/* Privacy note at the bottom */}
          <View style={{ flex: 1 }} />
          <Pressable onPress={() => router.push('/privacy')} style={{ flexDirection: 'row', alignItems: 'center', gap: 8, paddingHorizontal: 4 }}>
            <Ionicons name="shield-checkmark" size={16} color={colors.fit} />
            <T style={{ flex: 1, fontSize: 12, color: colors.muted, lineHeight: 17 }}>
              {t('Your photos and data stay private and secure.')}{' '}
              <T w="semibold" style={{ fontSize: 12, color: colors.ink }}>
                Privacy policy
              </T>
            </T>
          </Pressable>
        </ScrollView>
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}
