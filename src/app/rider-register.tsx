import { router } from 'expo-router';
import { Image } from 'expo-image';
import { useEffect, useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Choice, Field, TopBar } from '../components/kit';
import { Button, ErrorBox, T } from '../components/ui';
import { pickAndUpload } from '../lib/photo';
import { shopApi, VEHICLES } from '../lib/shopApi';
import { supabase } from '../lib/supabase';
import { colors, pastel } from '../lib/theme';

type Vehicle = (typeof VEHICLES)[number];

/** The rider adds their own details (first time, and later from Profile → Edit). */
export default function RiderRegister() {
  const insets = useSafeAreaInsets();
  const [editing, setEditing] = useState(false);
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [vehicle, setVehicle] = useState<Vehicle>('Bike');
  const [plate, setPlate] = useState('');
  const [city, setCity] = useState('Lahore');
  const [photo, setPhoto] = useState<string | null>(null);
  const [uploading, setUploading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    shopApi
      .myRider()
      .then((r) => {
        if (!r) return;
        setEditing(true);
        setName(r.name);
        setPhone(r.phone);
        setVehicle(r.vehicle as Vehicle);
        setPlate(r.vehicle_no ?? '');
        setCity(r.city);
        setPhoto(r.photo_url ?? null);
      })
      .catch((e) => setError(e instanceof Error ? e.message : String(e)));
  }, []);

  async function save() {
    setError(null);
    if (!photo) {
      setError('Add your photo, so customers can see who is coming.');
      return;
    }
    setBusy(true);
    try {
      await shopApi.registerRider({ full_name: name, phone, vehicle, vehicle_no: plate, city, photo_url: photo });
      router.replace(editing ? '/rider/me' : '/rider');
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.bg }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      {editing ? (
        <TopBar title="Edit my details" fallback="/rider/me" />
      ) : (
        <View style={{ paddingTop: insets.top + 16, paddingHorizontal: 20, gap: 4 }}>
          <T w="bold" style={{ fontSize: 28, letterSpacing: -0.6 }}>
            Become a rider
          </T>
          <T style={{ color: colors.inkSoft }}>Stores and customers see your photo, name, phone and vehicle when you take their order.</T>
        </View>
      )}
      <ScrollView contentContainerStyle={{ padding: 20, gap: 16, paddingBottom: insets.bottom + 40 }} keyboardShouldPersistTaps="handled">
        {/* Profile photo */}
        <Pressable
          disabled={uploading}
          onPress={async () => {
            setUploading(true);
            try {
              const url = await pickAndUpload();
              if (url) setPhoto(url);
            } finally {
              setUploading(false);
            }
          }}
          style={{ alignItems: 'center', gap: 8 }}
        >
          <View style={{ width: 110, height: 110, borderRadius: 55, backgroundColor: pastel.blue.bg, overflow: 'hidden', alignItems: 'center', justifyContent: 'center', borderWidth: 3, borderColor: colors.card }}>
            {photo ? <Image source={{ uri: photo }} style={{ width: 110, height: 110 }} contentFit="cover" /> : <Text style={{ fontSize: 44 }}>🙂</Text>}
          </View>
          <T w="semibold" style={{ fontSize: 13.5 }}>
            {uploading ? 'Uploading…' : photo ? 'Change photo' : 'Add your photo'}
          </T>
          {!photo ? <T style={{ fontSize: 12, color: colors.muted, textAlign: 'center' }}>Customers see it when they choose a rider</T> : null}
        </Pressable>

        <Field label="Your name" value={name} onChangeText={setName} placeholder="Ahmed" />
        <Field label="Phone" value={phone} onChangeText={setPhone} placeholder="03xx xxxxxxx" keyboardType="phone-pad" />
        <View style={{ gap: 8 }}>
          <T w="medium" style={{ fontSize: 13, color: colors.inkSoft }}>
            Vehicle
          </T>
          <Choice options={VEHICLES} value={vehicle} onChange={setVehicle} color="blue" />
        </View>
        <Field label="Number plate (optional)" value={plate} onChangeText={setPlate} placeholder="LEC-1234" autoCapitalize="characters" />
        <Field label="City" value={city} onChangeText={setCity} placeholder="Lahore" />
        {error ? <ErrorBox message={error} /> : null}
        <Button label={editing ? 'Save changes' : 'Start delivering'} icon="bicycle-outline" onPress={save} loading={busy} />
        {!editing ? (
          <Pressable onPress={() => router.replace('/profile')} style={{ alignItems: 'center', padding: 6 }}>
            <T style={{ color: colors.muted }}>Not now</T>
          </Pressable>
        ) : null}
      </ScrollView>
    </KeyboardAvoidingView>
  );
}
