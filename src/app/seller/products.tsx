import { Ionicons } from '@expo/vector-icons';
import { t } from '../../lib/i18n';
import { Image } from 'expo-image';
import { router } from 'expo-router';
import { useState } from 'react';
import { Alert, Pressable, ScrollView, Switch, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Empty } from '../../components/kit';
import { Button, ErrorBox, Loading, T } from '../../components/ui';
import { rs, shopApi, type MyProduct } from '../../lib/shopApi';
import { colors, font, radius } from '../../lib/theme';
import { useData } from '../../lib/useData';

/** Store owner: everything the store sells, with price, stock and an on/off switch. */
export default function SellerProducts() {
  const products = useData(() => shopApi.myProducts());
  const [search, setSearch] = useState('');

  async function toggle(p: MyProduct, on: boolean) {
    products.setData((products.data ?? []).map((x) => (x.id === p.id ? { ...x, is_available: on } : x)));
    try {
      await shopApi.saveProduct({ ...p, is_available: on });
    } catch (e) {
      Alert.alert('Could not change', e instanceof Error ? e.message : String(e));
      products.reload();
    }
  }

  const list = (products.data ?? []).filter((p) => p.name.toLowerCase().includes(search.trim().toLowerCase()));

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: colors.bg }} edges={['top']}>
      <ScrollView contentContainerStyle={{ padding: 20, paddingBottom: 140, gap: 14 }} keyboardShouldPersistTaps="handled">
        <View style={{ flexDirection: 'row', alignItems: 'center' }}>
          <T w="semibold" style={{ fontSize: 28, letterSpacing: -0.6, flex: 1 }}>
            Products
          </T>
          <T style={{ color: colors.muted }}>{products.data?.length ?? 0} items</T>
        </View>
        <Button label="Add a product" icon="add-circle-outline" onPress={() => router.push('/seller-product')} />

        {(products.data?.length ?? 0) > 5 ? (
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: colors.card, borderRadius: radius.pill, paddingHorizontal: 18, height: 48 }}>
            <Ionicons name="search" size={18} color={colors.muted} />
            <TextInput value={search} onChangeText={setSearch} placeholder={t('Find a product')} placeholderTextColor={colors.muted} style={{ flex: 1, fontFamily: font.regular, fontSize: 15, color: colors.ink }} />
          </View>
        ) : null}

        {products.error ? <ErrorBox message={products.error} onRetry={products.reload} /> : null}
        {!products.data && products.loading ? <Loading /> : null}
        {products.data?.length === 0 ? (
          <Empty icon="cube-outline" title="No products yet" line="Add what you sell, with your own price. Use common names like Tomato, Anday, Aata, so recipes and searches find them." />
        ) : null}

        {list.length ? (
          <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
            {list.map((p, i) => (
              <Pressable key={p.id} onPress={() => router.push({ pathname: '/seller-product', params: { id: String(p.id) } })} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14, borderTopWidth: i ? 1 : 0, borderColor: colors.line }}>
                <View style={{ width: 46, height: 46, borderRadius: 14, backgroundColor: colors.bg, overflow: 'hidden', alignItems: 'center', justifyContent: 'center' }}>
                  {p.image_url ? <Image source={{ uri: p.image_url }} style={{ width: 46, height: 46 }} /> : <Ionicons name="leaf-outline" size={20} color={colors.muted} />}
                </View>
                <View style={{ flex: 1, opacity: p.is_available ? 1 : 0.5 }}>
                  <T w="semibold">
                    {p.name} <T style={{ fontSize: 12.5, color: colors.muted }}>· {p.unit}</T>
                  </T>
                  <T style={{ fontSize: 12.5, color: p.stock === 0 ? colors.avoid : colors.muted }}>
                    {rs(p.price) + (p.old_price != null ? t(' (was {price})', { price: rs(p.old_price) }) : '') + ' · ' + (p.stock === 0 ? t('out of stock') : t('{n} in stock', { n: p.stock }))}
                  </T>
                </View>
                <Switch value={p.is_available} onValueChange={(v) => toggle(p, v)} trackColor={{ true: colors.greenDeep, false: colors.line }} thumbColor="#fff" />
              </Pressable>
            ))}
          </View>
        ) : null}
      </ScrollView>
    </SafeAreaView>
  );
}
