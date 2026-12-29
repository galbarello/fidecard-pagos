// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant, uniqueId } = require("./helpers");

test.describe("Multi-User Cashier Management", () => {
  test("owner creates a cashier, cashier logs in with restricted access, and owner disables them", async ({ page }) => {
    const errors = trackErrors(page);
    const cashierUsername = `cajero_${uniqueId()}`;

    const owner = await signUpMerchant(page);
    await page.goto("/user/edit");
    await expectNoHorizontalOverflow(page);

    await expect(page.getByTestId("cashiers-section")).toBeVisible();
    await page.getByTestId("new-cashier-form").locator('input[name="cashier[nombre]"]').fill("Sofía Caja");
    await page.getByTestId("new-cashier-form").locator('input[name="cashier[username]"]').fill(cashierUsername);
    await page.getByTestId("new-cashier-form").locator('input[name="cashier[email]"]').fill(`${cashierUsername}@comercio.test`);
    await page.getByTestId("new-cashier-form").locator('input[name="cashier[password]"]').fill("caja1234");
    await page.getByTestId("create-cashier-submit").click();

    await expect(page.locator("#flash_notice")).toContainText(cashierUsername);

    // Log out and sign in as the new cashier
    await page.goto("/logout");
    await page.goto("/login");
    await page.locator('input[name="login"]').fill(cashierUsername);
    await page.locator('input[name="password"]').fill("caja1234");
    await page.locator('input[type="submit"], button[type="submit"]').first().click();

    await expect(page).toHaveURL(/\/$/);
    await expect(page.locator("header")).toContainText("Cajero");

    // Cashier can open Caja POS
    await page.goto("/cashier");
    await expect(page).toHaveURL(/\/cashier$/);

    // Cashier is blocked from owner-only /fiscal
    await page.goto("/fiscal");
    await expect(page).toHaveURL(/\/$/);
    await expect(page.locator("#flash_alert")).toContainText("Solo el titular del comercio");

    // Log back in as owner and disable the cashier
    await page.goto("/logout");
    await page.goto("/login");
    await page.locator('input[name="login"]').fill(owner.username);
    await page.locator('input[name="password"]').fill(owner.password);
    await page.locator('input[type="submit"], button[type="submit"]').first().click();
    await expect(page).toHaveURL(/\/$/);
    await page.goto("/user/edit");
    const disableBtn = page.locator('[data-testid^="disable-cashier-"]').first();
    page.once("dialog", (dialog) => dialog.accept());
    await disableBtn.click();
    await expect(page.locator("#flash_notice")).toContainText("deshabilitado");

    expect(errors).toEqual([]);
  });
});
