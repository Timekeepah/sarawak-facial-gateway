import { it, expect } from "vitest";
import { transactionsCsv } from "./csv";

it("keeps one line per transaction and protects quoted and formula-like text", () => {
  const csv = transactionsCsv([
    {
      type: "purchase",
      reference: '=X,"Y"',
      kiosk: "Mall\r\nNorth",
      timestamp: "2026-12-31T16:00:00.125Z",
      status: "Completed",
      sen: 321,
    },
  ]);
  const lines = csv.trim().split("\r\n");
  expect(lines).toHaveLength(2);
  expect(lines[1]).toBe(`"'=X,""Y""","Purchase","Mall North","2027-01-01T00:00:00.125+08:00","3.21","Completed"`);
});


it("labels Kuching time and preserves the instant from an offset timestamp", () => {
  const timestamp = "2027-01-01T08:30:00+03:00";
  const [header, row] = transactionsCsv([{
    type: "purchase", reference: "Demo", kiosk: "Test", timestamp, status: "Completed", sen: 500,
  }]).split("\r\n");
  expect(header).toContain("Kuching");
  const exported = row.split('","')[3];
  expect(exported).toBe("2027-01-01T13:30:00.000+08:00");
  expect(Date.parse(exported)).toBe(Date.parse(timestamp));
});
