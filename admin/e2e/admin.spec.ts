import { test, expect, type Page, type Locator } from "@playwright/test";

const screens = [
  ["desktop", 1440, 1058],
  ["tablet", 820, 1180],
  ["phone", 390, 844],
  ["small", 320, 660],
] as const;

const button = (page: Page, name: string) => page.getByRole("button", { name, exact: true });
const signIn = (page: Page) => button(page, "Sign in as demo admin");

for (const [device, width, height] of screens) {
  test(device + " routes and layout", async ({ page }) => {
    const issues: string[] = [];
    page.on("console", (m) => {
      if (["error", "warning"].includes(m.type())) issues.push(m.text());
    });
    page.on("pageerror", (e) => issues.push(e.message));
    page.on("request", (request) => {
      if (!request.url().startsWith("http://127.0.0.1:4173/")) issues.push("Unexpected outbound request");
    });
    await page.setViewportSize({ width, height });
    async function check(name: string, file: string) {
      await expect(page.locator("h1")).toHaveText(name);
      await expect(page).toHaveTitle((file === "signin" ? "Sign in" : name) + " · SFG Admin");
      await expect(page.locator("vite-error-overlay,[role=alert]")).toHaveCount(0);
      await page.evaluate(() => document.fonts.ready);
      expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBe(width);
      expect(
        await page
          .locator("button:visible")
          .evaluateAll((nodes) => nodes.every((n) => n.getBoundingClientRect().height >= 48)),
      ).toBe(true);
      if (process.env.CAPTURE_DIR && device !== "small") {
        await page.mouse.move(0, 0);
        await page.screenshot({
          path: process.env.CAPTURE_DIR + "/" + device + "-" + file + ".png",
          fullPage: true,
        });
      }
    }
    await page.goto("/");
    await check("Staff sign-in", "signin");
    await signIn(page).click();
    await expect(page.getByText("Payment volume")).toBeVisible();
    await check("Overview", "overview");
    if (width >= 1024) expect((await page.locator("aside").boundingBox())?.width).toBe(240);
    if (width === 820) expect((await page.locator("aside").boundingBox())?.width).toBe(80);
    if (width < 768) await expect(button(page, "Open menu")).toBeVisible();
    await page.getByLabel("Payment period").selectOption("14");
    await expect(page.getByRole("group").getByRole("button")).toHaveCount(14);
    for (const [name, file] of [
      ["Users", "users"],
      ["Kiosks", "kiosks"],
      ["Payments", "payments"],
      ["Audit log", "audit"],
      ["Profile pictures", "pictures"],
    ]) {
      if (width < 768) await button(page, "Open menu").click();
      await page.getByRole("link", { name, exact: true }).click();
      await expect(page).toHaveURL("/#/" + file);
      await expect(page.getByRole("searchbox")).toBeVisible();
      if (file === "users") {
        await expect(page.locator(".user-id img")).toHaveCount(5);
      }
      if (file === "pictures") {
        await expect(page.getByRole("img")).toHaveCount(12);
        await page.evaluate(() => Promise.all([...document.images].map((i) => i.decode())));
      }
      await check(name, file);
      await page.getByRole("searchbox").fill("no-such-result");
      await expect(page.getByText(/No matching/)).toBeVisible();
      await button(page, "Clear filters").click();
      if (file === "users" || file === "payments") {
        await button(page, "Next page").click();
        await expect(page.getByText(/11–20 of/)).toBeVisible();
        await page.getByLabel("Filter by status").selectOption("Pending");
        await expect(page.locator("tbody tr").first()).toContainText("Pending");
      }
    }
    await page
      .getByRole("button", { name: /View picture/ })
      .first()
      .click();
    await expect(page.getByRole("dialog").getByRole("img")).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(page.getByRole("dialog")).toHaveCount(0);
    expect(issues).toEqual([]);
  });
}

async function tabTo(page: Page, locator: Locator, reverse = false) {
  await expect(locator).toBeVisible();
  for (let i = 0; i < 45; i++) {
    if (await locator.evaluate((el) => el === document.activeElement)) return;
    await page.keyboard.press(reverse ? "Shift+Tab" : "Tab");
  }
  await expect(locator).toBeFocused();
}

