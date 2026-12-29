// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("58mm / 80mm Thermal Receipt & Comanda", () => {
  test("renders order thermal ticket, toggles 58mm/80mm, and links from Factura C", async ({ page }) => {
    const errors = trackErrors(page);

    await signUpMerchant(page);
    await page.goto("/");

    // Complete a quick cash sale
    await page.locator('[data-testid="amount-input"], input[name="order[amount]"]').first().fill("1250");
    const cashReceived = page.locator('input[name="order[cash_received]"]');
    if (await cashReceived.isVisible()) {
      await cashReceived.fill("2000");
    }
    await page.locator('button[type="submit"], input[type="submit"]').first().click();

    await expect(page.getByTestId("order-thermal-link")).toBeVisible();
    await page.getByTestId("order-thermal-link").click();

    await expect(page).toHaveURL(/\/orders\/\d+\/thermal/);
    await expectNoHorizontalOverflow(page);
    await expect(page.getByTestId("thermal-sheet")).toContainText("COMANDA / TICKET");
    await expect(page.getByTestId("thermal-rawbt-link")).toHaveAttribute("href", /^rawbt:base64,/);

    // Switch to 80mm
    await page.getByTestId("thermal-width-80").click();
    await expect(page).toHaveURL(/width=80/);
    await expect(page.getByTestId("thermal-print-btn")).toContainText("80mm");
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });
});
