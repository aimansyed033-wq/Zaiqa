import { Ionicons } from '@expo/vector-icons';
import type { BottomTabBarProps } from 'expo-router/js-tabs';
import { Pressable, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { colors, radius, shadow } from '../lib/theme';
import { T } from './ui';

export type TabMeta = Record<string, { label: string; icon: keyof typeof Ionicons.glyphMap }>;

const customerMeta: TabMeta = {
  index: { label: 'Home', icon: 'home-outline' },
  report: { label: 'Report', icon: 'pie-chart-outline' },
  scan: { label: 'Scan', icon: 'scan-outline' },
  shop: { label: 'Shop', icon: 'basket-outline' },
  profile: { label: 'Profile', icon: 'person-outline' },
};

/** Floating white bar; the active tab becomes a black pill with icon + label. */
export function TabBar({ state, navigateToTab, meta = customerMeta }: BottomTabBarProps & { meta?: TabMeta }) {
  const insets = useSafeAreaInsets();
  // five tabs: slightly smaller buttons so they fit on small phones
  const compact = state.routes.length > 4;
  return (
    <View
      style={{
        position: 'absolute',
        left: 16,
        right: 16,
        bottom: Math.max(insets.bottom, 12),
        flexDirection: 'row',
        alignItems: 'center',
        justifyContent: 'space-between',
        backgroundColor: colors.tabBar,
        borderRadius: radius.pill,
        padding: 8,
        ...shadow,
        shadowOpacity: 0.12,
      }}
    >
      {state.routes.map((route, i) => {
        const focused = state.index === i;
        const m = meta[route.name] ?? { label: route.name, icon: 'ellipse-outline' };
        return (
          <Pressable
            key={route.key}
            onPress={() => {
              if (!focused) navigateToTab(route.key);
            }}
            style={{
              height: compact ? 50 : 54,
              minWidth: compact ? 48 : 54,
              paddingHorizontal: focused ? (compact ? 16 : 22) : 0,
              borderRadius: radius.pill,
              backgroundColor: focused ? colors.solid : colors.soft,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 8,
            }}
          >
            <Ionicons name={m.icon} size={21} color={focused ? '#fff' : colors.ink} />
            {focused ? (
              <T w="medium" style={{ color: '#fff', fontSize: 14 }}>
                {m.label}
              </T>
            ) : null}
          </Pressable>
        );
      })}
    </View>
  );
}
