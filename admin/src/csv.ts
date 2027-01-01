import { kuchingTimestamp } from "./format";
import { transactionTypes, type Payment } from "./data/types";

function cell(value: string) {
  const flat = value.replace(/[\r\n]+/g, " ");
  const safe = /^[\s\u0000-\u001f]*[=+@-]/.test(flat) ? "'" + flat : flat;
  return '"' + safe.replaceAll('"', '""') + '"';
}

export function transactionsCsv(rows: Payment[]) {
  const data = rows.map((p) => [
    p.reference,
    transactionTypes[p.type],
    p.kiosk,
    kuchingTimestamp(p.timestamp),
    (p.sen / 100).toFixed(2),
    p.status,
  ]);
  return (
    [["Reference", "Type", "Kiosk", "Timestamp (Kuching, ISO 8601)", "Amount (MYR)", "Status"], ...data]
      .map((row) => row.map(cell).join(","))
      .join("\r\n") + "\r\n"
  );
}

export function downloadCsv(rows: Payment[]) {
  const url = URL.createObjectURL(new Blob([transactionsCsv(rows)], { type: "text/csv;charset=utf-8" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = "sfg-transactions.csv";
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
