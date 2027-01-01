import { it, expect } from "vitest";
import { transactionsCsv } from "./csv";

it("keeps one line per transaction and protects quoted and formula-like text", () => {
  const csv = transactionsCsv([
    {
      type: "purchase",
      reference: '=X,"Y"',
      kiosk: "Mall\r\nNorth",
      timestamp: "2027-01-01T00:00:00Z",
      status: "Completed",
      sen: 321,
    },
  ]);
  const lines = csv.trim().split("\r\n");
  expect(lines).toHaveLength(2);
  expect(lines[1]).toBe(`"'=X,""Y""","Purchase","Mall North","2027-01-01T00:00:00Z","3.21","Completed"`);
});
