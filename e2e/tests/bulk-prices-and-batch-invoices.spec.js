// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Bulk Inflation Price Update & Batch CSV Invoices", () => {
  test("adjusts catalog prices by percentage and batch-emits Facturas C from CSV", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // 1. Create a product ($1000) and apply +10% inflation bump
    await page.goto("/products/new");
    await page.fill("#product_name", "Aceite Girasol");
    await page.fill("#product_price", "1000");
    await page.fill("#product_stock_quantity", "5");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);

    await page.goto("/products");
    await expectNoHorizontalOverflow(page);
    await page.getByTestId("bulk-price-toggle").click();
    await page.fill("#bulk_percent", "10");
    page.once("dialog", (dialog) => dialog.accept());
    await page.getByTestId("bulk-price-submit").click();
    await expect(page.locator("#flash_notice")).toContainText("Precios actualizados");
    await expect(page.locator("main")).toContainText("1100.00");

    // 2. Configure Fiscal CUIT & batch-emit 2 Facturas C via CSV
    await page.goto("/fiscal");
    await page.fill("#store_cuit", "20-30123456-3");
    await page.getByRole("button", { name: /Guardar configuración/i }).click();
    await expect(page.locator("#flash_notice")).toContainText("Configuración fiscal");

    await page.goto("/invoices");
    await page.getByTestId("batch-import-link").click();
    await expect(page).toHaveURL(/\/invoices\/batch_import$/);
    await expectNoHorizontalOverflow(page);

    await page.fill("#csv_text", "monto,doc_numero,nombre\n12500,35111222,Camila Pérez\n8900,,Consumidor Final");
    await page.getByTestId("batch-import-submit").click();

    await expect(page).toHaveURL(/\/invoices$/);
    await expect(page.locator("#flash_notice")).toContainText("2 Facturas C");
    await expect(page.locator("main")).toContainText("Camila Pérez");

    expect(errors).toEqual([]);
  });
});
