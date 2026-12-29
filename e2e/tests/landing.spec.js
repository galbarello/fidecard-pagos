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

    // Interactive iPhone Video Showcase tabs
    await expect(page.getByTestId("video-showcase-section")).toBeVisible();
    await expect(page.getByTestId("showcase-panel-caja")).toBeVisible();
    await page.getByTestId("showcase-tab-fidelidad").click();
    await expect(page.getByTestId("showcase-panel-fidelidad")).toBeVisible();
    await expect(page.getByTestId("showcase-panel-caja")).toBeHidden();
    await page.getByTestId("showcase-tab-fiscal").click();
    await expect(page.getByTestId("showcase-panel-fiscal")).toBeVisible();
    await expect(page.getByTestId("objection-pills")).toBeVisible();
    await expect(page.getByTestId("three-step-flow")).toBeVisible();
    await expect(page.getByTestId("gtm-tools-section")).toBeVisible();

    // 1-click Demo CTA launches straight into /demo
    await page.locator('[data-testid="landing-demo-cta"]').click();
    await expect(page).toHaveURL(/\/demo$/);
    await expect(page.locator('[data-testid="demo-mode-bar"]')).toBeVisible();

    expect(errors).toEqual([]);
  });

  test("renders /terminos publicly with zero horizontal overflow", async ({ page }) => {
    const errors = trackErrors(page);

    await page.goto("/terminos");
    await expectNoHorizontalOverflow(page);
    await expect(page.locator("h1")).toContainText("Términos y Condiciones de Uso");
    await expect(page.locator("body")).toContainText("verificá categorías y topes con tu contador");
    await expect(page.locator("body")).toContainText("República Argentina");

    expect(errors).toEqual([]);
  });
});
