// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow } = require("./helpers");

test.describe("Facturitas GTM Lead Magnets (/calculadora-monotributo, /facturitas-alternativa)", () => {
  test("Monotributo calculator computes category pct, exclusion risk, and renders without overflow", async ({ page }) => {
    const errors = trackErrors(page);

    await page.goto("/calculadora-monotributo");
    await expect(page.getByTestId("monotributo-calculator")).toBeVisible();
    await expect(page.getByTestId("calculator-status")).toContainText("zona segura");
    await expectNoHorizontalOverflow(page);

    // Simulate exceeding Category C limit -> updates suggested category and warning banner
    await page.fill("#calc_revenue", "22000000");
    await expect(page.getByTestId("calculator-status")).toContainText("Superaste el tope");
    await expect(page.getByTestId("calculator-suggested")).toContainText("Categoría E");

    // Simulate exceeding top Category K -> exclusion risk
    await page.fill("#calc_revenue", "90000000");
    await expect(page.getByTestId("calculator-status")).toContainText("Riesgo de exclusión");

    expect(errors).toEqual([]);
  });

  test("Facturitas comparison page renders comparison table and launches Demo cleanly", async ({ page }) => {
    const errors = trackErrors(page);

    await page.goto("/facturitas-alternativa");
    await expect(page.locator("h1")).toContainText("Factura C");
    await expect(page.locator("table")).toContainText("Facturitas");
    await expect(page.locator("table")).toContainText("Fidecard Comercio");
    await expectNoHorizontalOverflow(page);

    await page.getByTestId("facturitas-alt-demo-cta").click();
    await expect(page).toHaveURL(/\/demo$/);

    expect(errors).toEqual([]);
  });
});
