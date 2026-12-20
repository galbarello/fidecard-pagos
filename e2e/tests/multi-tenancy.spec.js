// @ts-check
const { test, expect } = require("@playwright/test");
const { uniqueId, trackErrors, signUpMerchant } = require("./helpers");

test.describe("Multi-Tenancy Store Isolation", () => {
  test("Store B cannot see Store A cards or access Store A orders", async ({ page }) => {
    const errors = trackErrors(page);

    // 1. Sign up Store A, register a unique card, and generate a QR order
    await signUpMerchant(page, { comercio: `Tienda Alpha ${uniqueId()}` });

    const secretCardNumber = uniqueId().slice(-8);
    await page.goto("/cards/new");
    await page.fill("#card_card_number", secretCardNumber);
    await page.fill("#card_first_name", "TitularAlpha");
    await page.fill("#card_last_name", "Privado");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/cards\/\d+$/);
    const storeACardUrl = page.url();

    await page.goto("/");
    await page.fill("#order_qr_amount", "777.00");
    await page.getByRole("button", { name: "Generar Código QR" }).click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    const storeAOrderUrl = page.url();

    // 2. Log out and sign up Store B
    await page.getByRole("link", { name: "Salir" }).click();
    await expect(page).toHaveURL(/\/login$/);
    await signUpMerchant(page, { comercio: `Tienda Beta ${uniqueId()}` });

    // 3. Store B sees an empty card list (not Store A's card)
    await page.getByRole("link", { name: "Tarjetas" }).click();
    await expect(page).toHaveURL(/\/cards$/);
    await expect(page.locator("main")).not.toContainText(secretCardNumber);
    await expect(page.locator("main")).not.toContainText("TitularAlpha");

    // 4. Direct access to Store A's card and order URLs returns 404
    const cardResp = await page.request.get(storeACardUrl);
    expect(cardResp.status()).toBe(404);

    const orderResp = await page.request.get(storeAOrderUrl);
    expect(orderResp.status()).toBe(404);

    expect(errors).toEqual([]);
  });
});