for (const width of [1440, 390]) {
  test("A4 keyboard only, including kiosk changes at " + width, async ({ page }) => {
    await page.setViewportSize({ width, height: 900 });
    const press = (key = "Enter") => page.keyboard.press(key);
    const activate = async (locator: Locator, reverse = false) => {
      await tabTo(page, locator, reverse);
      await press();
    };
    await page.goto("/");
    await activate(signIn(page));
    await expect(page.locator("h1")).toHaveText("Overview");
    await tabTo(page, page.getByRole("group").getByRole("button").first());
    await expect(page.locator(".tooltip")).toBeVisible();
    await press("Escape");
    await expect(page.locator(".tooltip")).toHaveCount(0);
    if (width === 390) await activate(button(page, "Open menu"), true);
    await activate(page.getByRole("link", { name: "Kiosks", exact: true }), width > 390);
    await expect(page.getByText(/Only SFG-KIOSK-001 can take demo payments/)).toBeVisible();
    await activate(button(page, "Add kiosk"));
    const dialog = page.getByRole("dialog");
    const fill = async (name: string, value: string) => {
      await tabTo(page, dialog.getByLabel(name));
      await press("Control+a");
      await page.keyboard.type(value);
    };
    await expect(dialog).toContainText("cannot take payments");
    await fill("Kiosk name", "Test kiosk");
    await fill("Merchant", "Demo market");
    await fill("Location", "Sibu");
    await fill("Latitude", "91");
    await fill("Longitude", "111.2");
    await activate(dialog.getByRole("button", { name: "Add kiosk" }));
    await expect(dialog.getByLabel("Latitude")).toBeFocused();
    await fill("Latitude", "2.15");
    await press();
    const toggle = page.getByRole("switch", { name: "Active Test kiosk" });
    await expect(toggle).not.toBeChecked();
    await activate(toggle);
    await expect(toggle).toBeChecked();
    await activate(button(page, "Edit Test kiosk"), true);
    await fill("Longitude", "111.9");
    await press();
    await expect(page.getByText("2.15, 111.9")).toBeVisible();
    await expect(toggle).toBeChecked();
    await activate(toggle);
    await expect(dialog).toContainText("Test kiosk");
    await press("Escape");
    await expect(toggle).toBeFocused();
    await expect(toggle).toBeChecked();
    await press("Space");
    await activate(button(page, "Switch off"));
    await expect(toggle).not.toBeChecked();
    await page.reload();
    await expect(toggle).not.toBeChecked();
    await expect(page.getByText("2.15, 111.9")).toBeVisible();
    if (width === 390) await activate(button(page, "Open menu"), true);
    await activate(button(page, "Sign out"), true);
    await expect(signIn(page)).toBeVisible();
  });
}

test("read error can be retried and storage failure never fakes a successful write", async ({ page }) => {
  await page.goto("/#/kiosks");
  await signIn(page).click();
  const toggle = page.getByRole("switch", { name: "Active UTC Kuching" });
  await expect(toggle).toBeChecked();
  await page.evaluate(() => {
    Storage.prototype.setItem = () => {
      throw Error();
    };
  });
  await toggle.click();
  await button(page, "Switch off").click();
  await expect(page.getByRole("alert")).toBeVisible();
  await button(page, "Cancel").click();
  await expect(toggle).toBeChecked();
  await page.evaluate(() => {
    const original = Storage.prototype.getItem;
    Storage.prototype.getItem = function () {
      Storage.prototype.getItem = original;
      throw Error();
    };
  });
  await button(page, "Refresh").click();
  await expect(page.getByRole("alert")).toContainText("Couldn’t load kiosks");
  await button(page, "Try again").click();
  await expect(toggle).toBeChecked();
});

test("keyboard navigation reaches each list, opens a picture and restores focus", async ({ page }) => {
  await page.goto("/");
  await tabTo(page, signIn(page));
  await page.keyboard.press("Enter");
  for (const name of ["Users", "Kiosks", "Payments", "Audit log", "Profile pictures"]) {
    await tabTo(page, page.getByRole("link", { name, exact: true }), true);
    await page.keyboard.press("Enter");
    await expect(page.locator("h1")).toHaveText(name);
    await tabTo(page, page.getByRole("searchbox"));
    await page.keyboard.type("nothing");
    await tabTo(page, button(page, "Clear filters"));
    await page.keyboard.press("Enter");
    await expect(page.getByRole("searchbox")).toHaveValue("");
  }
  const picture = page.getByRole("button", { name: /View picture/ }).first();
  await tabTo(page, picture);
  await page.keyboard.press("Enter");
  await expect(page.getByRole("dialog")).toBeVisible();
  await page.keyboard.press("Escape");
  await expect(picture).toBeFocused();
});

test("A1 non-admin sees the exact denial and no protected content", async ({ page }) => {
  await page.setViewportSize({ width: 1440, height: 1000 });
  await page.goto("/#/users");
  await button(page, "Try non-admin account").click();
  await expect(page.getByRole("alert")).toHaveText("This account is not an admin.");
  await expect(page.locator("nav, table, .metrics, .gallery")).toHaveCount(0);
  if (process.env.CAPTURE_DIR) await page.screenshot({ path: process.env.CAPTURE_DIR + "/A1-denied.png" });
  await page.reload();
  await expect(signIn(page)).toBeVisible();
  await expect(page.locator("table")).toHaveCount(0);
});

