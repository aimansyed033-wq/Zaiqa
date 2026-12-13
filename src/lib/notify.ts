import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Notifications from 'expo-notifications';
import { router } from 'expo-router';
import { useEffect, useRef, useSyncExternalStore } from 'react';
import { AppState, Platform } from 'react-native';
import { t } from './i18n';
import { shopApi, statusLabel, type OrderStatus } from './shopApi';

/**
 * Notifications (Profile → Notifications). Both are phone notifications made by the app itself:
 * - Order updates: while Zaiqa is open, a notification when an order's status changes.
 * - Meal reminders: every day at 1:30 pm and 8:30 pm, "log what you ate".
 */
export type NotifyPrefs = { orders: boolean; meals: boolean };

const KEY = 'zaiqa.notify';
const MEAL_IDS = ['zaiqa-lunch', 'zaiqa-dinner'];
export const notifySupported = Platform.OS !== 'web';

let prefs: NotifyPrefs = { orders: true, meals: false };
const listeners = new Set<() => void>();

if (notifySupported) {
  Notifications.setNotificationHandler({
    handleNotification: async () => ({ shouldShowBanner: true, shouldShowList: true, shouldPlaySound: true, shouldSetBadge: false }),
  });
}

export async function loadNotify() {
  try {
    const saved = JSON.parse((await AsyncStorage.getItem(KEY)) ?? 'null');
    if (saved && typeof saved === 'object') prefs = { ...prefs, ...saved };
  } catch {
    // keep defaults
  }
  listeners.forEach((l) => l());
}

/** Asks the phone for permission. false = the user said no. */
async function allowed() {
  if (!notifySupported) return false;
  if (Platform.OS === 'android') {
    await Notifications.setNotificationChannelAsync('default', { name: 'Zaiqa', importance: Notifications.AndroidImportance.HIGH });
  }
  const now = await Notifications.getPermissionsAsync();
  if (now.granted) return true;
  return (await Notifications.requestPermissionsAsync()).granted;
}

async function scheduleMeals(on: boolean) {
  if (!notifySupported) return;
  for (const id of MEAL_IDS) await Notifications.cancelScheduledNotificationAsync(id).catch(() => {});
  if (!on) return;
  const meals: [string, number, number, string][] = [
    [MEAL_IDS[0], 13, 30, 'Lunch done? Log what you ate in Zaiqa 🍛'],
    [MEAL_IDS[1], 20, 30, 'Dinner time! Log your meal to stay on your diet plan 🥗'],
  ];
  for (const [identifier, hour, minute, body] of meals) {
    await Notifications.scheduleNotificationAsync({
      identifier,
      content: { title: 'Zaiqa', body: t(body) },
      trigger: { type: Notifications.SchedulableTriggerInputTypes.DAILY, hour, minute },
    });
  }
}

/** Turns one switch on or off. Returns false if the phone did not allow notifications. */
export async function setNotify(key: keyof NotifyPrefs, on: boolean) {
  if (on && !(await allowed())) return false;
  prefs = { ...prefs, [key]: on };
  listeners.forEach((l) => l());
  await AsyncStorage.setItem(KEY, JSON.stringify(prefs)).catch(() => {});
  if (key === 'meals') await scheduleMeals(on);
  return true;
}

function subscribe(fn: () => void) {
  listeners.add(fn);
  return () => {
    listeners.delete(fn);
  };
}
const getPrefs = () => prefs;
export const useNotify = () => useSyncExternalStore(subscribe, getPrefs, getPrefs);

/**
 * Customer side: checks my orders every 20 seconds while the app is open and
 * shows a notification when one moves (packed, rider on the way, delivered…).
 */
export function useOrderAlerts() {
  const { orders } = useNotify();
  const seen = useRef(new Map<number, OrderStatus>());

  useEffect(() => {
    if (!notifySupported || !orders) return;
    let stop = false;
    async function check() {
      if (AppState.currentState !== 'active') return;
      try {
        const list = await shopApi.myOrders();
        for (const o of list) {
          const before = seen.current.get(o.id);
          seen.current.set(o.id, o.status);
          if (before && before !== o.status && !stop) {
            await Notifications.scheduleNotificationAsync({
              content: {
                title: t('Order #{id} · {store}', { id: o.id, store: o.store_name }),
                body: t(statusLabel(o.status)),
                data: { order: o.id },
              },
              trigger: null,
            });
          }
        }
      } catch {
        // offline or the shop SQL is missing: try again next time
      }
    }
    check();
    const timer = setInterval(check, 20000);
    // Tapping the notification opens that order
    const tap = Notifications.addNotificationResponseReceivedListener((r) => {
      const data = r.notification.request.content.data;
      if (data?.store) return; // a store alert: the store side opens it
      if (typeof data?.order === 'number') router.push(`/order/${data.order}`);
    });
    return () => {
      stop = true;
      clearInterval(timer);
      tap.remove();
    };
  }, [orders]);
}

/**
 * Store side (from the second design): while the store app is open, checks the store's orders
 * every 20 seconds and shows a notification for each new order. Uses the same "Order updates" switch.
 */
export function useStoreOrderAlerts(hasStore: boolean) {
  const { orders } = useNotify();
  const seen = useRef<Set<number> | null>(null);

  useEffect(() => {
    if (!notifySupported || !orders || !hasStore) return;
    let stop = false;
    async function check() {
      if (AppState.currentState !== 'active') return;
      try {
        const list = await shopApi.shopOrders();
        const first = seen.current === null;
        if (first) seen.current = new Set();
        for (const o of list) {
          if (seen.current!.has(o.id)) continue;
          seen.current!.add(o.id);
          // The first check only learns the orders already there; later ones are new
          if (!first && o.status === 'placed' && !stop) {
            const n = o.items.reduce((sum, i) => sum + i.qty, 0);
            await Notifications.scheduleNotificationAsync({
              content: {
                title: t('New order #{id}', { id: o.id }),
                body: t('{name} · {n} items · Rs {total}', { name: o.customer, n, total: o.total }),
                data: { order: o.id, store: true },
              },
              trigger: null,
            });
          }
        }
      } catch {
        // offline: try again next time
      }
    }
    allowed().then((ok) => {
      if (ok && !stop) check();
    });
    const timer = setInterval(check, 20000);
    // Tapping a store alert opens that order
    const tap = Notifications.addNotificationResponseReceivedListener((r) => {
      const data = r.notification.request.content.data;
      if (data?.store && typeof data.order === 'number') router.push(`/order/${data.order}`);
    });
    return () => {
      stop = true;
      clearInterval(timer);
      tap.remove();
    };
  }, [orders, hasStore]);
}
