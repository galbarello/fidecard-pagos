// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow } = require("./helpers");

test.describe("Interactive Full Demo Mode (/demo)", () => {
  test("launches 1-click Demo from /login, navigates seeded features, and resets cleanly", async ({ page }) => {
    const errors = trackErrors(page);

    await page.goto("/login");
    await expectNoHorizontalOverflow(page);
    await page.locator('[data-testid="start-demo-btn"]').click();

    await expect(page).toHaveURL(/\/demo$/);
    await expectNoHorizontalOverflow(page);
    await expect(page.locator('[data-testid="demo-mode-bar"]')).toBeVisible();
    await expect(page.locator("main")).toContainText("Almacén & Café Palermo");

    // Verify seeded /sales has Monotributo pill + FC/NC badges
    await page.goto("/sales");
    await expectNoHorizontalOverflow(page);
    await expect(page.locator('[data-testid="sales-monotributo-pill"]')).toBeVisible();
    await expect(page.locator('[data-testid="order-invoice-badge"]').first()).toBeVisible();

    // Verify seeded /fiscal shows preventive warning
    await page.goto("/fiscal");
    await expect(page.locator('[data-testid="monotributo-alert"]')).toContainText("Aviso preventivo");

    // Reset demo data in 1 tap from /demo
    await page.goto("/demo");
    await page.locator('[data-testid="demo-reset-btn"]').click();
    await expect(page.locator("#flash_notice")).toContainText("Datos de la Demo reiniciados");

    expect(errors).toEqual([]);
  });
});
