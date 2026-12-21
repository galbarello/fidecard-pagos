// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Fiscal Panel & Monotributo Limit Alerts (/fiscal)", () => {
  test("configures CUIT and Monotributo category, and displays sensible warning near category limit", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await page.getByRole("link", { name: "Ventas" }).click();
    await page.locator("main").getByRole("link", { name: "Fiscal", exact: true }).click();
    await expect(page).toHaveURL(/\/fiscal$/);
    await expectNoHorizontalOverflow(page);

    // Configure valid CUIT, Cat A, and prior 12m revenue at ~85% of Cat A (~6.65M ARS)
    await page.fill("#store_cuit", "20-30123456-3");
    await page.fill("#store_punto_de_venta", "2");
    await page.selectOption("#store_monotributo_category", "A");
    await page.fill("#store_prior_12m_external_revenue", "6650000");
    await page.getByRole("button", { name: "Guardar configuración fiscal" }).click();

    await expect(page.locator("#flash_notice")).toContainText("Configuración fiscal actualizada");
    await expect(page.locator('[data-testid="monotributo-alert"]')).toBeVisible();
    await expect(page.locator('[data-testid="monotributo-alert"]')).toContainText("Aviso preventivo");
    await expect(page.locator('[data-testid="category-pct"]')).toContainText("85.");
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });
});
