// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Daily Register (/sales) & Responsive Mobile Navigation", () => {
  test("aggregates cash + QR sales, opens receipts, and validates responsive nav ergonomics", async ({ page }) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    const viewport = page.viewportSize();
    const isMobile = viewport.width < 640;

    // 1. Validate responsive navigation visibility & touch targets
    const mobileNav = page.locator('nav[aria-label="Navegación móvil"]');
    const desktopNav = page.locator('nav[aria-label="Navegación principal"]');

    if (isMobile) {
      await expect(mobileNav).toBeVisible();
      await expect(desktopNav).toBeHidden();
      for (const tabName of ["Caja", "Productos", "Stock", "Ventas", "Cobrar"]) {
        const tab = mobileNav.getByRole("link", { name: tabName });
        await expect(tab).toBeVisible();
        const box = await tab.boundingBox();
        expect(box.height).toBeGreaterThanOrEqual(44);
      }
    } else {
      await expect(desktopNav).toBeVisible();
      await expect(mobileNav).toBeHidden();
    }

    // 2. Create a product ($1200.00, stock 10)
    const ean = `779${Date.now().toString().slice(-10)}`;
    await page.goto("/products/new");
    await page.fill("#product_ean", ean);
    await page.fill("#product_name", "Alfajor Triple");
    await page.fill("#product_price", "1200.00");
    await page.fill("#product_stock_quantity", "10");
    await page.fill("#product_min_stock_threshold", "2");
    await page.click('input[type="submit"]');
    await expect(page).toHaveURL(/\/products\/\d+$/);

    // 3. Complete Cash sale of 2 units ($2400.00) from Caja
    await page.getByRole("link", { name: "Caja" }).click();
    await expect(page).toHaveURL(/\/cashier$/);
    await page.locator('[data-cart-target="tile"]', { hasText: "Alfajor Triple" }).click();
    await page.getByRole("button", { name: "Agregar uno" }).click();
    await page.getByRole("button", { name: "+$5000" }).click();
    await page.locator('[data-cart-target="submitBtn"]').click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expect(page.locator("main")).toContainText("Transacción Aprobada");

    // 4. Complete Mercado Pago QR sale of 1 unit ($1200.00) from Caja
    await page.getByRole("link", { name: "Caja" }).click();
    await expect(page).toHaveURL(/\/cashier$/);
    await page.locator('[data-cart-target="tile"]', { hasText: "Alfajor Triple" }).click();
    await page.locator('button[data-provider="mercado_pago_qr"]').click();
    await page.locator('[data-cart-target="submitBtn"]').click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await page.getByRole("button", { name: "Simular Aprobado" }).click();
    await expect(page.locator("main")).toContainText("Transacción Aprobada");

    // 5. Open Daily Register (/sales) via nav link and verify totals + breakdown
    await page.getByRole("link", { name: "Ventas" }).click();
    await expect(page).toHaveURL(/\/sales$/);
    await expectNoHorizontalOverflow(page);

    await expect(page.locator('[data-testid="daily-total"]')).toHaveText("$3600.00");
    await expect(page.locator('[data-testid="daily-count"]')).toHaveText("2");
    await expect(page.locator('[data-testid="daily-items"]')).toHaveText("3");
    await expect(page.locator('[data-testid="breakdown-cash"]')).toContainText("$2400.00");
    await expect(page.locator('[data-testid="breakdown-mercado_pago_qr"]')).toContainText("$1200.00");

    // Verify header <h1> does not truncate on /sales
    const clipped = await page.evaluate(() => {
      const h1 = document.querySelector("header h1");
      return h1 ? h1.scrollWidth > h1.clientWidth + 1 : true;
    });
    expect(clipped).toBe(false);

    // Click "Ver" on the most recent sale to view its LCD receipt
    await page.locator("article").first().getByRole("link", { name: "Ver" }).click();
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expect(page.locator(".lcddisplay")).toContainText("Alfajor Triple");
    await expectNoHorizontalOverflow(page);

    expect(errors).toEqual([]);
  });
});
