// @ts-check
const { test, expect } = require("@playwright/test");
const { uniqueId, trackErrors, signUpMerchant } = require("./helpers");

test.describe("Multi-Tenancy Store Isolation", () => {
  test("Store B cannot see Store A products or access Store A orders", async ({ page }) => {
    const errors = trackErrors(page);

    // 1. Sign up Store A, create a unique product, and generate a QR order
    await signUpMerchant(page, { comercio: `Tienda Alpha ${uniqueId()}` });

    const secretProductName = `Producto Privado ${uniqueId()}`;
    await page.goto("/products/new");
    await page.fill("#product_name", secretProductName);
    await page.fill("#product_price", "999.00");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);
    const storeAProductUrl = page.url();

    await page.goto("/");
    await page.fill("#order_qr_amount", "777.00");
    await page.getByRole("button", { name: "Generar Código QR" }).click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    const storeAOrderUrl = page.url();

    // 2. Log out and sign up Store B
    await page.getByRole("link", { name: "Salir" }).click();
    await expect(page).toHaveURL(/\/login$/);
    await signUpMerchant(page, { comercio: `Tienda Beta ${uniqueId()}` });

    // 3. Store B sees an empty product list (not Store A's product)
    await page.getByRole("link", { name: "Productos" }).click();
    await expect(page).toHaveURL(/\/products$/);
    await expect(page.locator("main")).not.toContainText(secretProductName);

    // 4. Direct access to Store A's product and order URLs returns 404
    const productResp = await page.request.get(storeAProductUrl);
    expect(productResp.status()).toBe(404);

    const orderResp = await page.request.get(storeAOrderUrl);
    expect(orderResp.status()).toBe(404);

    expect(errors).toEqual([]);
  });
});
