import { dateKey } from "../format";
import type { Filters, Payment } from "./types";

export function interval({ from, to }: Filters) {
  const midnight = (day: string) => Date.parse(day + "T00:00:00+08:00");
  return {
    p_from: from ? new Date(midnight(from)).toISOString() : null,
    p_to: to ? new Date(midnight(to) + 86400000).toISOString() : null,
  };
}

export function matches(payment: Payment, filters: Filters) {
  const date = dateKey(payment.timestamp);
  return (
    (!filters.from || date >= filters.from) &&
    (!filters.to || date <= filters.to) &&
    (!filters.type || payment.type === filters.type) &&
    (!filters.status || payment.status === filters.status)
  );
}

export function dailyPurchases(today: string, transactions: Payment[]) {
  const daily = Array.from({ length: 14 }, (_, i) => ({
    date: new Date(Date.parse(today) + (i - 13) * 86400000).toISOString().slice(0, 10),
    sen: 0,
  }));
  for (const p of transactions) {
    if (p.type !== "purchase" || p.status !== "Completed") continue;
    const date = dateKey(p.timestamp);
    const bucket = daily.find((d) => d.date === date);
    if (bucket) bucket.sen += p.sen;
  }
  return daily;
}
