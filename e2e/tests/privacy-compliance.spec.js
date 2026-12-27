// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Argentina Compliance: Ley 25.326 & Right to Be Forgotten", () => {
  test("renders /privacidad with AAIP & ARCA 10y notice, and allows customer self-service anonymization", async ({ page }) => {
    const errors = trackErrors(page);

    await page.goto("/privacidad");
    await expect(page.locator("h1")).toContainText("Derecho al Olvido");
    await expect(page.locator("main")).toContainText("AAIP");
    await expect(page.locator("main")).toContainText("10 años");
    await expectNoHorizontalOverflow(page);

    await signUpMerchant(page);
    await page.goto("/customers/new");
    await page.fill("#customer_name", "Cliente Olvido");
    await page.fill("#customer_phone", "3415559876");
    await page.fill("#customer_instagram_handle", "@cliente.olvido");
    await page.click('input[type="submit"]');

    await page.getByRole("link", { name: "Tarjeta digital" }).click();
    await expect(page).toHaveURL(/\/fidelidad\/.+/);
    const cardUrl = page.url();

    page.once("dialog", (dialog) => dialog.accept());
    await page.getByTestId("self-forget-btn").click();
    await expect(page.getByTestId("forgotten-confirmation")).toBeVisible();

    expect(errors).toEqual([]);

    // Old /fidelidad/:code link is revoked (404)
    const response = await page.request.get(cardUrl);
    expect(response.status()).toBe(404);
  });

  test("merchant can close and anonymize store account from /user/edit", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await page.goto("/user/edit");
    await expect(page.getByTestId("export-store-data")).toBeVisible();
    await expectNoHorizontalOverflow(page);

    page.once("dialog", (dialog) => dialog.accept());
    await page.getByTestId("close-store-account-btn").click();

    await expect(page).toHaveURL(/\/login$/);
    await expect(page.locator("#flash_notice")).toContainText("Cuenta cerrada");

    expect(errors).toEqual([]);
  });
});
