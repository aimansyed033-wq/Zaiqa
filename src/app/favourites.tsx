import { ScrollView, View } from 'react-native';
import { DishCard } from '../components/DishCard';
import { TopBar } from '../components/kit';
import { ErrorBox, Loading, T } from '../components/ui';
import { api } from '../lib/api';
import { colors } from '../lib/theme';
import { useData } from '../lib/useData';

/** Favourites (from Profile): every recipe the user tapped ♡ on, to open again without a new photo. */
export default function Favourites() {
  const favs = useData(() => api.listDishes(undefined, null, true));

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title="Favourites" fallback="/profile" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 6, paddingBottom: 60, gap: 14 }}>
        {favs.loading && !favs.data ? <Loading /> : null}
        {favs.error ? <ErrorBox message={favs.error} onRetry={favs.reload} /> : null}
        {(favs.data ?? []).map((d) => (
          <DishCard key={d.id} dish={d} onFavoriteChange={() => favs.reload()} />
        ))}
        {favs.data && favs.data.length === 0 ? (
          <T style={{ color: colors.muted, fontSize: 13 }}>Tap the ♡ on any recipe to keep it here.</T>
        ) : null}
      </ScrollView>
    </View>
  );
}
