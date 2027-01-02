import { demo } from "./data";
import { errorText } from "./data/errors";
import { useCallback, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import {
  AlertCircle,
  CircleCheck,
  Clock3,
  CirclePause,
  CircleX,
  ChevronLeft,
  ChevronRight,
  Inbox,
  LoaderCircle,
  RefreshCw,
  Search,
  X,
} from "lucide-react";

type Load<T> = { state: "loading" } | { state: "error"; reason: unknown } | { state: "ready"; data: T };
export function useResource<T>(read: () => Promise<T>) {
  const [revision, setRevision] = useState(0);
  const [result, setResult] = useState<Load<T>>({ state: "loading" });
  useLayoutEffect(() => {
    setResult({ state: "loading" });
    let current = true;
    read().then(
      (data) => {
        if (current) setResult({ state: "ready", data });
      },
      (reason) => {
        if (current) setResult({ state: "error", reason });
      },
    );
    return () => {
      current = false;
    };
  }, [read, revision]);
  const refresh = useCallback(() => {
    setResult({ state: "loading" });
    setRevision((v) => v + 1);
  }, []);
  return { ...result, refresh };
}

export function Loading({ label }: { label: string }) {
  return (
    <div className="notice" role="status">
      <LoaderCircle className="spin" />
      {label}…
    </div>
  );
}
export function Failure({ retry, label }: { retry: () => void; label: string }) {
  return (
    <div className="notice" role="alert">
      <AlertCircle />
      {label}
      <button onClick={retry}>Try again</button>
    </div>
  );
}
export function Empty({ children, clear }: { children: ReactNode; clear?: () => void }) {
  return (
    <div className="notice" role="status">
      <Inbox />
      {children}
      {clear && <button onClick={clear}>Clear filters</button>}
    </div>
  );
}
export function Status({ text }: { text: string }) {
  const Icon =
    text === "Pending"
      ? Clock3
      : text === "Inactive"
        ? CirclePause
        : text === "Suspended" || text === "Failed"
          ? CircleX
          : CircleCheck;
  return (
    <span className={"status " + text.toLowerCase()}>
      <Icon />
      {text}
    </span>
  );
}

export function Page<T>({
  title,
  description,
  read,
  before,
  children,
}: {
  title: string;
  description: string | ((data: T) => string);
  read: () => Promise<T>;
  before?: ReactNode;
  children: (data: T, refresh: () => void) => ReactNode;
}) {
  const resource = useResource(read);
  return (
    <>
      <header className="heading">
        <div>
          <h1>{title}</h1>
          <p>
            {typeof description === "string"
              ? description
              : resource.state === "ready"
                ? description(resource.data)
                : "Sarawak Facial Gateway"}
          </p>
        </div>
        <div className="actions">
          <button
            aria-label="Refresh"
            title="Refresh"
            className="refresh"
            onClick={resource.refresh}
            disabled={resource.state === "loading"}
          >
            <RefreshCw />
            <span>Refresh</span>
          </button>
          {demo && <span className="demo">Demo data</span>}
        </div>
      </header>
      {before}
      {resource.state === "ready" ? (
        children(resource.data, resource.refresh)
      ) : (
        <section className="panel">
          {resource.state === "loading" ? (
            <Loading label={"Loading " + title.toLowerCase()} />
          ) : (
            <Failure
              retry={resource.refresh}
              label={errorText(resource.reason, "Couldn’t load " + title.toLowerCase() + ".")}
            />
          )}
        </section>
      )}
    </>
  );
}

export function Modal({
  title,
  close,
  children,
  busy = false,
  drawer = false,
}: {
  title: string;
  close: () => void;
  children: ReactNode;
  busy?: boolean;
  drawer?: boolean;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  useLayoutEffect(() => {
    const dialog = ref.current!;
    dialog.showModal();
    return () => dialog.close();
  }, []);
  return (
    <dialog
      className={drawer ? "drawer" : ""}
      ref={ref}
      aria-label={title}
      onCancel={(event) => {
        event.preventDefault();
        if (!busy) close();
      }}
    >
      <div className="section-title">
        <h2>{title}</h2>
        <button className="icon" aria-label="Close" disabled={busy} onClick={close}>
          <X />
        </button>
      </div>
      {children}
    </dialog>
  );
}

export function Collection<T>({
  rows,
  noun,
  placeholder,
  search,
  searchText,
  status,
  options,
  action,
  children,
  size = 10,
}: {
  rows: T[];
  noun: string;
  placeholder: string;
  search?: { value: string; change: (value: string) => void };
  searchText: (row: T) => string;
  status?: (row: T) => string;
  options?: string[];
  action?: ReactNode | ((rows: T[]) => ReactNode);
  size?: number;
  children: (rows: T[]) => ReactNode;
}) {
  const [localQuery, setLocalQuery] = useState("");
  const query = search?.value ?? localQuery;
  const setQuery = search?.change ?? setLocalQuery;
  const [filter, setFilter] = useState("");
  const [page, setPage] = useState(0);
  const match = query.trim().toLowerCase();
  const results = rows.filter(
    (row) => (!filter || status?.(row) === filter) && searchText(row).toLowerCase().includes(match),
  );
  const start = Math.min(page, Math.max(0, Math.ceil(results.length / size) - 1)) * size;
  return (
    <section className="panel collection">
      <div className="toolbar">
        <label className="search">
          <Search />
          <input
            type="search"
            aria-label={placeholder}
            placeholder={placeholder}
            value={query}
            onChange={(e) => {
              setQuery(e.target.value);
              setPage(0);
            }}
          />
        </label>
        {options && (
          <select
            aria-label="Filter by status"
            value={filter}
            onChange={(e) => {
              setFilter(e.target.value);
              setPage(0);
            }}
          >
            <option value="">All statuses</option>
            {options.map((option) => (
              <option key={option}>{option}</option>
            ))}
          </select>
        )}
        {typeof action === "function" ? action(results) : action}
      </div>
      {!rows.length ? (
        <Empty>No {noun} yet.</Empty>
      ) : !results.length ? (
        <Empty
          clear={() => {
            setFilter("");
            setQuery("");
            setPage(0);
          }}
        >
          No matching {noun}.
        </Empty>
      ) : (
        <>
          {children(results.slice(start, start + size))}
          <footer className="pagination">
            <span role="status">
              {start + 1}–{Math.min(results.length, start + size)} of {results.length} {noun}
            </span>
            {results.length > size && (
              <div className="actions">
                <button aria-label="Previous page" disabled={!start} onClick={() => setPage(page - 1)}>
                  <ChevronLeft />
                </button>
                <button
                  aria-label="Next page"
                  disabled={start + size >= results.length}
                  onClick={() => setPage(page + 1)}
                >
                  <ChevronRight />
                </button>
              </div>
            )}
          </footer>
        </>
      )}
    </section>
  );
}
