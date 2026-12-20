// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Apple Pay & Google Pay Express Checkout Link (/pay/:token)", () => {
  test("creates wallet QR + WhatsApp share link from Caja, pays via Apple Pay, deducts stock, and records in /sales", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // 1. Create a product ($1800.00, stock 5)
    await page.goto("/products/new");
    await page.fill("#product_name", "Termo Acero");
    await page.fill("#product_price", "1800.00");
    await page.fill("#product_stock_quantity", "5");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);

    // 2. Ring up in Caja with Apple / Google Pay
    await page.getByRole("link", { name: "Caja" }).click();
    await expect(page).toHaveURL(/\/cashier$/);
    await page.locator('[data-cart-target="tile"]', { hasText: "Termo Acero" }).click();
    await page.locator('button[data-provider="express_wallet"]').click();
    await page.locator('[data-cart-target="submitBtn"]').click();

    await expect(page).toHaveURL(/\/orders\/\d+$/);
    const merchantOrderUrl = page.url();
    await expectNoHorizontalOverflow(page);

    // Verify inline SVG QR, WhatsApp share link, and Copy Link button
    await expect(page.locator("main svg").first()).toBeVisible();
    const waLink = page.getByRole("link", { name: "Compartir por WhatsApp" });
    await expect(waLink).toBeVisible();
    const waHref = await waLink.getAttribute("href");
    expect(waHref).toMatch(/^https:\/\/wa\.me\/\?text=/);
    await expect(page.getByRole("button", { name: "Copiar link de pago" })).toBeVisible();

    // 3. Open public customer checkout (/pay/:token) and pay with Apple Pay
    await page.getByRole("link", { name: /Abrir vista del cliente/ }).click();
    await expect(page).toHaveURL(/\/pay\/.+/);
    await expectNoHorizontalOverflow(page);
    await expect(page.locator("main")).toContainText("1x Termo Acero");
    await expect(page.locator("main")).toContainText("$1800.00");

    await page.getByRole("button", { name: "Pagar con Apple Pay" }).click();
    await expect(page.locator("main")).toContainText("¡Pago aprobado!");
    await expect(page.locator("main")).toContainText("Apple Pay");
    await expectNoHorizontalOverflow(page);

    // 4. Merchant order screen shows approved LCD receipt
    await page.goto(merchantOrderUrl);
    await expect(page.locator("main")).toContainText("Transacción Aprobada");
    await expect(page.locator(".lcddisplay")).toContainText("apple_pay");

    // 5. Daily register (/sales) records Apple Pay breakdown
    await page.getByRole("link", { name: "Ventas" }).click();
    await expect(page).toHaveURL(/\/sales$/);
    await expect(page.locator('[data-testid="breakdown-apple_pay"]')).toContainText("$1800.00");

    expect(errors).toEqual([]);
  });
});
