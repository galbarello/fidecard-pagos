// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

test.describe("Authentication, Profile & PWA", () => {
  test("redirects unauthenticated visitors to /login and serves PWA endpoints", async ({ page, request }) => {
    const errors = trackErrors(page);

    await page.goto("/");
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.locator("h2")).toContainText("Iniciar sesión");
    await expectNoHorizontalOverflow(page);

    // Ensure legacy jQuery Mobile CDNs are completely gone
    const html = await page.content();
    expect(html).not.toContain("jquery.mobile");
    expect(html).not.toContain("code.jquery.com");

    // Verify PWA manifest and service worker
    const manifestRes = await request.get("/manifest");
    expect(manifestRes.status()).toBe(200);
    const manifest = await manifestRes.json();
    expect(manifest.name).toBe("Fidecard Pagos");
    expect(manifest.display).toBe("standalone");

    const swRes = await request.get("/service-worker");
    expect(swRes.status()).toBe(200);
    expect(await swRes.text()).toContain("skipWaiting");

    expect(errors).toEqual([]);
  });

  test("merchant signup, profile edit, logout, invalid login, and re-login", async ({ page }) => {
    const errors = trackErrors(page, { allow422: true });
    const merchant = await signUpMerchant(page);
    await expectNoHorizontalOverflow(page);

    // Edit profile
    await page.getByRole("link", { name: "Perfil" }).click();
    await expect(page).toHaveURL(/\/user\/edit$/);
    const updatedComercio = `${merchant.comercio} Actualizado`;
    await page.fill("#user_comercio", updatedComercio);
    await page.click('input[type="submit"]');

    await expect(page).toHaveURL(/\/$/);
    await expect(page.locator("header")).toContainText(updatedComercio);

    // Logout
    await page.getByRole("link", { name: "Salir" }).click();
    await expect(page).toHaveURL(/\/login$/);

    // Invalid password shows alert
    await page.fill("#login", merchant.username);
    await page.fill("#password", "wrongpass");
    await page.click("#btnLogin");
    await expect(page.locator("#flash_alert")).toContainText("Usuario o contraseña incorrectos.");

    // Valid login succeeds
    await page.fill("#login", merchant.email);
    await page.fill("#password", merchant.password);
    await page.click("#btnLogin");
    await expect(page).toHaveURL(/\/$/);
    await expect(page.locator("header")).toContainText(updatedComercio);

    expect(errors).toEqual([]);
  });
});
