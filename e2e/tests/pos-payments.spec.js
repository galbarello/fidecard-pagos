// @ts-check
const { test, expect } = require("@playwright/test");
const { uniqueId, trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("POS Payment Flows (QR Interoperable & Tarjeta MP)", () => {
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
});
