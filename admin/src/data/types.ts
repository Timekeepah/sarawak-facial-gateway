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
  status: "Active" | "Pending" | "Suspended";
  enrolled: boolean;
};
export type Payment = {
  reference: string;
  kiosk: string;
  timestamp: string;
  sen: number;
  status: "Completed" | "Pending" | "Failed";
};
export type Picture = { userId: string; submitted: string; src: string };
export type Overview = {
  today: string;
  users: number;
  kiosks: number;
  active: number;
  paymentsToday: number;
  daily: { date: string; sen: number }[];
  recent: Payment[];
};

export interface AdminData {
  session(): Promise<boolean>;
  signIn(): Promise<void>;
  signOut(): Promise<void>;
  overview(): Promise<Overview>;
  users(): Promise<User[]>;
  payments(): Promise<Payment[]>;
  pictures(): Promise<Picture[]>;
  kiosks(): Promise<Kiosk[]>;
  saveKiosk(input: KioskInput, id?: string): Promise<Kiosk>;
  setActive(id: string, active: boolean): Promise<Kiosk>;
}
