// @ts-check
const { defineConfig, devices } = require("@playwright/test");

const baseURL = process.env.E2E_BASE_URL || "http://localhost:3000";

module.exports = defineConfig({
  testDir: "./tests",
  fullyParallel: false,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: 1,
  reporter: [
    ["list"],
    ["html", { outputFolder: "playwright-report", open: "never" }]
  ],
  use: {
    baseURL,
    trace: "on-first-retry",
    screenshot: "only-on-failure",
    video: "retain-on-failure"
  },
  projects: [
    {
      name: "iphone-safari",
      use: {
        ...devices["iPhone 15"]
      }
    },
    {
      name: "android-chrome",
      use: {
        ...devices["Pixel 7"]
      }
    },
    {
      name: "desktop-chrome",
      use: {
        ...devices["Desktop Chrome"],
        viewport: { width: 1280, height: 800 }
      }
    }
  ],
  webServer: process.env.E2E_NO_WEBSERVER
    ? undefined
    : {
        command: "cd .. && MERCADO_PAGO_MOCK=true bin/rails server -p 3000",
        url: `${baseURL}/up`,
        reuseExistingServer: true,
        timeout: 60000
      }
});
