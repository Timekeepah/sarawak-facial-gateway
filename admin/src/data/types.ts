export type KioskInput = {
  name: string;
  merchant: string;
  location: string;
  latitude: number;
  longitude: number;
};

export type Kiosk = Omit<KioskInput, "latitude" | "longitude"> & {
  id: string;
  active: boolean;
  latitude: number | null;
  longitude: number | null;
};
export type User = {
  id: string;
  registered: string;
  name?: string;
  hasPicture: boolean;
  status: "Active" | "Pending" | "Suspended";
  enrolled: boolean;
};
export const transactionTypes = {
  purchase: "Purchase",
  topup: "Top-up",
  transfer_out: "Transfer out",
  transfer_in: "Transfer in",
  reversal: "Reversal",
};
export type TransactionType = keyof typeof transactionTypes;
export type Filters = { from?: string; to?: string; type?: TransactionType; status?: Payment["status"] };
export type Payment = {
  type: TransactionType;
  reference: string;
  kiosk: string;
  timestamp: string;
  sen: number;
  status: "Completed" | "Pending" | "Failed";
};
export type Picture = { userId: string; submitted?: string; src?: string };
export type Audit = {
  id: string;
  timestamp: string;
  event: string;
  citizenId: string | null;
  kioskId: string | null;
  authorization: string | null;
  access: string | null;
};
export type Credentials = { login: string; password: string } | { demoNonAdmin: true };
export type Overview = {
  today: string;
  users: number;
  activeUsers: number;
  suspendedUsers: number;
  pendingUsers: number;
  wallets: number;
  transactions: number;
  collectedSen: number;
  kiosks: number;
  active: number;
  paymentsToday: number;
  daily: { date: string; sen: number }[];
  recent: Payment[];
};

export interface AdminData {
  session(): Promise<boolean>;
  signIn(credentials?: Credentials): Promise<void>;
  signOut(): Promise<void>;
  overview(): Promise<Overview>;
  users(): Promise<User[]>;
  setUserStatus(id: string, status: "Active" | "Suspended"): Promise<void>;
  audit(): Promise<Audit[]>;
  avatar(id: string): Promise<string | undefined>;
  payments(filters?: Filters): Promise<Payment[]>;
  pictures(): Promise<Picture[]>;
  kiosks(): Promise<Kiosk[]>;
  saveKiosk(input: KioskInput, id?: string): Promise<Kiosk>;
  setActive(id: string, active: boolean): Promise<Kiosk>;
}
