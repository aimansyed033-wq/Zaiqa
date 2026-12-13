import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Pressable, ScrollView, Text, View } from 'react-native';
import { Empty, TopBar } from '../components/kit';
import { Button, ErrorBox, Loading, T } from '../components/ui';
import { t } from '../lib/i18n';
import { rs, shopApi, type HistoryOrder } from '../lib/shopApi';
import { colors, pastel, PastelName, radius } from '../lib/theme';
import { useData } from '../lib/useData';

type Filter = 'all' | 'delivered' | 'rejected' | 'cancelled';
const FILTERS: { key: Filter; label: string }[] = [
  { key: 'all', label: 'All' },
  { key: 'delivered', label: 'Delivered' },
  { key: 'rejected', label: 'Rejected' },
  { key: 'cancelled', label: 'Cancelled' },
];
const look: Record<HistoryOrder['status'], { emoji: string; color: PastelName; label: string }> = {
  delivered: { emoji: '✅', color: 'green', label: 'Delivered' },
  rejected: { emoji: '✖️', color: 'pink', label: 'Rejected' },
  cancelled: { emoji: '↩️', color: 'yellow', label: 'Cancelled' },
};

// Day key in the phone's own time, e.g. 2026-12-10
const dayKey = (iso: string) => {
  const d = new Date(iso);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};
function dayTitle(key: string) {
  const today = dayKey(new Date().toISOString());
  const y = new Date();
  y.setDate(y.getDate() - 1);
  if (key === today) return t('Today');
  if (key === dayKey(y.toISOString())) return t('Yesterday');
  const [yy, mm, dd] = key.split('-').map(Number);
  return new Date(yy, mm - 1, dd).toLocaleDateString([], { weekday: 'short', day: 'numeric', month: 'short' });
}

