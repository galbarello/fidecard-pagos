// @ts-check
const { test, expect } = require("@playwright/test");
const { uniqueId, trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("POS Payment Flows (QR Interoperable, Tarjeta MP, Tarjeta Local)", () => {
  test("Mercado Pago Dynamic QR: keypad input, SVG QR, simulate approval -> LCD receipt", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // Default tab is QR Interoperable
    await expect(page.getByRole("tab", { name: "QR Interoperable" })).toHaveAttribute("aria-selected", "true");

    // Use Stimulus on-screen POS keypad drawer to enter 350.50
    await page.getByRole("button", { name: "Abrir teclado numérico para monto QR" }).click();
    for (const digit of ["3", "5", "0", ".", "5", "0"]) {
      await page.locator(`[data-keypad-target="drawer"] button[data-key="${digit}"]`).click();
    }
    await page.locator('[data-keypad-target="drawer"]').getByRole("button", { name: "Aceptar" }).click();
    await expect(page.locator("#order_qr_amount")).toHaveValue("350.50");

    await page.fill("#order_qr_description", "Cafe con medialunas");
    await page.getByRole("button", { name: "Generar Código QR" }).click();

    // Verify QR screen with inline SVG and wallet badges
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expect(page.locator("main")).toContainText("$350.50");
    await expect(page.locator("main")).toContainText("Mercado Pago");
    await expect(page.locator("main")).toContainText("MODO");
    await expect(page.locator("main svg").first()).toBeVisible();
    await expectNoHorizontalOverflow(page);

    // Simulate customer payment approval in offline mock mode
    await page.getByRole("button", { name: "Simular Aprobado" }).click();
    await expect(page.locator("main")).toContainText("Transacción Aprobada");
    await expect(page.locator(".lcddisplay")).toContainText("mercado_pago_qr");
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });

  test("Mercado Pago Dynamic QR: cancel active QR returns to POS", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await page.fill("#order_qr_amount", "99.00");
    await page.getByRole("button", { name: "Generar Código QR" }).click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);

    page.once("dialog", (dialog) => dialog.accept());
    await page.getByRole("button", { name: "Cancelar QR" }).click();

    await expect(page).toHaveURL(/\/$/);
    await expect(page.locator("#flash_notice")).toContainText("Orden QR cancelada.");
    expect(errors).toEqual([]);
  });

  test("Tarjeta MP (Mock): pending -> simulate approved, and rejected outcome", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // Switch to Tarjeta MP tab and run Pending -> Approved flow
    await page.getByRole("tab", { name: "Tarjeta MP" }).click();
    await page.fill("#order_mp_amount", "125.00");
    await page.getByRole("button", { name: "Pendiente" }).click();
    await page.getByRole("button", { name: /Cobrar con Mercado Pago/ }).click();

    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expect(page.locator("main")).toContainText("Pago en proceso");
    await expectNoHorizontalOverflow(page);

    await page.getByRole("button", { name: "Simular Aprobado" }).click();
    await expect(page.locator("main")).toContainText("Transacción Aprobada");
    await expect(page.locator(".lcddisplay")).toContainText("mercado_pago");

    // Return to POS and test Rejected preset
    await page.getByRole("button", { name: "Nueva Compra" }).click();
    await expect(page).toHaveURL(/\/$/);
    await page.getByRole("tab", { name: "Tarjeta MP" }).click();
    await page.fill("#order_mp_amount", "50.00");
    await page.getByRole("button", { name: "Sin fondos" }).click();
    await page.getByRole("button", { name: /Cobrar con Mercado Pago/ }).click();

    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expect(page.locator("main")).toContainText("Error en el proceso");
    await expect(page.locator(".lcddisplay")).toContainText("cc_rejected_insufficient_amount");

    expect(errors).toEqual([]);
  });

  test("Tarjeta Local: Validar Turbo Frame lookup, cuotas chips, and BogusGateway approval", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    // Register card "1" (BogusGateway forced approval) or a unique card for Validar lookup
    const lookupNumber = uniqueId().slice(-8);
    await page.goto("/cards/new");
    await page.fill("#card_card_number", lookupNumber);
    await page.fill("#card_first_name", "Laura");
    await page.fill("#card_last_name", "Mendez");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/cards\/\d+$/);

    // Switch to Tarjeta Local tab on /
    await page.goto("/");
    await page.getByRole("tab", { name: "Tarjeta Local" }).click();

    // Test Validar Turbo Frame auto-fill
    await page.fill("#order_card_number", lookupNumber);
    await page.getByRole("button", { name: "Validar" }).click();
    await expect(page.locator("#order_first_name")).toHaveValue("Laura");
    await expect(page.locator("#order_last_name")).toHaveValue("Mendez");

    // Click 12x installments chip and verify live badge
    await page.getByRole("button", { name: "12x" }).click();
    await expect(page.locator('[data-range-target="output"]')).toHaveText("12 cuotas");

    // Process approved payment with BogusGateway card "1"
    await page.fill("#order_card_number", "1");
    await page.fill("#order_amount", "200");
    await page.fill("#order_card_verification", "123");
    await page.click("#btnLogin");

    await expect(page.locator("main")).toContainText("Transacción Aprobada");
    await expect(page.locator(".lcddisplay")).toContainText("paypal");
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });
});
