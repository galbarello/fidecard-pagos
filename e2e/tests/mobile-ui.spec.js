// @ts-check
const { test, expect } = require("@playwright/test");
const { trackErrors, expectNoHorizontalOverflow, signUpMerchant } = require("./helpers");

async function expectInputsPreventIosZoom(page) {
  const tooSmall = await page.evaluate(() => {
    const els = Array.from(
      document.querySelectorAll('input[type="text"], input[type="email"], input[type="password"], input[type="number"], select')
    );
    return els
      .filter((el) => {
        const rect = el.getBoundingClientRect();
        const style = window.getComputedStyle(el);
        return rect.width > 0 && rect.height > 0 && style.visibility !== "hidden";
      })
      .map((el) => ({
        id: el.id || el.name || el.tagName,
        fontSize: parseFloat(window.getComputedStyle(el).fontSize)
      }))
      .filter((item) => item.fontSize < 16);
  });

  expect(tooSmall, "Visible inputs/selects must be >= 16px to prevent iOS Safari auto-zoom").toEqual([]);
}

async function expectMinTouchHeight(locator, minHeight = 44) {
  const box = await locator.boundingBox();
  expect(box, "Target element should have a visible bounding box").not.toBeNull();
  expect(box.height).toBeGreaterThanOrEqual(minHeight);
}

async function expectHeaderTitleNotClipped(page) {
  const result = await page.evaluate(() => {
    const h1 = document.querySelector("header h1");
    if (!h1) return { found: false };
    return {
      found: true,
      text: h1.textContent.trim(),
      clipped: h1.scrollWidth > h1.clientWidth + 1
    };
  });
  expect(result.found).toBe(true);
  expect(result.clipped, `Header <h1> ("${result.text}") should not truncate`).toBe(false);
}

test.describe("Mobile UI Accuracy & Cross-Device Ergonomics", () => {
  test("validates PWA meta tags, iOS touch icon, anti-zoom inputs, and touch ergonomics on /login", async ({ page, request }, testInfo) => {
    const errors = trackErrors(page);
    await page.goto("/login");

    // Viewport & iOS PWA meta tags
    const viewportMeta = await page.locator('meta[name="viewport"]').getAttribute("content");
    expect(viewportMeta).toContain("width=device-width");
    expect(viewportMeta).toContain("viewport-fit=cover");
    await expect(page.locator('meta[name="apple-mobile-web-app-capable"]')).toHaveAttribute("content", "yes");

    // Apple touch icon must resolve cleanly as PNG
    const iconHref = await page.locator('link[rel="apple-touch-icon"]').getAttribute("href");
    const iconRes = await request.get(iconHref);
    expect(iconRes.status()).toBe(200);
    expect(iconRes.headers()["content-type"]).toContain("image/png");

    await expectNoHorizontalOverflow(page);
    await expectHeaderTitleNotClipped(page);
    await expectInputsPreventIosZoom(page);
    await expectMinTouchHeight(page.locator("#login"), 44);
    await expectMinTouchHeight(page.locator("#password"), 44);
    await expectMinTouchHeight(page.locator("#btnLogin"), 44);

    await testInfo.attach(`${testInfo.project.name}-login`, {
      body: await page.screenshot({ fullPage: true }),
      contentType: "image/png"
    });

    expect(errors).toEqual([]);
  });

  test("validates POS tabs, keypad drawer viewport fit, QR SVG readability, and LCD receipt wrapping", async ({ page }, testInfo) => {
    const errors = trackErrors(page);
    await signUpMerchant(page);

    await expectNoHorizontalOverflow(page);
    await expectHeaderTitleNotClipped(page);
    await expectInputsPreventIosZoom(page);

    // Check touch target height of all 3 POS tabs and primary CTA
    for (const label of ["QR Interoperable", "Tarjeta MP", "Tarjeta Local"]) {
      await expectMinTouchHeight(page.getByRole("tab", { name: label }), 44);
    }
    const qrCta = page.getByRole("button", { name: "Generar Código QR" });
    await expectMinTouchHeight(qrCta, 48);

    // Open Stimulus numeric keypad drawer using real touch tap on touch devices
    const isTouch = testInfo.project.use.hasTouch;
    const keypadBtn = page.getByRole("button", { name: "Abrir teclado numérico para monto QR" });
    await expectMinTouchHeight(keypadBtn, 48);
    await (isTouch ? keypadBtn.tap() : keypadBtn.click());

    const drawerCard = page.locator('[data-keypad-target="drawer"] > div');
    await expect(drawerCard).toBeVisible();

    // Ensure entire keypad drawer fits inside the viewport without clipping
    const viewport = page.viewportSize();
    const drawerBox = await drawerCard.boundingBox();
    expect(drawerBox.y).toBeGreaterThanOrEqual(0);
    expect(drawerBox.y + drawerBox.height).toBeLessThanOrEqual(viewport.height + 1);

    for (const digit of ["4", "2", "0"]) {
      const key = page.locator(`[data-keypad-target="drawer"] button[data-key="${digit}"]`);
      await expectMinTouchHeight(key, 48);
      await (isTouch ? key.tap() : key.click());
    }
    const acceptKey = page.locator('[data-keypad-target="drawer"]').getByRole("button", { name: "Aceptar" });
    await (isTouch ? acceptKey.tap() : acceptKey.click());
    await expect(page.locator("#order_qr_amount")).toHaveValue("420");

    await testInfo.attach(`${testInfo.project.name}-pos-home`, {
      body: await page.screenshot({ fullPage: true }),
      contentType: "image/png"
    });

    // Generate QR and verify SVG QR dimensions and readability
    await (isTouch ? qrCta.tap() : qrCta.click());
    await expect(page).toHaveURL(/\/orders\/\d+$/);
    await expectNoHorizontalOverflow(page);

    const qrSvg = page.locator("main svg").first();
    await expect(qrSvg).toBeVisible();
    const svgBox = await qrSvg.boundingBox();
    expect(svgBox.width).toBeGreaterThanOrEqual(180);
    expect(svgBox.height).toBeGreaterThanOrEqual(180);
    expect(Math.abs(svgBox.width - svgBox.height)).toBeLessThanOrEqual(2);
    expect(svgBox.x).toBeGreaterThanOrEqual(0);
    expect(svgBox.x + svgBox.width).toBeLessThanOrEqual(viewport.width);

    await testInfo.attach(`${testInfo.project.name}-qr-screen`, {
      body: await page.screenshot({ fullPage: true }),
      contentType: "image/png"
    });

    // Simulate approval and verify LCD receipt does not overflow horizontally
    const approveBtn = page.getByRole("button", { name: "Simular Aprobado" });
    await expectMinTouchHeight(approveBtn, 44);
    await (isTouch ? approveBtn.tap() : approveBtn.click());
    await expect(page.locator("main")).toContainText("Transacción Aprobada");

    const lcdOverflow = await page.evaluate(() => {
      const el = document.querySelector(".lcddisplay");
      return el ? el.scrollWidth - el.clientWidth : -1;
    });
    expect(lcdOverflow).toBeLessThanOrEqual(1);
    await expectNoHorizontalOverflow(page);

    await testInfo.attach(`${testInfo.project.name}-lcd-receipt`, {
      body: await page.screenshot({ fullPage: true }),
      contentType: "image/png"
    });

    expect(errors).toEqual([]);
  });
});
