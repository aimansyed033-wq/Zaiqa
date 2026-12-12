import { useState } from 'react';
import { t } from './i18n';
import { Alert } from 'react-native';
import { lastLocation } from './location';
import { shopApi, type Cart } from './shopApi';
import { useData } from './useData';

/** The customer's cart, plus a safe way to change it (asks before replacing another store's cart). */
export function useCart() {
  const cart = useData<Cart | null>(() => shopApi.cart(lastLocation()));
  const [busy, setBusy] = useState<number | null>(null);

  const qtyOf = (productId: number) => cart.data?.items.find((i) => i.product_id === productId)?.qty ?? 0;

  async function set(productId: number, qty: number, replace = false): Promise<void> {
    setBusy(productId);
    try {
      await shopApi.setCart(productId, Math.max(0, qty), replace);
      await cart.reload();
    } catch (e) {
      const msg = e instanceof Error ? e.message : String(e);
      const other = msg.match(/OTHER_STORE:(.+)$/);
      if (other) {
        Alert.alert('Start a new cart?', t('Your cart has items from {store}. One order comes from one store. Remove them and add this item?', { store: other[1] }), [
          { text: 'Keep old cart', style: 'cancel' },
          { text: 'Start new cart', style: 'destructive', onPress: () => set(productId, qty, true) },
        ]);
      } else {
        Alert.alert('Could not update cart', msg);
      }
    } finally {
      setBusy(null);
    }
  }

  return { cart, qtyOf, set, busy };
}
