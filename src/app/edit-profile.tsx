import { Ionicons } from '@expo/vector-icons';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, Pressable, ScrollView, View } from 'react-native';
import { Field, TopBar } from '../components/kit';
import { Button, ErrorBox, Loading, T } from '../components/ui';
import { api } from '../lib/api';
import { myLocation, placeName } from '../lib/location';
import { supabase } from '../lib/supabase';
import { colors, radius } from '../lib/theme';
import { useData } from '../lib/useData';

/** Customer: name, phone, email and home address / location. */
export default function EditProfile() {
  const acc = useData(() => api.account());
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [email, setEmail] = useState('');
  const [address, setAddress] = useState('');
  const [spot, setSpot] = useState<{ lat: number; lng: number } | null>(null);
  const [locating, setLocating] = useState(false);
  const [saving, setSaving] = useState(false);
  const [filled, setFilled] = useState(false);

  useEffect(() => {
    if (acc.data && !filled) {
      setName(acc.data.full_name ?? '');
      setPhone(acc.data.phone ?? '');
      setEmail(acc.data.email ?? '');
      setAddress(acc.data.address ?? '');
      setSpot(acc.data.lat != null && acc.data.lng != null ? { lat: acc.data.lat, lng: acc.data.lng } : null);
      setFilled(true);
    }
  }, [acc.data, filled]);

  async function useLocation() {
    setLocating(true);
    const s = await myLocation(true);
    if (!s) {
      setLocating(false);
      Alert.alert('Location is off', 'Allow location for Expo Go in your phone settings, or type your address.');
      return;
    }
    setSpot(s);
    const p = await placeName(s);
    if (p.line && !address.trim()) setAddress(p.line);
    setLocating(false);
  }

  async function save() {
    if (name.trim().length < 2) return Alert.alert('Could not save', 'Enter your name');
    setSaving(true);
    try {
      await api.saveAccount({ name, phone, address, lat: spot?.lat ?? null, lng: spot?.lng ?? null });
      const newEmail = email.trim().toLowerCase();
      let note = 'Your profile is updated.';
      if (newEmail && newEmail !== (acc.data?.email ?? '').toLowerCase()) {
        const { data, error } = await supabase.auth.updateUser({ email: newEmail });
        if (error) throw error;
        note = data.user?.email?.toLowerCase() === newEmail ? 'Your profile and email are updated.' : 'Profile saved. Open the link sent to your new email to change it.';
      }
      Alert.alert('Saved', note);
      router.back();
    } catch (e) {
      Alert.alert('Could not save', e instanceof Error ? e.message : String(e));
    } finally {
      setSaving(false);
    }
  }

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title="Edit profile" fallback="/profile" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, paddingBottom: 60, gap: 18 }} keyboardShouldPersistTaps="handled">
        {acc.error ? <ErrorBox message={acc.error} onRetry={acc.reload} /> : null}
        {!acc.data && acc.loading ? <Loading /> : null}

        <Field label="Your name" value={name} onChangeText={setName} placeholder="Ayesha" />
        <Field label="Phone" value={phone} onChangeText={setPhone} placeholder="03xx xxxxxxx" keyboardType="phone-pad" />
        <Field label="Email" value={email} onChangeText={setEmail} placeholder="you@example.com" keyboardType="email-address" autoCapitalize="none" />
        <Field label="Address" value={address} onChangeText={setAddress} placeholder="House 12, Street 4, Gulberg" multiline />

        <Pressable
          onPress={useLocation}
          style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: spot ? colors.green : colors.card, borderRadius: radius.md, padding: 14 }}
        >
          <Ionicons name={spot ? 'checkmark-circle' : 'locate'} size={22} color={colors.ink} />
          <View style={{ flex: 1 }}>
            <T w="semibold">{locating ? 'Finding you…' : spot ? 'Location saved' : 'Use my location'}</T>
            <T style={{ fontSize: 12.5, color: colors.inkSoft }}>Stores near you and riders use this.</T>
          </View>
        </Pressable>

        <Button label="Save changes" icon="save-outline" onPress={save} loading={saving} disabled={!acc.data} />
      </ScrollView>
    </View>
  );
}