test("A2 dashboard, A3 confirmed suspension and reactivation, A6 audit trail", async ({ page }) => {
  await page.setViewportSize({ width: 1440, height: 1000 });
  await page.goto("/");
  await signIn(page).click();
  await expect(page.locator(".metric strong")).toHaveText(["248", "451", "36", "RM 182.25"]);
  await expect(page.locator(".summary b")).toHaveText(["182", "50", "16", "198"]);
  const visit = (name: string) => page.getByRole("link", { name, exact: true }).click();
  await visit("Users");
  const row = page.locator("tbody tr").first();
  await expect(row.getByRole("img")).toBeVisible();
  await expect(page.locator("tbody tr").nth(1).locator("img")).toHaveCount(0);
  await button(page, "Suspend USR-1248").click();
  if (process.env.CAPTURE_DIR) await page.screenshot({ path: process.env.CAPTURE_DIR + "/A3-confirm.png" });
  await button(page, "Cancel").click();
  await expect(row).toContainText("Active");
  await button(page, "Suspend USR-1248").click();
  await button(page, "Suspend").click();
  await expect(row).toContainText("Suspended");
  await visit("Audit log");
  await expect(row).toContainText("ADMIN_PROFILE_STATE_CHANGED");
  await expect(row).toContainText("USR-1248");
  if (process.env.CAPTURE_DIR) await page.screenshot({ path: process.env.CAPTURE_DIR + "/A6-event.png" });
  await visit("Overview");
  await expect(page.locator(".summary b")).toHaveText(["181", "50", "17", "198"]);
  await visit("Users");
  await button(page, "Reactivate USR-1248").click();
  await expect(page.getByRole("dialog")).toContainText("Reactivate account?");
  await button(page, "Reactivate").click();
  await expect(row).toContainText("Active");
  await visit("Audit log");
  await expect(page.locator("tbody tr").filter({ hasText: "USR-1248" })).toHaveCount(2);
});

test("A3 explains a refused reactivation when the account changed during confirmation", async ({ page }) => {
  await page.goto("/#/users");
  await signIn(page).click();
  await button(page, "Suspend USR-1248").click();
  await button(page, "Suspend").click();
  await button(page, "Reactivate USR-1248").click();
  // Simulate another operator restoring the account before this confirmation.
  await page.evaluate(() => sessionStorage.removeItem("sfg-admin.demo.changes.v2"));
  await button(page, "Reactivate").click();
  await expect(page.getByRole("alert")).toContainText("This account can’t be reactivated.");
  await expect(page.getByRole("dialog")).not.toContainText("profile_not_reactivatable");
});

test("A5 CSV matches filters on all pages, including both boundary dates", async ({ page }) => {
  await page.setViewportSize({ width: 1440, height: 1000 });
  await page.goto("/#/payments");
  await signIn(page).click();
  async function csv(count: number) {
    const download = page.waitForEvent("download");
    await button(page, "Export CSV (" + count + ")").click();
    const file = await download;
    if (count === 7 && process.env.CAPTURE_DIR) {
      await file.saveAs(process.env.CAPTURE_DIR + "/A5-purchases.csv");
      await page.mouse.move(0, 0);
      await page.screenshot({ path: process.env.CAPTURE_DIR + "/A5-purchases.png", fullPage: true });
    }
    const stream = await file.createReadStream();
    const chunks: Buffer[] = [];
    for await (const chunk of stream) chunks.push(chunk);
    const [header, ...records] = Buffer.concat(chunks).toString().trimEnd().split("\r\n");
    expect(header).toContain("Reference");
    expect(records).toHaveLength(count);
    return records;
  }
  const all = await csv(451);
  await expect(page.locator("tbody tr").first()).toContainText("10:45 AM");
  expect(all[0]).toContain("2027-01-01T10:45:00.000+08:00");
  await page.getByLabel("Filter by type").selectOption("purchase");
  await page.getByLabel("From", { exact: true }).fill("2027-01-01");
  await page.getByLabel("Through").fill("2027-01-03");
  await expect(page.locator("tbody tr")).toHaveCount(7);
  const rows = await csv(7);
  const references = await page.locator("tbody th").allTextContents();
  expect(rows.map((line) => line.split('"')[1])).toEqual(references);
  await page.getByLabel("Filter by status").selectOption("Completed");
  expect((await csv(5)).every((row) => row.includes('"Completed"'))).toBe(true);
  await page.getByRole("searchbox").fill("PAY-1042");
  expect((await csv(1))[0]).toContain("PAY-1042");
  await page.getByLabel("Through").fill("2026-12-31");
  await expect(page.getByRole("alert")).toBeVisible();
  await expect(page.getByText(/Export CSV/)).toHaveCount(0);
});
