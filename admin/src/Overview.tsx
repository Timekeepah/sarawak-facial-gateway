import { useState } from "react";
import { CircleCheck, CirclePause, ArrowRight, Coins, CreditCard, Users, Wallet } from "lucide-react";
import { Link } from "react-router-dom";
import { admin } from "./data";
import type { Overview } from "./data/types";
import { dateLabel, money } from "./format";
import { PaymentTable } from "./Payments";
import { Empty, Page } from "./shared";

function Volume({ daily }: { daily: Overview["daily"] }) {
  const [days, setDays] = useState(7);
  const series = daily.slice(-days);
  const [point, setPoint] = useState<number>();
  if (series.length < 2)
    return (
      <section className="panel">
        <h2>Payment volume</h2>
        <Empty>No payment history yet.</Empty>
      </section>
    );
  const step = Math.max(1, Math.ceil(Math.max(...series.map((p) => p.sen)) / 50000)) * 100;
  const points = series.map(({ sen }, i) => ({
    x: (i * 600) / (series.length - 1),
    y: 240 - (sen / (step * 500)) * 240,
  }));
  // Horizontal tangent at each sample keeps the curve within the adjacent totals.
  const line = points
    .map(({ x, y }, i) => {
      if (!i) return "M0 " + y;
      const prev = points[i - 1];
      const offset = (x - prev.x) * 0.36;
      return `C${prev.x + offset} ${prev.y} ${x - offset} ${y} ${x} ${y}`;
    })
    .join(" ");
  return (
    <section className="panel volume">
      <div className="section-title">
        <h2>Payment volume</h2>
        <select
          aria-label="Payment period"
          value={days}
          onChange={(e) => {
            setPoint(undefined);
            setDays(Number(e.target.value));
          }}
        >
          <option value={7}>Last 7 days</option>
          <option value={14}>Last 14 days</option>
        </select>
      </div>
      <div className="chart" role="group" aria-label="Daily completed payments in ringgit">
        {Array.from({ length: 6 }, (_, i) => (
          <div key={i} className="tick" style={{ bottom: i * 20 + "%" }}>
            <span>RM {i * step}</span>
          </div>
        ))}
        <svg viewBox="0 0 600 240" preserveAspectRatio="none" aria-hidden="true">
          <defs>
            <linearGradient id="fill" x2="0" y2="1">
              <stop stopColor="var(--chart-fill)" stopOpacity=".45" />
              <stop offset="1" stopColor="var(--chart-fill)" stopOpacity=".02" />
            </linearGradient>
          </defs>
          <path fill="url(#fill)" d={line + " V240 H0Z"} />
          <path
            stroke="var(--orange)"
            strokeWidth="3.5"
            vectorEffect="non-scaling-stroke"
            fill="none"
            d={line}
          />
        </svg>
        {points.map(({ x, y }, i) => {
          const { date, sen } = series[i];
          const label = dateLabel(date, "short");
          const left = x / 6 + "%";
          const tick = Math.round((i * 6) / (series.length - 1));
          const showTick = i === Math.round((tick * (series.length - 1)) / 6);
          return (
            <div key={date}>
              <button
                className="point"
                style={{ left, top: y / 2.4 + "%" }}
                aria-label={label + ", " + money(sen)}
                onFocus={() => setPoint(i)}
                onBlur={() => setPoint(undefined)}
                onMouseEnter={() => setPoint(i)}
                onMouseLeave={(e) => {
                  if (!e.currentTarget.matches(":focus-visible")) setPoint(undefined);
                }}
                onClick={() => setPoint(i)}
                onKeyDown={(e) => {
                  if (e.key === "Escape") setPoint(undefined);
                }}
              >
                {point === i && (
                  <span className={x < 300 ? "tooltip" : "tooltip right"}>
                    {label} · {money(sen)}
                  </span>
                )}
              </button>
              {showTick && (
                <span className={tick % 2 ? "x-label minor" : "x-label"} style={{ left }}>
                  {label}
                </span>
              )}
            </div>
          );
        })}
      </div>
    </section>
  );
}

function Dashboard({ data }: { data: Overview }) {
  const { users, active, kiosks, paymentsToday, daily, recent } = data;
  if (!users && !kiosks && !recent.length)
    return (
      <div className="panel">
        <Empty>No activity yet.</Empty>
      </div>
    );
  const metrics = [
    { icon: Users, label: "Total users", value: users },
    { icon: CreditCard, label: "Transactions", value: data.transactions },
    { icon: Wallet, label: "Transactions today", value: paymentsToday },
    { icon: Coins, label: "Collected today", value: money(data.collectedSen) },
  ];
  return (
    <>
      <div className="metrics">
        {metrics.map(({ icon: Icon, label, value }) => (
          <div className="panel metric" key={label}>
            <span>
              <Icon />
            </span>
            <div>
              {label}
              <strong>{value}</strong>
            </div>
          </div>
        ))}
      </div>
      <div className="summary panel">
        <span>
          Active users <b>{data.activeUsers}</b>
        </span>
        <span>
          Pending users <b>{data.pendingUsers}</b>
        </span>
        <span>
          Suspended users <b>{data.suspendedUsers}</b>
        </span>
        <span>
          Wallets <b>{data.wallets}</b>
        </span>
      </div>
      <div className="charts">
        <Volume daily={daily} />
        <section className="panel breakdown">
          <h2>Kiosk status</h2>
          {kiosks ? (
            <>
              <div
                className="donut"
                style={{ background: `conic-gradient(var(--orange) ${(active / kiosks) * 100}%, #e5e7eb 0)` }}
              >
                <div>
                  <strong>{kiosks}</strong>Kiosks
                </div>
              </div>
              <div className="legend">
                <CircleCheck />
                Active<b>{active}</b>
              </div>
              <div className="legend inactive">
                <CirclePause />
                Inactive<b>{kiosks - active}</b>
              </div>
            </>
          ) : (
            <Empty>No kiosks yet.</Empty>
          )}
          <Link to="/kiosks">
            Manage kiosks <ArrowRight />
          </Link>
        </section>
      </div>
      <section className="panel recent">
        <div className="section-title">
          <h2>Recent payments</h2>
          <Link to="/payments">
            View all <ArrowRight />
          </Link>
        </div>
        <PaymentTable rows={recent} recent />
      </section>
    </>
  );
}

export function OverviewPage() {
  return (
    <Page title="Overview" description={(data) => dateLabel(data.today, "full")} read={admin.overview}>
      {(data) => <Dashboard data={data} />}
    </Page>
  );
}
