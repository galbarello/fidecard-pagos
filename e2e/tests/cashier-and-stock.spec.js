// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Mobile Cashier (Caja) & Stock Management", () => {
  test("scans product into cart, calculates cash change, deducts stock, and restocks", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    const ean = `779${Date.now().toString().slice(-10)}`;

    // 1. Create a product with stock = 3 and price = 1500.00
    await page.goto("/products/new");
    await page.fill("#product_ean", ean);
    await page.fill("#product_name", "Coca Cola 1.5L");
    await page.fill("#product_price", "1500.00");
    await page.fill("#product_stock_quantity", "3");
    await page.fill("#product_min_stock_threshold", "2");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);

    // 2. Open Caja (/cashier) and scan EAN into live cart via scanner modal
    await page.getByRole("link", { name: "Caja" }).click();
    await expect(page).toHaveURL(/\/cashier$/);
    await expectNoHorizontalOverflow(page);

    await page.getByRole("button", { name: "Escanear" }).click();
    const modal = page.locator('[data-barcode-scanner-target="modal"]');
    await expect(modal).toBeVisible();
    await modal.locator('[data-barcode-scanner-target="manualInput"]').fill(ean);
    await modal.getByRole("button", { name: "Usar" }).click();

    // Increment quantity to 2 ($3000.00)
    await expect(page.locator('[data-cart-target="total"]')).toHaveText("$1500.00");
    await page.getByRole("button", { name: "Agregar uno" }).click();
    await expect(page.locator('[data-cart-target="total"]')).toHaveText("$3000.00");

    // Tap +$5000 bill and verify live vuelto = $2000.00
    await page.getByRole("button", { name: "+$5000" }).click();
    await expect(page.locator('[data-cart-target="changeOutput"]')).toHaveText("Vuelto: $2000.00");

    // Complete Cash checkout -> itemized LCD receipt
    await page.getByRole("button", { name: "Cobrar en Efectivo" }).click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expect(page.locator("main")).toContainText("Transacción Aprobada");
    await expect(page.locator(".lcddisplay")).toContainText("2x Coca Cola 1.5L");
    await expect(page.locator(".lcddisplay")).toContainText("$2000.00");
    await expectNoHorizontalOverflow(page);

    // 3. Visit Stock (/stock): stock should be 1 (low stock alert!)
    await page.getByRole("link", { name: "Stock" }).click();
    await expect(page).toHaveURL(/\/stock$/);
    await expect(page.locator("main")).toContainText("Alertas de bajo stock");
    const productRow = page.locator("article", { hasText: "Coca Cola 1.5L" });
    await expect(productRow).toContainText("1 u.");

    // Tap +10 restock button -> stock becomes 11 u.
    await productRow.getByRole("button", { name: "+10" }).click();
    await expect(page.locator("article", { hasText: "Coca Cola 1.5L" })).toContainText("11 u.");
    await expect(page.locator("main")).toContainText("restock");
    await expect(page.locator("main")).toContainText("sale");
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });
});
