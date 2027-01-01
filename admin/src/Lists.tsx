import { useState } from "react";
import { Check, ImageOff, Maximize2, UserRound } from "lucide-react";
import { admin } from "./data";
import type { Payment, Picture } from "./data/types";
import { dateLabel, money, timeLabel } from "./format";
import { Collection, Empty, Modal, Page, Status } from "./shared";

export function PaymentTable({ rows, recent = false }: { rows: Payment[]; recent?: boolean }) {
  if (!rows.length) return <Empty>No payments yet.</Empty>;
  return (
    <table aria-label={recent ? "Recent payments" : "Payments"}>
      <thead>
        <tr>
          <th>Reference</th>
          <th>Kiosk</th>
          <th>{recent ? "Time" : "Date and time"}</th>
          <th>Amount</th>
          <th>Status</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((p) => (
          <tr key={p.reference}>
            <th scope="row">{p.reference}</th>
            <td>{p.kiosk}</td>
            <td>
              {!recent && <>{dateLabel(p.timestamp)} · </>}
              {timeLabel(p.timestamp)}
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
  return (
    <Page title="Payments" description="Kiosk purchases in Malaysian ringgit" read={admin.payments}>
      {(rows) => (
        <Collection
          rows={rows}
          noun="payments"
          placeholder="Search by reference or kiosk"
          searchText={(p) => p.reference + " " + p.kiosk}
          status={(p) => p.status}
          options={["Completed", "Pending", "Failed"]}
        >
          {(slice) => <PaymentTable rows={slice} />}
        </Collection>
      )}
    </Page>
  );
}

export function UserList() {
  return (
    <Page title="Users" description="Registered accounts and enrolment status" read={admin.users}>
      {(rows) => (
        <Collection
          rows={rows}
          noun="users"
          placeholder="Search by user ID"
          searchText={(user) => user.id}
          status={(user) => user.status}
          options={["Active", "Pending", "Suspended"]}
        >
          {(slice) => (
            <table aria-label="Users" className="users">
              <thead>
                <tr>
                  <th>User ID</th>
                  <th>Registered</th>
                  <th>Enrolment</th>
                  <th>Account status</th>
                </tr>
              </thead>
              <tbody>
                {slice.map((user) => (
                  <tr key={user.id}>
                    <th scope="row">
                      <span className="user-id">
                        <UserRound />
                        {user.id}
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
                          "Not enrolled"
                        )}
                      </span>
                    </td>
                    <td>
                      <Status text={user.status} />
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

function Portrait({ picture }: { picture: Picture }) {
  const [failed, setFailed] = useState(false);
  return failed ? (
    <span className="missing">
      <ImageOff /> Picture unavailable
    </span>
  ) : (
    <img src={picture.src} alt={"Profile picture for " + picture.userId} onError={() => setFailed(true)} />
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
                      <small>{dateLabel(p.submitted)}</small>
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
          <p>Submitted {dateLabel(selected.submitted)}</p>
        </Modal>
      )}
    </>
  );
}
