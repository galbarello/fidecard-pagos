// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Loyalty Settings & Accelerator Rules (/loyalty)", () => {
  test("updates loyalty settings, adds a 1-tap preset accelerator, toggles, and deletes it", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await page.getByRole("link", { name: "Clientes" }).click();
    await page.getByRole("link", { name: "Aceleradores" }).click();
    await expect(page).toHaveURL(/\/loyalty$/);
    await expectNoHorizontalOverflow(page);

    // Update max discount cap to 40%
    await page.fill("#store_loyalty_max_discount_pct", "40");
    await page.getByRole("button", { name: "Guardar configuración" }).click();
    await expect(page.locator("#flash_notice")).toContainText("Configuración de fidelidad actualizada.");
    await expect(page.locator("#store_loyalty_max_discount_pct")).toHaveValue("40");

    // Add 1-tap preset accelerator
    await page.getByRole("button", { name: /Efectivo \/ Transferencia → 2x puntos/ }).click();
    await expect(page.locator("main")).toContainText("Efectivo / Transferencia 2x");
    await expect(page.locator("main")).toContainText("2x puntos");

    // Pause accelerator
    const ruleArticle = page.locator("article", { hasText: "Efectivo / Transferencia 2x" });
    await ruleArticle.getByRole("button", { name: "Pausar" }).click();
    await expect(page.locator("article", { hasText: "Efectivo / Transferencia 2x" })).toContainText("Pausado");

    // Delete accelerator
    page.once("dialog", (dialog) => dialog.accept());
    await page.locator("article", { hasText: "Efectivo / Transferencia 2x" }).getByRole("button", { name: "Eliminar" }).click();
    await expect(page.locator("article", { hasText: "Efectivo / Transferencia 2x" })).toHaveCount(0);
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });
});
