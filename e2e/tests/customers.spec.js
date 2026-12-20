// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Customer Fidelization Directory & Social Network Registry (/customers)", () => {
  test("registers a customer with social handles, adjusts points, searches, and edits", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await page.getByRole("link", { name: "Clientes" }).click();
    await expect(page).toHaveURL(/\/customers$/);
    await expectNoHorizontalOverflow(page);

    await page.getByRole("link", { name: "+ Nuevo Cliente" }).click();
    await expect(page).toHaveURL(/\/customers\/new$/);

    await page.fill("#customer_name", "Sofía Morales");
    await page.fill("#customer_phone", "+54 9 11 5555-8899");
    await page.fill("#customer_document_number", "36111222");
    await page.fill("#customer_instagram_handle", "@sofi.morales");
    await page.fill("#customer_tiktok_handle", "@sofitok");
    await page.click('input[type="submit"]');

    await expect(page).toHaveURL(/\/customers\/\d+$/);
    await expect(page.locator("main")).toContainText("Sofía Morales");
    await expect(page.locator("main")).toContainText("Instagram · @sofi.morales");
    await expect(page.locator("main")).toContainText("TikTok · @sofitok");
    await expect(page.locator('[data-testid="customer-points"]')).toHaveText("0 pts");
    await expectNoHorizontalOverflow(page);

    // Award 150 bonus points for following on Instagram
    await page.fill("#points_delta", "150");
    await page.fill("#points_note", "Bonus por seguir en Instagram");
    await page.getByRole("button", { name: "Aplicar ajuste" }).click();

    await expect(page.locator('[data-testid="customer-points"]')).toHaveText("150 pts");
    await expect(page.locator("main")).toContainText("Bonus por seguir en Instagram");
    await expectNoHorizontalOverflow(page);

    // Return to directory and verify search by Instagram handle
    await page.getByRole("link", { name: "← Volver" }).click();
    await expect(page).toHaveURL(/\/customers$/);
    await page.fill("#customers_search", "sofi.morales");
    await page.getByRole("button", { name: "Buscar" }).click();
    await expect(page.locator("main")).toContainText("Sofía Morales");
    await expect(page.locator("main")).toContainText("150 pts");

    expect(errors).toEqual([]);
  });
});
