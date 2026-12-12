import * as Location from 'expo-location';

export type Spot = { lat: number; lng: number };

let last: Spot | null = null;

/** The phone's GPS position, or null if the user says no / GPS is off. Remembered for the session. */
export async function myLocation(fresh = false): Promise<Spot | null> {
  if (last && !fresh) return last;
  try {
    const perm = await Location.requestForegroundPermissionsAsync();
    if (perm.status !== 'granted') return last;
    const known = fresh ? null : await Location.getLastKnownPositionAsync();
    const pos = known ?? (await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced }));
    last = { lat: pos.coords.latitude, lng: pos.coords.longitude };
    return last;
  } catch {
    return last;
  }
}

export const lastLocation = () => last;

/** "Gulberg III, Lahore" style label for a point (best effort, may be empty). */
export async function placeName(spot: Spot): Promise<{ line: string; area: string; city: string }> {
  try {
    const [a] = await Location.reverseGeocodeAsync({ latitude: spot.lat, longitude: spot.lng });
    if (!a) return { line: '', area: '', city: '' };
    const area = a.district || a.subregion || a.street || '';
    const city = a.city || a.region || '';
    const line = [a.name !== a.street ? a.name : null, a.street, area !== a.street ? area : null, city].filter(Boolean).join(', ');
    return { line, area, city };
  } catch {
    return { line: '', area: '', city: '' };
  }
}

export const mapsLink = (lat?: number | null, lng?: number | null, text?: string) =>
  lat != null && lng != null
    ? `https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`
    : `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(text ?? '')}`;
