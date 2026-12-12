import { Ionicons } from '@expo/vector-icons';
import { Image } from 'expo-image';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, KeyboardAvoidingView, Platform, Pressable, ScrollView, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Choice, Field, TopBar } from '../components/kit';
import { Button, ErrorBox, T } from '../components/ui';
import { myLocation, placeName, type Spot } from '../lib/location';
import { pickAndUpload } from '../lib/photo';
import { shopApi, STORE_TYPES } from '../lib/shopApi';
import { supabase } from '../lib/supabase';
import { colors, pastel, radius } from '../lib/theme';

type StoreType = (typeof STORE_TYPES)[number];
const time = /^([01]?\d|2[0-3]):[0-5]\d$/;

/** The store owner fills in their own store's details (first time, and later from My store → Edit). */
export default function SellerRegister() {
  const insets = useSafeAreaInsets();
  const [editing, setEditing] = useState(false);
  const [name, setName] = useState('');
  const [type, setType] = useState<StoreType>('Mart');
  const [phone, setPhone] = useState('');
  const [address, setAddress] = useState('');
  const [area, setArea] = useState('');
  const [city, setCity] = useState('Lahore');
  const [spot, setSpot] = useState<Spot | null>(null);
  const [opens, setOpens] = useState('09:00');
  const [closes, setCloses] = useState('23:00');
  const [fee, setFee] = useState('100');
  const [minOrder, setMinOrder] = useState('300');
  const [prep, setPrep] = useState('15');
  const [logo, setLogo] = useState<string | null>(null);
  const [busy, setBusy] = useState<'gps' | 'photo' | 'save' | null>(null);
  const [error, setError] = useState<string | null>(null);

  // Editing an existing store: fill in its details
  useEffect(() => {
    shopApi
      .myStore()
      .then((s) => {
        if (!s) return;
        setEditing(true);
        setName(s.name);
        setType(s.store_type as StoreType);
        setPhone(s.phone);
        setAddress(s.address);
        setArea(s.area);
        setCity(s.city);
        if (s.lat != null && s.lng != null) setSpot({ lat: s.lat, lng: s.lng });
        setOpens(s.opens ?? '09:00');
        setCloses(s.closes ?? '23:00');
        setFee(String(Math.round(s.delivery_fee)));
        setMinOrder(String(Math.round(s.min_order)));
        setPrep(String(s.prep_minutes));
        setLogo(s.logo_url);
      })
      .catch((e) => setError(e instanceof Error ? e.message : String(e)));
  }, []);

  async function locate() {
    setBusy('gps');
    const s = await myLocation(true);
    setBusy(null);
    if (!s) {
      Alert.alert('Location is off', 'Allow location for Expo Go in your phone settings, then try again.');
      return;
    }
    setSpot(s);
    const p = await placeName(s);
    if (!address.trim() && p.line) setAddress(p.line);
    if (!area.trim() && p.area) setArea(p.area);
    if (p.city) setCity(p.city);
  }

  async function save() {
    setError(null);
    if (!time.test(opens) || !time.test(closes)) {
      setError('Write opening hours like 09:00 and 23:00 (24-hour clock).');
      return;
    }
    setBusy('save');
    try {
      await shopApi.registerStore({
        name,
        store_type: type,
        phone,
        address,
        area,
        city,
        lat: spot?.lat,
        lng: spot?.lng,
        opens,
        closes,
        delivery_fee: fee,
        min_order: minOrder,
        prep_minutes: prep,
        logo_url: logo,
      });
      router.replace(editing ? '/seller/store' : '/seller/products');
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(null);
    }
  }

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.bg }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      {editing ? (
        <TopBar title="Edit my store" fallback="/seller/store" />
      ) : (
        <View style={{ paddingTop: insets.top + 16, paddingHorizontal: 20, gap: 4 }}>
          <T w="bold" style={{ fontSize: 28, letterSpacing: -0.6 }}>
            Add your store
          </T>
          <T style={{ color: colors.inkSoft }}>Customers nearby will see these details, your products and your prices.</T>
        </View>
      )}
      <ScrollView contentContainerStyle={{ padding: 20, gap: 16, paddingBottom: insets.bottom + 40 }} keyboardShouldPersistTaps="handled">
        <Pressable
          onPress={async () => {
            setBusy('photo');
            const url = await pickAndUpload();
            setBusy(null);
            if (url) setLogo(url);
          }}
          style={{ alignSelf: 'center', alignItems: 'center', gap: 6 }}
        >
          <View style={{ width: 96, height: 96, borderRadius: 48, backgroundColor: pastel.peach.bg, overflow: 'hidden', alignItems: 'center', justifyContent: 'center' }}>
            {logo ? <Image source={{ uri: logo }} style={{ width: 96, height: 96 }} /> : <Text style={{ fontSize: 40 }}>🏪</Text>}
          </View>
          <T w="semibold" style={{ fontSize: 13 }}>
            {busy === 'photo' ? 'Uploading…' : logo ? 'Change photo' : 'Add a photo (optional)'}
          </T>
        </Pressable>

        <Field label="Store name" value={name} onChangeText={setName} placeholder="Madina Mart" />
        <View style={{ gap: 8 }}>
          <T w="medium" style={{ fontSize: 13, color: colors.inkSoft }}>
            What kind of store?
          </T>
          <Choice options={STORE_TYPES} value={type} onChange={setType} />
        </View>
        <Field label="Store phone" value={phone} onChangeText={setPhone} placeholder="03xx xxxxxxx" keyboardType="phone-pad" />

        <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, padding: 16, gap: 14 }}>
          <Pressable onPress={locate} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
            <View style={{ width: 40, height: 40, borderRadius: 20, backgroundColor: spot ? colors.green : colors.ink, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name={spot ? 'checkmark' : 'locate'} size={20} color={spot ? colors.ink : '#fff'} />
            </View>
            <View style={{ flex: 1 }}>
              <T w="semibold">{busy === 'gps' ? 'Finding the store…' : spot ? 'Store location saved' : 'Use my location'}</T>
              <T style={{ fontSize: 12.5, color: colors.muted }}>Tap this while you are at the store, so nearby customers find you</T>
            </View>
          </Pressable>
          <Field label="Address" value={address} onChangeText={setAddress} placeholder="Shop 4, Main Market" />
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Field style={{ flex: 1 }} label="Area" value={area} onChangeText={setArea} placeholder="Gulberg" />
            <Field style={{ flex: 1 }} label="City" value={city} onChangeText={setCity} placeholder="Lahore" />
          </View>
        </View>

        <View style={{ flexDirection: 'row', gap: 10 }}>
          <Field style={{ flex: 1 }} label="Opens" value={opens} onChangeText={setOpens} placeholder="09:00" />
          <Field style={{ flex: 1 }} label="Closes" value={closes} onChangeText={setCloses} placeholder="23:00" />
        </View>
        <T style={{ fontSize: 12, color: colors.muted, marginTop: -8 }}>24-hour clock. Same time in both boxes = open 24 hours.</T>

        <View style={{ flexDirection: 'row', gap: 10 }}>
          <Field style={{ flex: 1 }} label="Delivery fee (Rs)" value={fee} onChangeText={setFee} keyboardType="number-pad" />
          <Field style={{ flex: 1 }} label="Minimum order (Rs)" value={minOrder} onChangeText={setMinOrder} keyboardType="number-pad" />
        </View>
        <Field label="Packing time (minutes)" value={prep} onChangeText={setPrep} keyboardType="number-pad" hint="Used to tell customers when the order will arrive." />

        {error ? <ErrorBox message={error} /> : null}
        <Button label={editing ? 'Save changes' : 'Open my store'} icon="storefront-outline" onPress={save} loading={busy === 'save'} />
        {!editing ? (
          <Pressable onPress={() => router.replace('/profile')} style={{ alignItems: 'center', padding: 6 }}>
            <T style={{ color: colors.muted }}>Not now</T>
          </Pressable>
        ) : null}
      </ScrollView>
    </KeyboardAvoidingView>
  );
}
