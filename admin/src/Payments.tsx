import { useCallback, useState } from "react";
import { Download, RotateCcw } from "lucide-react";
import { admin } from "./data";
import { transactionTypes, type Filters, type Payment } from "./data/types";
import { dateLabel, money, timeLabel } from "./format";
import { Collection, Empty, Page, Status } from "./shared";
import { downloadCsv } from "./csv";

export function PaymentTable({ rows, recent = false }: { rows: Payment[]; recent?: boolean }) {
  if (!rows.length) return <Empty>No payments yet.</Empty>;
  return (
    <table className="payments" aria-label={recent ? "Recent payments" : "Payments"}>
      <thead>
        <tr>
          <th>Reference</th>
          <th>Type</th>
          <th>Kiosk</th>
          <th>Date and time</th>
          <th>Amount</th>
          <th>Status</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((p, i) => (
          <tr key={p.reference + i}>
            <th scope="row">{p.reference}</th>
            <td>{transactionTypes[p.type]}</td>
            <td>{p.kiosk}</td>
            <td>
              {dateLabel(p.timestamp)}
              <i> · </i>
              <span>{timeLabel(p.timestamp)}</span>
            </td>
            <td className="amount">{money(p.sen)}</td>
            <td>
              <Status text={p.status} />
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

export function Payments() {
  const [filters, setFilters] = useState<Filters>({});
  const [search, setSearch] = useState("");
  const invalid = !!filters.from && !!filters.to && filters.from > filters.to;
  const read = useCallback(
    () => (invalid ? Promise.resolve([]) : admin.payments(filters)),
    [filters, invalid],
  );
  function update(field: keyof Filters, value: string) {
    setFilters((prev) => ({ ...prev, [field]: value || undefined }));
  }
  function reset() {
    setSearch("");
    setFilters({});
  }
  return (
    <Page
      title="Payments"
      description="Transactions in MYR · Kuching time"
      read={read}
      before={
        <div className="panel filters">
          <label>
            From
            <input type="date" value={filters.from ?? ""} onChange={(e) => update("from", e.target.value)} />
          </label>
          <label>
            Through
            <input type="date" value={filters.to ?? ""} onChange={(e) => update("to", e.target.value)} />
          </label>
          <label>
            Type
            <select
              aria-label="Filter by type"
              value={filters.type ?? ""}
              onChange={(e) => update("type", e.target.value)}
            >
              <option value="">All types</option>
              {Object.entries(transactionTypes).map(([type, label]) => (
                <option key={type} value={type}>
                  {label}
                </option>
              ))}
            </select>
          </label>
          <label>
            Status
            <select
              aria-label="Filter by status"
              value={filters.status ?? ""}
              onChange={(e) => update("status", e.target.value)}
            >
              <option value="">All statuses</option>
              <option>Completed</option>
              <option>Pending</option>
              <option>Failed</option>
            </select>
          </label>
          <button onClick={reset}>
            <RotateCcw />
            Reset
          </button>
        </div>
      }
    >
      {(rows) =>
        invalid ? (
          <p role="alert">The end date must be on or after the start date.</p>
        ) : (
          <Collection
            rows={rows}
            noun="transactions"
            placeholder="Search by reference or kiosk"
            search={{ value: search, change: setSearch }}
            searchText={(p) => p.reference + " " + p.kiosk}
            action={(results) => (
              <button className="primary" disabled={!results.length} onClick={() => downloadCsv(results)}>
                <Download />
                Export CSV ({results.length})
              </button>
            )}
          >
            {(slice) => <PaymentTable rows={slice} />}
          </Collection>
        )
      }
    </Page>
  );
}