/** Store owner: every finished order, grouped by day, with each day's sales. */
export default function SellerHistory() {
  const [filter, setFilter] = useState<Filter>('all');
  const [list, setList] = useState<HistoryOrder[]>([]);
  const [more, setMore] = useState(false);
  const [busy, setBusy] = useState(false);
  const first = useData(() => shopApi.shopHistory(filter === 'all' ? null : filter, null), [filter]);
  const days = useData(() => shopApi.shopDays(30));

  // A new first page replaces the list
  useEffect(() => {
    if (first.data) {
      setList(first.data);
      setMore(first.data.length === 40);
    }
  }, [first.data]);

  async function loadOlder() {
    const last = list[list.length - 1];
    if (!last) return;
    setBusy(true);
    try {
      const older = await shopApi.shopHistory(filter === 'all' ? null : filter, last.created_at);
      setList((l) => [...l, ...older]);
      setMore(older.length === 40);
    } finally {
      setBusy(false);
    }
  }

  // Totals for the last 30 days
  const d = days.data ?? [];
  const sold = d.reduce((n, x) => n + Number(x.sales), 0);
  const delivered = d.reduce((n, x) => n + x.delivered, 0);
  const lost = d.reduce((n, x) => n + x.rejected + x.cancelled, 0);
  const byDay = new Map(d.map((x) => [x.day.slice(0, 10), x]));

  // Group the loaded orders by day
  const groups: [string, HistoryOrder[]][] = [];
  for (const o of list) {
    const k = dayKey(o.created_at);
    const g = groups[groups.length - 1];
    if (g && g[0] === k) g[1].push(o);
    else groups.push([k, [o]]);
  }

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <TopBar title={t('Order history')} fallback="/seller/store" />
      <ScrollView contentContainerStyle={{ padding: 20, paddingTop: 4, gap: 16, paddingBottom: 60 }}>
        {/* Last 30 days */}
        <View style={{ backgroundColor: colors.solid, borderRadius: radius.lg, padding: 18, gap: 14 }}>
          <T style={{ color: colors.onSolidSoft, fontSize: 13 }}>Last 30 days</T>
          <View style={{ flexDirection: 'row' }}>
            <Big value={rs(sold)} label="Sold" />
            <Big value={String(delivered)} label="Delivered orders" />
            <Big value={String(lost)} label="Rejected / cancelled" />
          </View>
        </View>

        {/* Filter */}
        <View style={{ flexDirection: 'row', backgroundColor: colors.card, borderRadius: radius.pill, padding: 4 }}>
          {FILTERS.map((f) => {
            const on = f.key === filter;
            return (
              <Pressable key={f.key} onPress={() => setFilter(f.key)} style={{ flex: 1, height: 38, borderRadius: radius.pill, backgroundColor: on ? colors.solid : 'transparent', alignItems: 'center', justifyContent: 'center' }}>
                <T w="semibold" style={{ fontSize: 12.5, color: on ? '#fff' : colors.ink }}>
                  {f.label}
                </T>
              </Pressable>
            );
          })}
        </View>

        {first.error ? <ErrorBox message={first.error} onRetry={first.reload} /> : null}
        {!first.data && first.loading ? <Loading /> : null}
        {first.data && list.length === 0 ? <Empty icon="time-outline" title="No orders here yet" /> : null}

        {groups.map(([k, orders]) => {
          const day = byDay.get(k);
          return (
            <View key={k} style={{ gap: 8 }}>
              <View style={{ flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'space-between', paddingHorizontal: 4 }}>
                <T w="semibold" style={{ fontSize: 17 }}>
                  {dayTitle(k)}
                </T>
                {day ? (
                  <T style={{ fontSize: 12.5, color: colors.inkSoft }}>
                    {t('{n} orders · {sales} sold', { n: day.orders, sales: rs(day.sales) })}
                  </T>
                ) : null}
              </View>
              <View style={{ backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' }}>
                {orders.map((o, i) => {
                  const l = look[o.status];
                  return (
                    <Pressable key={o.id} onPress={() => router.push(`/order/${o.id}`)} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14, borderTopWidth: i ? 1 : 0, borderColor: colors.line }}>
                      <View style={{ width: 42, height: 42, borderRadius: 21, backgroundColor: pastel[l.color].bg, alignItems: 'center', justifyContent: 'center' }}>
                        <Text style={{ fontSize: 17 }}>{l.emoji}</Text>
                      </View>
                      <View style={{ flex: 1, gap: 1 }}>
                        <T w="semibold" numberOfLines={1}>
                          {`#${o.id} · ${o.customer}`}
                        </T>
                        <T style={{ fontSize: 12.5, color: colors.muted }} numberOfLines={1}>
                          {new Date(o.created_at).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' }) + ' · ' + t('{n} items', { n: o.items }) + (o.stars ? ' · ' + '★'.repeat(o.stars) : '')}
                        </T>
                        {o.comment ? (
                          <T style={{ fontSize: 12.5, color: colors.inkSoft, fontStyle: 'italic' }} numberOfLines={1}>
                            “{o.comment}”
                          </T>
                        ) : null}
                      </View>
                      <View style={{ alignItems: 'flex-end' }}>
                        <T w="bold" style={{ color: o.status === 'delivered' ? colors.ink : colors.muted, textDecorationLine: o.status === 'delivered' ? 'none' : 'line-through' }}>
                          {rs(o.subtotal)}
                        </T>
                        <T style={{ fontSize: 11.5, color: colors.muted }}>{l.label}</T>
                      </View>
                    </Pressable>
                  );
                })}
              </View>
            </View>
          );
        })}

        {more ? <Button label="Load older orders" dark={false} icon="chevron-down" loading={busy} onPress={loadOlder} /> : null}
      </ScrollView>
    </View>
  );
}

function Big({ value, label }: { value: string; label: string }) {
  return (
    <View style={{ flex: 1, gap: 2 }}>
      <T w="bold" style={{ color: '#fff', fontSize: 20, letterSpacing: -0.4 }} numberOfLines={1} adjustsFontSizeToFit>
        {value}
      </T>
      <T style={{ color: colors.onSolidSoft, fontSize: 11.5 }}>{label}</T>
    </View>
  );
}
