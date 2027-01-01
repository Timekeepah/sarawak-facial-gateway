import { test, expect, type Page, type Locator } from "@playwright/test";

const screens = [
  ["desktop", 1487, 1058],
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
    await page.getByLabel("Payment period").selectOption("14");
    await expect(page.getByRole("group").getByRole("button")).toHaveCount(14);
    for (const [name, file] of [
      ["Users", "users"],
      ["Kiosks", "kiosks"],
      ["Payments", "payments"],
      ["Profile pictures", "pictures"],
    ]) {
      if (width <= 1100) await button(page, "Open menu").click();
      await page.getByRole("link", { name, exact: true }).click();
      await expect(page).toHaveURL("/#/" + file);
      await expect(page.getByRole("searchbox")).toBeVisible();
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
  test("keyboard only, including kiosk changes at " + width, async ({ page }) => {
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
    await activate(button(page, "Add kiosk"));
    const dialog = page.getByRole("dialog");
    const fill = async (name: string, value: string) => {
      await tabTo(page, dialog.getByLabel(name));
      await press("Control+a");
      await page.keyboard.type(value);
    };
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
  for (const name of ["Users", "Kiosks", "Payments", "Profile pictures"]) {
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
