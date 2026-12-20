// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Factura Digital C (ARCA Mock) & Printable /factura/:token", () => {
  test("emits Factura C from approved sale with CAE, official ARCA QR, WhatsApp link, and printable view", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // 1. Configure valid CUIT and Punto de Venta 2 on /fiscal
    await page.goto("/fiscal");
    await page.fill("#store_cuit", "20-30123456-3");
    await page.fill("#store_punto_de_venta", "2");
    await page.getByRole("button", { name: "Guardar configuración fiscal" }).click();
    await expect(page.locator("#flash_notice")).toContainText("Configuración fiscal actualizada");

    // 2. Create a product and ring up a Cash sale in Caja
    await page.goto("/products/new");
    await page.fill("#product_name", "Yerba Orgánica");
    await page.fill("#product_price", "3200.00");
    await page.fill("#product_stock_quantity", "5");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);

    await page.getByRole("link", { name: "Caja" }).click();
    await page.locator('[data-cart-target="tile"]', { hasText: "Yerba Orgánica" }).click();
    await page.locator('[data-cart-target="submitBtn"]').click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);

    // 3. Emit Factura C in 1 tap from the LCD receipt
    await page.getByRole("button", { name: "Emitir Factura C" }).click();
    await expect(page).toHaveURL(/\/invoices\/\d+$/);
    await expectNoHorizontalOverflow(page);

    await expect(page.locator('[data-testid="invoice-number"]')).toHaveText("0002-00000001");
    await expect(page.locator('[data-testid="invoice-total"]')).toHaveText("$3200.00");
    await expect(page.locator('[data-testid="invoice-cae"]')).toHaveText(/^\d{14}$/);
    await expect(page.locator("main svg").first()).toBeVisible();

    const waHref = await page.getByRole("link", { name: "Enviar Factura por WhatsApp" }).getAttribute("href");
    expect(waHref).toMatch(/^https:\/\/wa\.me\/.*factura/);

    // 4. Open public printable /factura/:token view
    await page.getByRole("link", { name: /Ver vista pública/ }).click();
    await expect(page).toHaveURL(/\/factura\/.+/);
    await expectNoHorizontalOverflow(page);
    await expect(page.locator('[data-testid="invoice-number"]')).toHaveText("0002-00000001");
    await expect(page.locator("main svg").first()).toBeVisible();

    // 5. Verify /sales shows Monotributo pill and FC invoice badge
    await page.goto("/sales");
    await expectNoHorizontalOverflow(page);
    await expect(page.locator('[data-testid="sales-monotributo-pill"]')).toBeVisible();
    await expect(page.locator('[data-testid="order-invoice-badge"]')).toHaveText("FC 0002-00000001");

    // 6. Click FC badge -> Emit Nota de Crédito C -> verify associated invoice & rolling 12m drops back to $0.00
    await page.locator('[data-testid="order-invoice-badge"]').click();
    await expect(page).toHaveURL(/\/invoices\/\d+$/);

    page.once("dialog", (dialog) => dialog.accept());
    await page.getByRole("button", { name: "Emitir Nota de Crédito C" }).click();
    await expect(page.locator('[data-testid="associated-invoice"]')).toContainText("Factura C 0002-00000001");
    await expect(page.locator('[data-testid="invoice-cae"]')).toHaveText(/^\d{14}$/);

    await page.goto("/sales");
    await expect(page.locator('[data-testid="order-credit-note-badge"]')).toHaveText("NC 0002-00000001");

    await page.goto("/fiscal");
    await expect(page.locator('[data-testid="rolling-12m-total"]')).toHaveText("$0.00");

    expect(errors).toEqual([]);
  });
});
