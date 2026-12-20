// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Customer Digital Loyalty Card (/fidelidad/:code)", () => {
  test("displays scannable QR, points balance, active promos, social handles, and WhatsApp share links", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // 1. Add an active accelerator
    await page.goto("/loyalty");
    await page.getByRole("button", { name: /Efectivo \/ Transferencia → 2x puntos/ }).click();
    await expect(page.locator("main")).toContainText("Efectivo / Transferencia 2x");

    // 2. Register a customer with Instagram handle and award 250 points
    await page.goto("/customers/new");
    await page.fill("#customer_name", "Diego Fidel");
    await page.fill("#customer_phone", "+54 9 11 3333-4444");
    await page.fill("#customer_instagram_handle", "@diego.fidel");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/customers\/\d+$/);

    await page.fill("#points_delta", "250");
    await page.fill("#points_note", "Puntos bienvenida");
    await page.getByRole("button", { name: "Aplicar ajuste" }).click();
    await expect(page.locator('[data-testid="customer-points"]')).toHaveText("250 pts");

    // Verify WhatsApp link includes /fidelidad/ URL
    const waHref = await page.getByRole("link", { name: "Enviar WhatsApp" }).getAttribute("href");
    expect(waHref).toContain("fidelidad");

    // 3. Open public digital loyalty card (/fidelidad/:code)
    await page.getByRole("link", { name: "Tarjeta digital" }).click();
    await expect(page).toHaveURL(/\/fidelidad\/FID-.+/);
    await expectNoHorizontalOverflow(page);

    await expect(page.locator("main")).toContainText("Diego Fidel");
    await expect(page.locator('[data-testid="card-points"]')).toHaveText("250 pts");
    await expect(page.locator("main svg").first()).toBeVisible();
    await expect(page.locator("main")).toContainText("Efectivo / Transferencia 2x");
    await expect(page.locator("main")).toContainText("Instagram · @diego.fidel");
    await expect(page.locator("main")).toContainText("Puntos bienvenida");

    expect(errors).toEqual([]);
  });
});
