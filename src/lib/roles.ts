import type { Ionicons } from '@expo/vector-icons';
import type { PastelName } from './theme';

/** Each account belongs to ONE side of Zaiqa, chosen at sign-up. */
export type Role = 'customer' | 'shop' | 'rider';

export const roleMeta: Record<Role, { title: string; line: string; icon: keyof typeof Ionicons.glyphMap; emoji: string; color: PastelName; home: '/' | '/seller' | '/rider' }> = {
  customer: {
    title: 'Cook & eat healthy',
    line: 'Snap food, get recipes, track calories, buy ingredients',
    icon: 'restaurant-outline',
    emoji: '🍳',
    color: 'green',
    home: '/',
  },
  shop: {
    title: 'I own a store',
    line: 'Add your mart, your products and prices, get orders',
    icon: 'storefront-outline',
    emoji: '🏪',
    color: 'peach',
    home: '/seller',
  },
  rider: {
    title: 'I deliver orders',
    line: 'Pick up packed orders and deliver them, earn per trip',
    icon: 'bicycle-outline',
    emoji: '🛵',
    color: 'blue',
    home: '/rider',
  },
};

export const isRole = (v: unknown): v is Role => v === 'customer' || v === 'shop' || v === 'rider';
