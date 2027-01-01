import { StrictMode, useEffect, useRef, useState } from "react";
import { createRoot } from "react-dom/client";
import { HashRouter, Navigate, NavLink, Route, Routes, useLocation } from "react-router-dom";
import {
  ArrowRight,
  CreditCard,
  House,
  History,
  Image,
  LogOut,
  Menu,
  Monitor,
  ShieldCheck,
  Users,
} from "lucide-react";
import { admin, accessLost, demo } from "./data";
import { errorText } from "./data/errors";
import type { Credentials } from "./data/types";
import { Failure, Loading, Modal, useResource } from "./shared";
import { OverviewPage } from "./Overview";
import { Kiosks } from "./Kiosks";
import { Pictures, UserList, AuditLog } from "./Lists";
import { Payments } from "./Payments";
import "@fontsource-variable/inter";
import "./style.css";

const routes = [
  { path: "/", name: "Overview", icon: House, page: OverviewPage },
  { path: "/users", name: "Users", icon: Users, page: UserList },
  { path: "/kiosks", name: "Kiosks", icon: Monitor, page: Kiosks },
  { path: "/payments", name: "Payments", icon: CreditCard, page: Payments },
  { path: "/audit", name: "Audit log", icon: History, page: AuditLog },
  { path: "/pictures", name: "Profile pictures", icon: Image, page: Pictures },
];

function Brand() {
  return (
    <div className="brand">
      <span>SFG</span>Sarawak
      <br />
      Facial Gateway
    </div>
  );
}

function App() {
  const session = useResource(admin.session);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [menu, setMenu] = useState(false);
  const main = useRef<HTMLElement>(null);
  const location = useLocation();
  const signedIn = session.state === "ready" && session.data;
  useEffect(() => {
    const page = routes.find((r) => r.path === location.pathname);
    document.title = (signedIn ? (page?.name ?? "Overview") : "Sign in") + " · SFG Admin";
    window.scrollTo(0, 0);
    main.current?.focus({ preventScroll: true });
  }, [location.pathname, signedIn]);

  useEffect(() => {
    function lost(event: Event) {
      setError((event as CustomEvent<string>).detail);
      setMenu(false);
      session.refresh();
    }
    accessLost.addEventListener("lost", lost);
    return () => accessLost.removeEventListener("lost", lost);
  }, [session.refresh]);

  async function toggleSession(credentials?: Credentials) {
    setBusy(true);
    setError("");
    try {
      if (signedIn) await admin.signOut();
      else await admin.signIn(credentials);
      setMenu(false);
      session.refresh();
    } catch (reason) {
      setError(errorText(reason, "Couldn’t sign " + (signedIn ? "out" : "in") + ". Please try again."));
    } finally {
      setBusy(false);
    }
  }
  if (session.state === "loading") return <Loading label="Checking session" />;
  if (session.state === "error")
    return <Failure retry={session.refresh} label="Session unavailable. Allow tab storage and try again." />;
  if (!signedIn)
    return (
      <main className="signin">
        <div className="landscape" />
        <section>
          <Brand />
          <h1>Staff sign-in</h1>
          <p>Manage Sarawak Facial Gateway kiosks and review user activity.</p>
          {error && <p role="alert">{error}</p>}
          {demo ? (
            <>
              <div className="account">
                <span className="avatar">DA</span>
                <div>
                  Demo admin<small>Staff</small>
                </div>
                <ShieldCheck />
              </div>
              <button className="primary" onClick={() => toggleSession()} disabled={busy}>
                {busy ? "Signing in…" : "Sign in as demo admin"} <ArrowRight />
              </button>
              <button
                className="secondary"
                onClick={() => toggleSession({ demoNonAdmin: true })}
                disabled={busy}
              >
                Try non-admin account
              </button>
              <p className="hint">Sample data only. Changes stay in this tab.</p>
            </>
          ) : (
            <form
              onSubmit={(event) => {
                event.preventDefault();
                const fields = new FormData(event.currentTarget);
                const login = String(fields.get("login"));
                const password = String(fields.get("password"));
                event.currentTarget.reset();
                void toggleSession({ login, password });
              }}
            >
              <label>
                Staff email or identity number
                <input name="login" type="password" autoComplete="username" required />
              </label>
              <label>
                Password
                <input name="password" type="password" autoComplete="current-password" required />
              </label>
              <button className="primary" disabled={busy}>
                {busy ? "Signing in…" : "Sign in"}
                <ArrowRight />
              </button>
            </form>
          )}
        </section>
      </main>
    );

  const navigation = (
    <>
      <nav aria-label="Admin menu">
        {routes.map(({ path, name, icon: Icon }) => (
          <NavLink aria-label={name} title={name} key={path} to={path} onClick={() => setMenu(false)}>
            <Icon />
            <span>{name}</span>
          </NavLink>
        ))}
      </nav>
      <div className="account">
        <span className="avatar">{demo ? "DA" : "AD"}</span>
        <div>
          {demo ? "Demo admin" : "Admin"}
          <small>Staff</small>
        </div>
        <button
          className="icon"
          onClick={() => toggleSession()}
          disabled={busy}
          aria-label="Sign out"
          title="Sign out"
        >
          <LogOut />
        </button>
      </div>
      {error && <p role="alert">{error}</p>}
    </>
  );
  return (
    <div className="shell">
      <a
        href="#content"
        className="skip"
        onClick={(e) => {
          e.preventDefault();
          main.current?.focus();
        }}
      >
        Skip to content
      </a>
      <aside>
        <Brand />
        <h2>Admin menu</h2>
        {navigation}
      </aside>
      <div className="mobile-bar">
        <Brand />
        {demo && <span className="demo">Demo data</span>}
        <button className="icon" aria-label="Open menu" onClick={() => setMenu(true)}>
          <Menu />
        </button>
      </div>
      {menu && (
        <Modal title="Admin menu" close={() => setMenu(false)} drawer>
          {navigation}
        </Modal>
      )}
      <main id="content" tabIndex={-1} ref={main}>
        <Routes>
          {routes.map(({ path, page: Component }) => (
            <Route key={path} path={path} element={<Component />} />
          ))}
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </main>
    </div>
  );
}

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <HashRouter>
      <App />
    </HashRouter>
  </StrictMode>,
);
