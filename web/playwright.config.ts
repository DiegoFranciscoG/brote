import { defineConfig, devices } from "@playwright/test";

// CHROMIUM sirve para usar un navegador ya instalado. BROTE_URL, para probar lo que ya está sirviendo Docker.
const executablePath = process.env.CHROMIUM;
const url = process.env.BROTE_URL ?? "http://localhost:4173/";

export default defineConfig({
  testDir: "e2e",
  fullyParallel: true,
  forbidOnly: Boolean(process.env.CI),
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [["list"], ["github"]] : "list",
  use: {
    baseURL: url,
    locale: "es-EC",
    timezoneId: "America/Guayaquil",
    trace: "retain-on-failure",
    launchOptions: executablePath ? { executablePath, args: ["--no-sandbox", "--headless=shell"] } : {},
  },
  projects: [
    { name: "computadora", use: { ...devices["Desktop Chrome"], viewport: { width: 1440, height: 900 } } },
    { name: "telefono", use: { ...devices["Pixel 7"] } },
  ],
  ...(process.env.BROTE_URL
    ? {}
    : { webServer: { command: "npm run preview", url, reuseExistingServer: !process.env.CI } }),
});
