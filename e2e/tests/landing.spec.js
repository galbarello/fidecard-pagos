// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow } = require("./helpers");

test.describe("Commercial Landing Page (/hola & /precios)", () => {
  test("renders Argentine pitch, sensible ARS pricing, and launches 1-click Demo cleanly", async ({ page }) => {
    const errors = trackErrors(page);

    await page.goto("/hola");
    await expectNoHorizontalOverflow(page);
    await expect(page.locator("h1")).toContainText("Tu caja, tus cobros");
    await expect(page.locator('[data-testid="pricing-recommended"]')).toContainText("$14.900");

    // 1-click Demo CTA launches straight into /demo
    await page.locator('[data-testid="landing-demo-cta"]').click();
    await expect(page).toHaveURL(/\/demo$/);
    await expect(page.locator('[data-testid="demo-mode-bar"]')).toBeVisible();

    expect(errors).toEqual([]);
  });
});
