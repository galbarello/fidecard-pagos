// @ts-check
const fs = require("fs");
const path = require("path");
const { chromium } = require(path.resolve(__dirname, "../node_modules/playwright"));

const BASE_URL = process.env.BASE_URL || "http://localhost:3000";
const OUT_DIR = path.resolve(__dirname, "../../public/videos");
const TMP_DIR = path.resolve(__dirname, "../../tmp/marketing_videos");

async function recordClip(browser, name, stepsFn) {
  fs.mkdirSync(TMP_DIR, { recursive: true });
  fs.mkdirSync(OUT_DIR, { recursive: true });

  const context = await browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 2,
    recordVideo: { dir: TMP_DIR, size: { width: 390, height: 844 } }
  });
  const page = await context.newPage();

  // Start 1-click Demo session cleanly
  await page.goto(`${BASE_URL}/hola`, { waitUntil: "networkidle" });
  await page.getByTestId("landing-demo-cta").click();
  await page.waitForURL(/\/demo$/);

  await stepsFn(page, path.join(OUT_DIR, `${name}.png`));

  const video = page.video();
  await context.close();
  const recordedPath = await video.path();
  const targetPath = path.join(OUT_DIR, `${name}.webm`);
  fs.renameSync(recordedPath, targetPath);
  console.log(`Saved ${targetPath}`);
}

async function main() {
  const browser = await chromium.launch();
  try {
    // 1. Caja & QR Interoperable
    await recordClip(browser, "caja-qr", async (page, posterPath) => {
      await page.goto(`${BASE_URL}/cashier`, { waitUntil: "networkidle" });
      await page.locator('button[data-action*="cart#add"]').first().click();
      await page.waitForTimeout(700);
      await page.screenshot({ path: posterPath });
      await page.getByRole("button", { name: /QR|Efectivo/i }).first().click();
      await page.waitForTimeout(1200);
    });

    // 2. Fidelidad & Tarjeta Digital WhatsApp
    await recordClip(browser, "fidelidad-tarjeta", async (page, posterPath) => {
      await page.goto(`${BASE_URL}/customers`, { waitUntil: "networkidle" });
      await page.locator('main a[href*="/customers/"]').first().click();
      await page.waitForTimeout(600);
      const cardLink = page.getByRole("link", { name: "Tarjeta digital" });
      if (await cardLink.count()) {
        await cardLink.click();
        await page.waitForLoadState("networkidle");
      }
      await page.waitForTimeout(700);
      await page.screenshot({ path: posterPath });
      await page.evaluate(() => window.scrollBy({ top: 240, behavior: "smooth" }));
      await page.waitForTimeout(1000);
    });

    // 3. Factura C & Alerta Monotributo
    await recordClip(browser, "factura-monotributo", async (page, posterPath) => {
      await page.goto(`${BASE_URL}/fiscal`, { waitUntil: "networkidle" });
      await page.waitForTimeout(700);
      await page.screenshot({ path: posterPath });
      await page.goto(`${BASE_URL}/invoices`, { waitUntil: "networkidle" });
      await page.waitForTimeout(600);
      const firstInvoice = page.locator("article a", { hasText: "Ver" }).first();
      if (await firstInvoice.count()) {
        await firstInvoice.click();
        await page.waitForLoadState("networkidle");
      }
      await page.waitForTimeout(1000);
    });
  } finally {
    await browser.close();
    fs.rmSync(TMP_DIR, { recursive: true, force: true });
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
