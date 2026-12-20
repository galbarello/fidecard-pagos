// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Bank & Wallet Transferencias (Alias / CVU)", () => {
  test("configures Alias/CVU in profile, charges via Transferencia in Caja, confirms receipt, and records in /sales", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // 1. Configure Alias & CVU in Profile
    await page.getByRole("link", { name: "Perfil" }).click();
    await expect(page).toHaveURL(/\/user\/edit$/);
    await page.fill("#store_transfer_alias", "mi.tienda.arg");
    await page.fill("#store_transfer_cvu", "0000003100099988877766");
    await page.fill("#store_transfer_holder_name", "Tienda Demo SAS");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/$/);

    // 2. Create a product ($2500.00, stock 4)
    await page.goto("/products/new");
    await page.fill("#product_name", "Mate Imperial");
    await page.fill("#product_price", "2500.00");
    await page.fill("#product_stock_quantity", "4");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);

    // 3. Charge via Transferencia in Caja
    await page.getByRole("link", { name: "Caja" }).click();
    await expect(page).toHaveURL(/\/cashier$/);
    await page.locator('[data-cart-target="tile"]', { hasText: "Mate Imperial" }).click();
    await page.locator('button[data-provider="transfer"]').click();
    await page.locator('[data-cart-target="submitBtn"]').click();

    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expectNoHorizontalOverflow(page);

    // Verify Alias, CVU, WhatsApp share button, and Copy button
    await expect(page.locator('[data-testid="transfer-alias"]')).toHaveText("mi.tienda.arg");
    await expect(page.locator('[data-testid="transfer-cvu"]')).toHaveText("0000003100099988877766");
    const waHref = await page.getByRole("link", { name: "Compartir por WhatsApp" }).getAttribute("href");
    expect(waHref).toMatch(/^https:\/\/wa\.me\/\?text=/);
    await expect(page.getByRole("button", { name: "Copiar Alias / CVU" })).toBeVisible();

    // 4. Confirm transfer receipt -> approved LCD receipt
    await page.fill("#transfer_reference", "TRF-9021");
    await page.getByRole("button", { name: "Confirmar transferencia recibida" }).click();
    await expect(page.locator("main")).toContainText("Transacción Aprobada");
    await expect(page.locator(".lcddisplay")).toContainText("1x Mate Imperial");
    await expectNoHorizontalOverflow(page);

    // 5. Daily register (/sales) records Transferencia breakdown
    await page.getByRole("link", { name: "Ventas" }).click();
    await expect(page).toHaveURL(/\/sales$/);
    await expect(page.locator('[data-testid="breakdown-transfer"]')).toContainText("$2500.00");

    expect(errors).toEqual([]);
  });
});
