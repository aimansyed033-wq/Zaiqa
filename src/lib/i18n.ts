import AsyncStorage from '@react-native-async-storage/async-storage';
import { useSyncExternalStore } from 'react';
import { Alert } from 'react-native';
import { ur } from './ur';

/**
 * Two languages: English (the text written in the code) and Urdu.
 * t('Some text') gives the Urdu version when Urdu is on, otherwise the same text.
 * Use {name} for values: t('{n} items', { n: 3 }).
 */
export type Lang = 'en' | 'ur';
export const LANGS: { key: Lang; label: string; native: string }[] = [
  { key: 'en', label: 'English', native: 'English' },
  { key: 'ur', label: 'Urdu', native: 'اردو' },
];

const KEY = 'zaiqa.lang';
let current: Lang = 'en';
const listeners = new Set<() => void>();

export function t(text: string, vars?: Record<string, string | number | null | undefined>): string {
  let s = current === 'ur' ? (ur[text] ?? ur[text.trim()] ?? text) : text;
  if (vars) for (const [k, v] of Object.entries(vars)) s = s.split(`{${k}}`).join(v == null ? '' : String(v));
  return s;
}

export const getLang = () => current;
export const isUrdu = () => current === 'ur';

export async function loadLang() {
  try {
    const saved = await AsyncStorage.getItem(KEY);
    if (saved === 'ur' || saved === 'en') current = saved;
  } catch {
    // keep English
  }
  listeners.forEach((l) => l());
}

export async function setLang(lang: Lang) {
  current = lang;
  listeners.forEach((l) => l());
  await AsyncStorage.setItem(KEY, lang).catch(() => {});
}

function subscribe(fn: () => void) {
  listeners.add(fn);
  return () => {
    listeners.delete(fn);
  };
}

/** The current language; the component re-renders when it changes. */
export function useLang() {
  return useSyncExternalStore(subscribe, getLang, getLang);
}

// Pop-ups: translate the title, the message and the button texts too
const alert = Alert.alert.bind(Alert);
Alert.alert = (title, message, buttons, options) =>
  alert(t(title ?? ""), message ? t(message) : undefined, buttons?.map((b) => (b.text ? { ...b, text: t(b.text) } : b)), options);
