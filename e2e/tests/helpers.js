// @ts-check
const { expect } = require("@playwright/test");

function uniqueId() {
  return `${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`;
}

/**
 * Attaches listeners to capture uncaught page errors and console errors.
 */
function trackErrors(page, { allow422 = false } = {}) {
  const errors = [];
  page.on("pageerror", (err) => errors.push(`pageerror: ${err.message}`));
  page.on("console", (msg) => {
    if (msg.type() === "error") {
      const text = msg.text();
      if (allow422 && text.includes("status of 422")) return;
      errors.push(`console.error: ${text}`);
    }
  });
  return errors;
}

/**
 * Asserts the page fits horizontally within the current viewport.
 */
async function expectNoHorizontalOverflow(page) {
  const overflow = await page.evaluate(() => {
    return document.documentElement.scrollWidth - window.innerWidth;
  });
  expect(overflow, "Page should not overflow horizontally").toBeLessThanOrEqual(0);
}

/**
 * Signs up a fresh merchant user via /signup and returns credentials.
 */
async function signUpMerchant(page, overrides = {}) {
  const suffix = uniqueId();
  const merchant = {
    comercio: overrides.comercio || `Comercio ${suffix}`,
    nombre: overrides.nombre || `Operador ${suffix}`,
    username: overrides.username || `user_${suffix}`,
    email: overrides.email || `user_${suffix}@example.com`,
    password: overrides.password || "secret123"
  };

  await page.goto("/signup");
  await page.fill("#user_comercio", merchant.comercio);
  await page.fill("#user_nombre", merchant.nombre);
  await page.fill("#user_username", merchant.username);
  await page.fill("#user_email", merchant.email);
  await page.fill("#user_password", merchant.password);
  await page.fill("#user_password_confirmation", merchant.password);
  await page.click('input[type="submit"]');

  await expect(page).toHaveURL(/\/$/);
  await expect(page.locator("header")).toContainText(merchant.nombre);
  return merchant;
}

module.exports = {
  uniqueId,
  trackErrors,
  expectNoHorizontalOverflow,
  signUpMerchant
};
