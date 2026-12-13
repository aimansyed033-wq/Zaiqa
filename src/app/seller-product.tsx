import { Ionicons } from '@expo/vector-icons';
import { t } from '../lib/i18n';
import { Image } from 'expo-image';
import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useState } from 'react';
import { Alert, KeyboardAvoidingView, Platform, Pressable, ScrollView, Switch, View } from 'react-native';
import { Choice, Field, TopBar } from '../components/kit';
import { Button, ErrorBox, T } from '../components/ui';
import { pickAndUpload } from '../lib/photo';
import { shopApi } from '../lib/shopApi';
import { colors, radius } from '../lib/theme';

const UNITS = ['1 kg', '500 g', '250 g', '1 dozen', '1 litre', '1 packet', '1 piece', 'Other'] as const;
type Unit = (typeof UNITS)[number];

/** Store owner: add a new product, or edit / delete one (?id=). */
export default function SellerProduct() {
  const { id } = useLocalSearchParams<{ id?: string }>();
  const editing = !!id;
  const [name, setName] = useState('');
  const [unit, setUnit] = useState<Unit>('1 kg');
  const [otherUnit, setOtherUnit] = useState('');
  const [price, setPrice] = useState('');
  const [stock, setStock] = useState('20');
  const [available, setAvailable] = useState(true);
  const [image, setImage] = useState<string | null>(null);
  const [linked, setLinked] = useState<string | null>(null);
  const [busy, setBusy] = useState<'save' | 'photo' | 'delete' | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!id) return;
    shopApi
      .myProducts()
      .then((all) => {
        const p = all.find((x) => x.id === Number(id));
        if (!p) return;
        setName(p.name);
        if ((UNITS as readonly string[]).includes(p.unit)) setUnit(p.unit as Unit);
        else {
          setUnit('Other');
          setOtherUnit(p.unit);
        }
        setPrice(String(Math.round(p.price)));
        setStock(String(p.stock));
        setAvailable(p.is_available);
        setImage(p.image_url);
        setLinked(p.ingredient);
      })
      .catch((e) => setError(e instanceof Error ? e.message : String(e)));
  }, [id]);

  async function save() {
    setError(null);
    setBusy('save');
    try {
      await shopApi.saveProduct({ id: id ?? null, name, unit: unit === 'Other' ? otherUnit : unit, price, stock, is_available: available, image_url: image });
      router.back();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(null);
    }
  }

  function remove() {
    Alert.alert(t('Delete {name}?', { name }), 'Customers will not see it any more. Old orders keep their copy.', [
      { text: 'Keep', style: 'cancel' },
      {
        text: 'Delete',
        style: 'destructive',
        onPress: async () => {
          setBusy('delete');
          try {
            await shopApi.deleteProduct(Number(id));
            router.back();
          } catch (e) {
            setError(e instanceof Error ? e.message : String(e));
          } finally {
            setBusy(null);
          }
        },
      },
    ]);
  }

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.bg }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <TopBar title={editing ? 'Edit product' : 'Add a product'} fallback="/seller/products" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, gap: 16, paddingBottom: 60 }} keyboardShouldPersistTaps="handled">
        <Pressable
          onPress={async () => {
            setBusy('photo');
            const url = await pickAndUpload();
            setBusy(null);
            if (url) setImage(url);
          }}
          style={{ alignSelf: 'center', alignItems: 'center', gap: 6 }}
        >
          <View style={{ width: 90, height: 90, borderRadius: 24, backgroundColor: colors.card, overflow: 'hidden', alignItems: 'center', justifyContent: 'center' }}>
            {image ? <Image source={{ uri: image }} style={{ width: 90, height: 90 }} /> : <Ionicons name="camera-outline" size={30} color={colors.muted} />}
          </View>
          <T w="semibold" style={{ fontSize: 13 }}>
            {busy === 'photo' ? 'Uploading…' : image ? 'Change photo' : 'Photo (optional)'}
          </T>
        </Pressable>

        <Field label="Product name" value={name} onChangeText={setName} placeholder="Tomato" hint={linked ? t('Linked to “{name}”, so recipes that need it can find your store.', { name: linked }) : 'Use the common name (Tomato, Tamatar, Anday, Aata), so recipes and searches find it.'} />
        <View style={{ gap: 8 }}>
          <T w="medium" style={{ fontSize: 13, color: colors.inkSoft }}>
            Sold per
          </T>
          <Choice options={UNITS} value={unit} onChange={setUnit} color="green" />
          {unit === 'Other' ? <Field label="Unit" value={otherUnit} onChangeText={setOtherUnit} placeholder="e.g. 5 kg bag" /> : null}
        </View>
        <View style={{ flexDirection: 'row', gap: 10 }}>
          <Field style={{ flex: 1 }} label="Price (Rs)" value={price} onChangeText={setPrice} keyboardType="number-pad" placeholder="180" />
          <Field style={{ flex: 1 }} label="In stock" value={stock} onChangeText={setStock} keyboardType="number-pad" placeholder="20" />
        </View>
        <View style={{ backgroundColor: colors.card, borderRadius: radius.md, padding: 16, flexDirection: 'row', alignItems: 'center' }}>
          <View style={{ flex: 1 }}>
            <T w="semibold">Available for sale</T>
            <T style={{ fontSize: 12.5, color: colors.muted }}>Turn off to hide it for a while</T>
          </View>
          <Switch value={available} onValueChange={setAvailable} trackColor={{ true: colors.greenDeep, false: colors.line }} thumbColor="#fff" />
        </View>

        {error ? <ErrorBox message={error} /> : null}
        <Button label={editing ? 'Save changes' : 'Add product'} icon="checkmark" onPress={save} loading={busy === 'save'} />
        {editing ? <Button label="Delete product" dark={false} icon="trash-outline" onPress={remove} loading={busy === 'delete'} /> : null}
      </ScrollView>
    </KeyboardAvoidingView>
  );
}
