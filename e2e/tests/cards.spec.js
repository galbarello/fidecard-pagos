// @ts-check
const { test, expect } = require("@playwright/test");
const { uniqueId, trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Card Registry CRUD", () => {
  test("creates, views, edits, and deletes a card with Turbo confirmation", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    const cardNumber = uniqueId().slice(-8);
    await page.getByRole("link", { name: "Tarjetas" }).click();
    await expect(page).toHaveURL(/\/cards$/);
    await expectNoHorizontalOverflow(page);

    // Create card
    await page.getByRole("link", { name: "Nueva Tarjeta" }).click();
    await expect(page).toHaveURL(/\/cards\/new$/);
    await page.fill("#card_card_number", cardNumber);
    await page.fill("#card_first_name", "Carlos");
    await page.fill("#card_last_name", "Gomez");
    await page.click('input[type="submit"]');

    await expect(page).toHaveURL(/\/cards\/\d+$/);
    await expect(page.locator("main")).toContainText(cardNumber);
    await expect(page.locator("main")).toContainText("Carlos");
    await expectNoHorizontalOverflow(page);

    // Edit card
    await page.getByRole("link", { name: "Editar" }).click();
    await page.fill("#card_first_name", "Carlos Eduardo");
    await page.click('input[type="submit"]');
    await expect(page.locator("main")).toContainText("Carlos Eduardo");

    // Return to list and delete card (accepting Turbo confirm dialog)
    await page.getByRole("link", { name: "Volver" }).click();
    await expect(page).toHaveURL(/\/cards$/);
    const cardArticle = page.locator("article", { hasText: cardNumber });
    await expect(cardArticle).toBeVisible();

    page.once("dialog", (dialog) => dialog.accept());
    await cardArticle.getByRole("button", { name: "Eliminar" }).click();

    await expect(cardArticle).toHaveCount(0);
    expect(errors).toEqual([]);
  });
});
