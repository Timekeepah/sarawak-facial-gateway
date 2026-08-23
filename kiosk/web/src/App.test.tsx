import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import App from "./App";

describe("accessible kiosk shell", () => {
  it("renders the accessible welcome and assisted-service route", () => {
    const html = renderToStaticMarkup(<App />);
    expect(html).toContain("Start verification");
    expect(html).toContain("face alone never grants access");
    expect(html).toContain("assisted service");
    expect(html).toContain("Help");
  });
});
