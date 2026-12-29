// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("58mm / 80mm Thermal Receipt & Comanda", () => {
  test("renders order thermal ticket, toggles 58mm/80mm, and links from Factura C", async ({ page }) => {
    const errors = trackErrors(page);

    await signUpMerchant(page);
    await page.fill("#order_qr_amount", "1250.00");
    await page.getByRole("button", { name: "Generar Código QR" }).click();
    await page.getByRole("button", { name: "Simular Aprobado" }).click();

    await expect(page.getByTestId("order-thermal-link")).toBeVisible();
    await page.getByTestId("order-thermal-link").click();

    await expect(page).toHaveURL(/\/orders\/\d+\/thermal/);
    await expectNoHorizontalOverflow(page);
    await expect(page.getByTestId("thermal-sheet")).toContainText("COMANDA / TICKET");
    await expect(page.getByTestId("thermal-sheet")).toContainText("$1250.00");
    await expect(page.getByTestId("thermal-rawbt-link")).toHaveAttribute("href", /^rawbt:base64,/);

    // Switch to 80mm
    await page.getByTestId("thermal-width-80").click();
    await expect(page).toHaveURL(/width=80/);
    await expect(page.getByTestId("thermal-print-btn")).toContainText("80mm");
    await expectNoHorizontalOverflow(page);

    // Go back to order, emit Factura C, and open invoice thermal ticket
    await page.getByRole("link", { name: "← Volver" }).click();
    await page.getByRole("button", { name: "Emitir Factura C" }).click();
    await expect(page.getByTestId("invoice-thermal-link")).toBeVisible();
    await page.getByTestId("invoice-thermal-link").click();

    await expect(page).toHaveURL(/\/invoices\/\d+\/thermal/);
    await expectNoHorizontalOverflow(page);
    await expect(page.getByTestId("thermal-sheet")).toContainText("CAE:");
    await expect(page.locator("main svg").first()).toBeVisible();

    expect(errors).toEqual([]);
  });
});
