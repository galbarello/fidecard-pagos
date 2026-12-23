// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Billing, Entitlements & Mercado Pago Upgrade (/billing)", () => {
  test("new merchant starts on Comercio trial, downgrades to Barrio (locked), and upgrades via Mercado Pago mock", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await page.goto("/billing");
    await expect(page.getByTestId("current-plan-name")).toContainText("Plan Comercio");
    await expect(page.getByTestId("trial-badge")).toBeVisible();
    await expectNoHorizontalOverflow(page);

    // Downgrade to Barrio ($0)
    page.once("dialog", (dialog) => dialog.accept());
    await page.getByTestId("downgrade-barrio").click();
    await expect(page.getByTestId("current-plan-name")).toContainText("Plan Barrio");
    await expect(page.getByTestId("monthly-invoice-usage")).toContainText("0 / 10");

    // Verify Barrio locks Loyalty & CSV Export
    await page.goto("/loyalty");
    await expect(page.getByTestId("loyalty-locked-banner")).toBeVisible();

    await page.goto("/invoices");
    await expect(page.getByTestId("export-invoices-locked")).toBeVisible();
    await expect(page.getByTestId("invoices-quota-banner")).toContainText("0 / 10");

    // Upgrade back to Plan Comercio via Mercado Pago Mock Checkout
    await page.goto("/billing");
    await page.getByTestId("checkout-comercio").click();
    await expect(page.getByTestId("mock-billing-checkout")).toBeVisible();

    await page.getByTestId("mock-approve-billing").click();
    await expect(page.getByTestId("current-plan-name")).toContainText("Plan Comercio");
    await expect(page.locator("#flash_notice")).toContainText("Pago acreditado");

    // Verify Loyalty is unlocked again
    await page.goto("/loyalty");
    await expect(page.getByTestId("loyalty-locked-banner")).toHaveCount(0);

    expect(errors).toEqual([]);
  });
});
