import { Ionicons } from '@expo/vector-icons';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Pressable, View } from 'react-native';
import { api, type DishListItem, type Match } from '../lib/api';
import { colors, pastel, radius } from '../lib/theme';
import { HealthBadge, Plate, T } from './ui';

/** Big pastel recipe card: name on the left, plate on the right, heart in the corner. */
export function DishCard({ dish, onFavoriteChange }: { dish: DishListItem; onFavoriteChange?: (fav: boolean) => void }) {
  const [liked, setLiked] = useState(dish.is_favorite);
  useEffect(() => setLiked(dish.is_favorite), [dish.is_favorite]);
  const p = pastel[dish.color] ?? pastel.peach;
  const words = dish.name.split(' ');
  const title = words.length > 1 ? words[0] + '\n' + words.slice(1).join(' ') : dish.name;

  async function toggle() {
    setLiked((v) => !v);
    try {
      const fav = await api.toggleFavorite(dish.id);
      setLiked(fav);
      onFavoriteChange?.(fav);
    } catch {
      setLiked((v) => !v);
    }
  }

  return (
    <Pressable
      onPress={() => router.push(`/recipe/${dish.id}`)}
      style={({ pressed }) => ({
        backgroundColor: p.bg,
        borderRadius: radius.lg,
        height: 168,
        overflow: 'hidden',
        flexDirection: 'row',
        transform: [{ scale: pressed ? 0.98 : 1 }],
      })}
    >
      <View style={{ flex: 1, padding: 18, paddingRight: 120, justifyContent: 'space-between', zIndex: 2 }}>
        <View style={{ gap: 6 }}>
          <View style={{ flexDirection: 'row', gap: 6, alignItems: 'center' }}>
            <HealthBadge health={dish.health} small />
            <T style={{ fontSize: 11, color: colors.inkSoft }}>{dish.kcal} kcal</T>
          </View>
          <T w="semibold" numberOfLines={2} adjustsFontSizeToFit style={{ fontSize: 25, lineHeight: 29, letterSpacing: -0.6 }}>
            {title}
          </T>
        </View>
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            gap: 8,
            backgroundColor: colors.card,
            alignSelf: 'flex-start',
            paddingHorizontal: 14,
            paddingVertical: 9,
            borderRadius: radius.pill,
          }}
        >
          <T w="medium" style={{ fontSize: 12 }}>
            See recipe
          </T>
          <Ionicons name="arrow-forward" size={14} color={colors.ink} />
        </View>
      </View>

      <View style={{ position: 'absolute', right: -26, top: 22 }}>
        <Plate emoji={dish.emoji} uri={dish.image_url} size={150} />
      </View>

      <Pressable
        onPress={toggle}
        hitSlop={8}
        style={{
          position: 'absolute',
          right: 12,
          top: 12,
          width: 36,
          height: 36,
          borderRadius: 18,
          backgroundColor: colors.glass,
          alignItems: 'center',
          justifyContent: 'center',
          zIndex: 3,
        }}
      >
        <Ionicons name={liked ? 'heart' : 'heart-outline'} size={18} color={liked ? colors.avoid : colors.ink} />
      </Pressable>
    </Pressable>
  );
}

/** Compact row for scan results: shows what is missing. */
export function MatchCard({ m, have }: { m: Match; have: number[] }) {
  const p = pastel[m.color] ?? pastel.peach;
  return (
    <Pressable
      onPress={() => router.push({ pathname: '/recipe/[id]', params: { id: String(m.dish_id), have: have.join(',') } })}
      style={({ pressed }) => ({
        flexDirection: 'row',
        alignItems: 'center',
        gap: 14,
        backgroundColor: p.bg,
        borderRadius: radius.md,
        padding: 12,
        opacity: pressed ? 0.85 : 1,
      })}
    >
      <Plate emoji={m.emoji} uri={m.image_url} size={64} />
      <View style={{ flex: 1, gap: 4 }}>
        <T w="semibold" style={{ fontSize: 16 }}>
          {m.dish_name}
        </T>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <HealthBadge health={m.health} small />
          <T style={{ fontSize: 12, color: colors.inkSoft }}>
            {m.kcal} kcal · {m.minutes} min
          </T>
        </View>
        {m.missing_count > 0 ? (
          <T style={{ fontSize: 12.5, color: colors.inkSoft }} numberOfLines={2}>
            <T w="semibold" style={{ fontSize: 12.5 }}>
              Add:{' '}
            </T>
            {m.missing.join(', ')}
          </T>
        ) : (
          <T w="medium" style={{ fontSize: 12.5, color: colors.fit }}>
            You have everything ✓
          </T>
        )}
      </View>
      <Ionicons name="chevron-forward" size={18} color={colors.inkSoft} />
    </Pressable>
  );
}
