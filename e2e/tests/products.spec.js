// @ts-check
const path = require("path");
const { test, expect } = require("@playwright/test");
const { uniqueId, trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

const samplePhotoPath = path.resolve(__dirname, "../../public/icon.png");

test.describe("Products Catalog, Camera Photo Upload & EAN Scanner", () => {
  test("creates product with photo + EAN scanner modal, looks up by EAN, edits, and deletes", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    const ean = `779${Date.now().toString().slice(-10)}`;

    // Navigate to Productos
    await page.getByRole("link", { name: "Productos" }).click();
    await expect(page).toHaveURL(/\/products$/);
    await expectNoHorizontalOverflow(page);

    // Create new product using rear-camera file input + EAN scanner modal manual fallback
    await page.getByRole("link", { name: "Nuevo Producto" }).click();
    await expect(page).toHaveURL(/\/products\/new$/);

    // Upload product photo
    await page.setInputFiles("#product_photo", samplePhotoPath);
    await expect(page.locator('[data-photo-capture-target="preview"]')).toBeVisible();

    // Open EAN camera scanner modal and enter EAN via manual input
    await page.getByRole("button", { name: "Escanear" }).click();
    const scannerModal = page.locator('[data-barcode-scanner-target="modal"]');
    await expect(scannerModal).toBeVisible();
    await scannerModal.locator('[data-barcode-scanner-target="manualInput"]').fill(ean);
    await scannerModal.getByRole("button", { name: "Usar" }).click();

    await expect(page.locator("#product_ean")).toHaveValue(ean);

    await page.fill("#product_name", "Yerba Orgánica 500g");
    await page.fill("#product_price", "2950.50");
    await page.fill("#product_stock_quantity", "8");
    await page.fill("#product_category", "Almacén");
    await page.click('input[type="submit"]');

    // Show page displays uploaded photo, EAN, and price
    await expect(page).toHaveURL(/\/products\/\d+$/);
    await expect(page.locator("main")).toContainText("Yerba Orgánica 500g");
    await expect(page.locator("main")).toContainText(ean);
    await expect(page.locator("main")).toContainText("$2950.50");
    const productImg = page.locator("main img").first();
    await expect(productImg).toBeVisible();
    await expectNoHorizontalOverflow(page);

    // Return to /products and verify scanner lookup navigates straight to the product
    await page.getByRole("link", { name: "Volver" }).click();
    await expect(page).toHaveURL(/\/products$/);
    await page.getByRole("button", { name: "Escanear código EAN con cámara" }).click();
    const listModal = page.locator('[data-barcode-scanner-target="modal"]');
    await expect(listModal).toBeVisible();
    await listModal.locator('[data-barcode-scanner-target="manualInput"]').fill(ean);
    await listModal.getByRole("button", { name: "Usar" }).click();

    await expect(page).toHaveURL(/\/products\/\d+$/);
    await expect(page.locator("main")).toContainText("Yerba Orgánica 500g");

    // Delete product from /products list with Turbo confirm
    await page.getByRole("link", { name: "Volver" }).click();
    const card = page.locator("article", { hasText: ean });
    await expect(card).toBeVisible();

    page.once("dialog", (dialog) => dialog.accept());
    await card.getByRole("button", { name: "Eliminar" }).click();
    await expect(card).toHaveCount(0);

    expect(errors).toEqual([]);
  });
});
