import { useState, type FormEvent } from "react";
import { MapPin, Pencil, Plus } from "lucide-react";
import { admin } from "./data";
import { errorText } from "./data/errors";
import type { Kiosk } from "./data/types";
import { Collection, Modal, Page, Status } from "./shared";
import { validate } from "./validate";

type Action = { type: "add" } | { type: "edit" | "disable"; kiosk: Kiosk };

function KioskList({ kiosks }: { kiosks: Kiosk[] }) {
  const [rows, setRows] = useState(kiosks);
  const [action, setAction] = useState<Action>();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [revision, setRevision] = useState(0);

  function open(next?: Action) {
    setAction(next);
    setError("");
    setNotice("");
  }
  async function commit(save: () => Promise<Kiosk>, message: string) {
    setBusy(true);
    setError("");
    setNotice("");
    try {
      const saved = await save();
      const adding = action?.type === "add";
      setRows((current) =>
        adding ? [saved, ...current] : current.map((k) => (k.id === saved.id ? saved : k)),
      );
      if (adding) setRevision((v) => v + 1);
      setAction(undefined);
      setNotice(saved.name + " " + message);
    } catch (reason) {
      setError(errorText(reason, "Couldn’t save the kiosk. Please try again."));
    } finally {
      setBusy(false);
    }
  }

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const input = {
      name: String(form.get("name")),
      merchant: String(form.get("merchant")),
      location: String(form.get("location")),
      latitude: Number(form.get("latitude")),
      longitude: Number(form.get("longitude")),
    };
    const problem = validate(input);
    if (problem) return setError(problem);
    const id = action?.type === "edit" ? action.kiosk.id : undefined;
    void commit(() => admin.saveKiosk(input, id), id ? "updated." : "added to the map. It cannot take payments.");
  }

  const editing = action?.type === "edit" ? action.kiosk : undefined;
  const status = (k: Kiosk) => (k.active ? "Active" : "Inactive");
  return (
    <>
      {notice && (
        <p className="success" role="status">
          {notice}
        </p>
      )}
      {error && !action && <p role="alert">{error}</p>}
      <Collection
        action={
          <button className="primary" onClick={() => open({ type: "add" })} disabled={busy}>
            <Plus />
            Add kiosk
          </button>
        }
        key={revision}
        rows={rows}
        noun="kiosks"
        placeholder="Search kiosks or locations"
        searchText={(k) => [k.id, k.name, k.location, k.merchant].join(" ")}
        status={status}
        options={["Active", "Inactive"]}
      >
        {(slice) => (
          <table className="kiosks" aria-label="Kiosks">
            <thead>
              <tr>
                <th>Kiosk</th>
                <th>Merchant</th>
                <th>Location · lat, long</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {slice.map((k) => (
                <tr key={k.id}>
                  <th scope="row">
                    {k.name}
                    <small>{k.id}</small>
                  </th>
                  <td>{k.merchant}</td>
                  <td>
                    {k.location}
                    <small>
                      <MapPin />
                      {k.latitude == null || k.longitude == null
                        ? "No coordinates"
                        : k.latitude + ", " + k.longitude}
                    </small>
                  </td>
                  <td>
                    <Status text={status(k)} />
                  </td>
                  <td>
                    <div className="actions">
                      <button
                        onClick={() => open({ type: "edit", kiosk: k })}
                        disabled={busy}
                        aria-label={"Edit " + k.name}
                      >
                        <Pencil />
                        Edit
                      </button>
                      <button
                        role="switch"
                        aria-label={"Active " + k.name}
                        aria-checked={k.active}
                        disabled={busy}
                        title={k.active ? "Switch off" : "Switch on"}
                        onClick={() =>
                          k.active
                            ? open({ type: "disable", kiosk: k })
                            : k.latitude == null || k.longitude == null
                              ? setError("Edit this kiosk to add coordinates before switching it on.")
                              : commit(() => admin.setActive(k.id, true), "switched on.")
                        }
                      />
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Collection>
      {action && (
        <Modal
          title={action.type === "disable" ? "Switch off kiosk?" : editing ? "Edit kiosk" : "Add kiosk"}
          busy={busy}
          close={() => open()}
        >
          {action.type === "disable" ? (
            <>
              <p>
                <strong>{action.kiosk.name}</strong> ({action.kiosk.id}) will be marked inactive. You can
                switch it back on later.
              </p>
              {error && <p role="alert">{error}</p>}
              <div className="buttons">
                <button onClick={() => open()} disabled={busy}>
                  Cancel
                </button>
                <button
                  className="danger"
                  disabled={busy}
                  onClick={() => commit(() => admin.setActive(action.kiosk.id, false), "switched off.")}
                >
                  Switch off
                </button>
              </div>
            </>
          ) : (
            <form onSubmit={submit}>
              <label>
                Kiosk name
                <input name="name" required maxLength={80} defaultValue={editing?.name} />
              </label>
              <label>
                Merchant
                <input name="merchant" required maxLength={80} defaultValue={editing?.merchant} />
              </label>
              <label>
                Location (optional)
                <input name="location" maxLength={160} defaultValue={editing?.location} />
              </label>
              <div className="coordinates">
                <label>
                  Latitude
                  <input
                    type="number"
                    name="latitude"
                    required
                    min="-90"
                    max="90"
                    step="any"
                    defaultValue={editing?.latitude ?? ""}
                  />
                </label>
                <label>
                  Longitude
                  <input
                    type="number"
                    name="longitude"
                    required
                    min="-180"
                    max="180"
                    step="any"
                    defaultValue={editing?.longitude ?? ""}
                  />
                </label>
              </div>
              {!editing && <p>Kiosks added here start inactive and cannot take payments, even when switched on.</p>}
              {error && <p role="alert">{error}</p>}
              <div className="buttons">
                <button type="button" onClick={() => open()} disabled={busy}>
                  Cancel
                </button>
                <button className="primary" disabled={busy}>
                  {busy ? "Saving…" : editing ? "Save changes" : "Add kiosk"}
                </button>
              </div>
            </form>
          )}
        </Modal>
      )}
    </>
  );
}

export function Kiosks() {
  return (
    <Page title="Kiosks" description="Only SFG-KIOSK-001 can take demo payments when active. Kiosks added here are for the map only." read={admin.kiosks}>
      {(rows) => <KioskList kiosks={rows} />}
    </Page>
  );
}
