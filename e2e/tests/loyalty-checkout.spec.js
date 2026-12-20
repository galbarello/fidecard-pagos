// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Cashier Loyalty Checkout, Accelerators & Point Redemption", () => {
  test("quick-registers customer in Caja, applies Cash 2x + quantity discount, redeems points, and prints receipt", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // 1. Add Cash 2x points preset + 3+ units 10% OFF preset on /loyalty
    await page.goto("/loyalty");
    await page.getByRole("button", { name: /Efectivo \/ Transferencia → 2x puntos/ }).click();
    await expect(page.locator("main")).toContainText("Efectivo / Transferencia 2x");
    await page.getByRole("button", { name: /Llevando 3\+ unidades → 10% OFF/ }).click();
    await expect(page.locator("main")).toContainText("3+ unidades 10% OFF");

    // 2. Create a product ($1000.00, stock 10)
    await page.goto("/products/new");
    await page.fill("#product_name", "Café Especial");
    await page.fill("#product_price", "1000.00");
    await page.fill("#product_stock_quantity", "10");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);

    // 3. Go to Caja (/cashier), quick-register customer with Instagram handle
    await page.getByRole("link", { name: "Caja" }).click();
    await expect(page).toHaveURL(/\/cashier$/);
    await expectNoHorizontalOverflow(page);

    await page.getByRole("button", { name: "+ Cliente rápido" }).click();
    await page.locator('[data-cart-target="quickName"]').fill("Valeria VIP");
    await page.locator('[data-cart-target="quickPhone"]').fill("+54 9 11 4444-3333");
    await page.locator('[data-cart-target="quickInstagram"]').fill("@valeria.vip");
    await page.getByRole("button", { name: "Guardar y asociar" }).click();
    await expect(page.locator('[data-cart-target="customerBanner"]')).toBeVisible();
    await expect(page.locator('[data-cart-target="customerName"]')).toContainText("Valeria VIP");

    // 4. Add 3x Café Especial ($3000 subtotal -> 10% OFF = $2700 net; Cash 2x = 54 pts!)
    await page.locator('[data-cart-target="tile"]', { hasText: "Café Especial" }).click();
    await page.getByRole("button", { name: "Agregar uno" }).click();
    await page.getByRole("button", { name: "Agregar uno" }).click();

    await expect(page.locator('[data-cart-target="discountLine"]')).toContainText("-$300.00");
    await expect(page.locator('[data-cart-target="total"]')).toHaveText("$2700.00");
    await expect(page.locator('[data-cart-target="loyaltySummary"]')).toContainText("+54 pts");

    // 5. Complete Cash checkout -> LCD receipt shows discount and +54 pts
    await page.locator('[data-cart-target="submitBtn"]').click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expect(page.locator(".lcddisplay")).toContainText("Descuento Fidelidad");
    await expect(page.locator(".lcddisplay")).toContainText("-$300.00");
    await expect(page.locator(".lcddisplay")).toContainText("Valeria VIP");
    await expect(page.locator(".lcddisplay")).toContainText("+54 pts");
    await expectNoHorizontalOverflow(page);

    // 6. Verify /sales attributes the order to Valeria VIP with discount & points
    await page.getByRole("link", { name: "Ventas" }).click();
    await expect(page.locator("main")).toContainText("Valeria VIP");
    await expect(page.locator("main")).toContainText("Desc. -$300.00");

    expect(errors).toEqual([]);
  });
});
