// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Mobile PWA Installation (/hola#descargar, /instalar, /fidelidad/:code)", () => {
  test("institutional /hola#descargar and /instalar render install card and QR without overflow", async ({ page }) => {
    const errors = trackErrors(page);

    await page.goto("/hola");
    await expect(page.getByTestId("landing-download-section")).toBeVisible();
    const landingQr = page.getByTestId("landing-install-qr").locator("svg");
    await expect(landingQr).toBeVisible();
    const landingBox = await landingQr.boundingBox();
    expect(landingBox.width).toBeGreaterThanOrEqual(120);
    expect(landingBox.height).toBeGreaterThanOrEqual(120);
    await expectNoHorizontalOverflow(page);

    await page.goto("/instalar");
    await expect(page.getByTestId("pwa-install-card")).toBeVisible();
    const installQr = page.getByTestId("install-page-qr").locator("svg");
    await expect(installQr).toBeVisible();
    const installBox = await installQr.boundingBox();
    expect(installBox.width).toBeGreaterThanOrEqual(120);
    expect(installBox.height).toBeGreaterThanOrEqual(120);
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });

  test("customer loyalty card exposes per-card manifest and mobile install card", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await page.goto("/customers/new");
    await page.fill("#customer_name", "Cliente PWA");
    await page.fill("#customer_phone", "1155551234");
    await page.click('input[type="submit"]');

    await page.getByRole("link", { name: "Tarjeta digital" }).click();
    await expect(page).toHaveURL(/\/fidelidad\/.+/);

    const manifestHref = await page.locator('link[rel="manifest"]').getAttribute("href");
    expect(manifestHref).toMatch(/\/fidelidad\/.+\/manifest$/);
    await expect(page.getByTestId("pwa-install-card")).toBeVisible();
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });
});
