import AsyncStorage from '@react-native-async-storage/async-storage';
import { useSyncExternalStore } from 'react';
import { Appearance } from 'react-native';
import { applyColors } from './theme';

/** Appearance: Light, Dark, or the same as the phone. Saved on the phone. */
export type Look = 'light' | 'dark' | 'system';
export const LOOKS: { key: Look; label: string; icon: 'sunny-outline' | 'moon-outline' | 'phone-portrait-outline' }[] = [
  { key: 'light', label: 'Light', icon: 'sunny-outline' },
  { key: 'dark', label: 'Dark', icon: 'moon-outline' },
  { key: 'system', label: 'Same as phone', icon: 'phone-portrait-outline' },
];

const KEY = 'zaiqa.look';
let look: Look = 'light';
let dark = false;
const listeners = new Set<() => void>();

function refresh() {
  dark = look === 'dark' || (look === 'system' && Appearance.getColorScheme() === 'dark');
  applyColors(dark);
  listeners.forEach((l) => l());
}

export async function loadLook() {
  try {
    const saved = await AsyncStorage.getItem(KEY);
    if (saved === 'light' || saved === 'dark' || saved === 'system') look = saved;
  } catch {
    // keep light
  }
  refresh();
}

export async function setLook(next: Look) {
  look = next;
  refresh();
  await AsyncStorage.setItem(KEY, next).catch(() => {});
}

// "Phone" follows the phone's own dark mode while the app is open
Appearance.addChangeListener(() => {
  if (look === 'system') refresh();
});

function subscribe(fn: () => void) {
  listeners.add(fn);
  return () => {
    listeners.delete(fn);
  };
}

export const getLook = () => look;
export const isDark = () => dark;
/** The chosen option (light / dark / system). */
export const useLook = () => useSyncExternalStore(subscribe, getLook, getLook);
/** true while the dark colours are on; screens redraw when it changes. */
export const useDark = () => useSyncExternalStore(subscribe, isDark, isDark);
