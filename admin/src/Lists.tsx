import { useEffect, useState } from "react";
import {
  Check,
  CircleDashed,
  ImageOff,
  Maximize2,
  UserRound,
  UserRoundCheck,
  UserRoundMinus,
} from "lucide-react";
import { admin } from "./data";
import { errorText } from "./data/errors";
import type { Picture, User } from "./data/types";
import { dateLabel, timeLabel } from "./format";
import { Collection, Modal, Page, Status } from "./shared";

function Portrait({ picture, small = false }: { picture: Picture; small?: boolean }) {
  const [src, setSrc] = useState(picture.src);
  useEffect(() => {
    if (picture.src) return;
    let current = true;
    admin.avatar(picture.userId).then(
      (url) => {
        if (current) setSrc(url);
      },
      () => {
        if (current) setSrc(undefined);
      },
    );
    return () => {
      current = false;
    };
  }, [picture.src, picture.userId]);
  if (!src)
    return small ? (
      <UserRound aria-label="No picture" />
    ) : (
      <span className="missing">
        <ImageOff /> Picture unavailable
      </span>
    );
  return <img src={src} alt={"Profile picture for " + picture.userId} onError={() => setSrc(undefined)} />;
}

function Accounts({ rows }: { rows: User[] }) {
  const [users, setUsers] = useState(rows);
  const [selected, select] = useState<User>();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const suspend = selected?.status === "Active";
  const action = suspend ? "Suspend" : "Reactivate";
  async function confirm(user: User) {
    setBusy(true);
    setError("");
    const status = suspend ? "Suspended" : "Active";
    try {
      await admin.setUserStatus(user.id, status);
      setUsers((prev) => prev.map((u) => (u.id === user.id ? { ...u, status } : u)));
      select(undefined);
      setNotice(user.id + " is now " + status.toLowerCase() + ".");
    } catch (e) {
      setError(errorText(e, "Couldn’t update the account. Please try again."));
    } finally {
      setBusy(false);
    }
  }
  return (
    <>
      {notice && (
        <p role="status" className="success">
          {notice}
        </p>
      )}
      <Collection
        rows={users}
        noun="users"
        placeholder="Search by user ID or name"
        searchText={(user) => user.id + " " + (user.name ?? "")}
        status={(user) => user.status}
        options={["Active", "Pending", "Suspended"]}
      >
        {(slice) => (
          <table aria-label="Users" className="users">
            <thead>
              <tr>
                <th>User</th>
                <th>Registered</th>
                <th>Enrolment</th>
                <th>Account status</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {slice.map((user) => (
                <tr key={user.id}>
                  <th scope="row">
                    <span className="user-id">
                      {user.hasPicture ? (
                        <Portrait picture={{ userId: user.id }} small />
                      ) : (
                        <UserRound aria-label="No picture" />
                      )}
                      <span>
                        {user.name && (
                          <>
                            {user.name}
                            <br />
                          </>
                        )}
                        {user.id}
                      </span>
                    </span>
                  </th>
                  <td>{dateLabel(user.registered)}</td>
                  <td>
                    <span className="enrolment">
                      {user.enrolled ? (
                        <>
                          <Check /> Enrolled
                        </>
                      ) : (
                        <>
                          <CircleDashed /> Not enrolled
                        </>
                      )}
                    </span>
                  </td>
                  <td>
                    <Status text={user.status} />
                  </td>
                  <td>
                    {user.status === "Pending" ? (
                      <span className="muted">Awaiting setup</span>
                    ) : (
                      <button
                        aria-label={(user.status === "Active" ? "Suspend " : "Reactivate ") + user.id}
                        onClick={() => {
                          setNotice("");
                          setError("");
                          select(user);
                        }}
                      >
                        {user.status === "Active" ? (
                          <>
                            <UserRoundMinus />
                            Suspend
                          </>
                        ) : (
                          <>
                            <UserRoundCheck />
                            Reactivate
                          </>
                        )}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Collection>
      {selected && (
        <Modal title={action + " account?"} busy={busy} close={() => select(undefined)}>
          <p>
            <strong>
              {selected.name} {selected.id}
            </strong>
          </p>
          <p>
            {suspend
              ? "This user will no longer be able to make kiosk payments."
              : "This restores access to kiosk payments for an eligible account."}
          </p>
          {error && <p role="alert">{error}</p>}
          <div className="buttons">
            <button disabled={busy} onClick={() => select(undefined)}>
              Cancel
            </button>
            <button
              disabled={busy}
              className={suspend ? "danger" : "primary"}
              onClick={() => confirm(selected)}
            >
              {action}
            </button>
          </div>
        </Modal>
      )}
    </>
  );
}

export function UserList() {
  return (
    <Page title="Users" description="Registered accounts and enrolment status" read={admin.users}>
      {(rows) => <Accounts rows={rows} />}
    </Page>
  );
}

export function Pictures() {
  const [selected, setSelected] = useState<Picture>();
  return (
    <>
      <Page title="Profile pictures" description="Pictures submitted by users" read={admin.pictures}>
        {(rows) => (
          <Collection
            rows={rows}
            size={12}
            noun="pictures"
            placeholder="Search by user ID"
            searchText={(p) => p.userId}
          >
            {(slice) => (
              <div className="gallery">
                {slice.map((p) => (
                  <button
                    key={p.userId}
                    onClick={() => setSelected(p)}
                    aria-label={"View picture for " + p.userId}
                  >
                    <Portrait picture={p} />
                    <span>
                      {p.userId}
                      {p.submitted && <small>{dateLabel(p.submitted)}</small>}
                    </span>
                    <Maximize2 />
                  </button>
                ))}
              </div>
            )}
          </Collection>
        )}
      </Page>
      {selected && (
        <Modal title={selected.userId} close={() => setSelected(undefined)}>
          <div className="preview">
            <Portrait picture={selected} />
          </div>
          {selected.submitted && <p>Submitted {dateLabel(selected.submitted)}</p>}
        </Modal>
      )}
    </>
  );
}

export function AuditLog() {
  return (
    <Page title="Audit log" description="Recorded events · newest first" read={admin.audit}>
      {(rows) => (
        <Collection
          rows={rows}
          noun="events"
          placeholder="Search by event, user or kiosk"
          searchText={(a) => [a.event, a.citizenId, a.kioskId].join(" ")}
        >
          {(slice) => (
            <table className="audit" aria-label="Audit log">
              <thead>
                <tr>
                  <th>Event</th>
                  <th>User</th>
                  <th>Kiosk</th>
                  <th>Date and time</th>
                </tr>
              </thead>
              <tbody>
                {slice.map((a) => (
                  <tr key={a.id}>
                    <th scope="row">{a.event}</th>
                    <td>{a.citizenId ?? "—"}</td>
                    <td>{a.kioskId ?? "—"}</td>
                    <td>
                      {dateLabel(a.timestamp)} · {timeLabel(a.timestamp)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </Collection>
      )}
    </Page>
  );
}
