import { readFileSync } from "node:fs";
import AxeBuilder from "@axe-core/playwright";
import { expect, type Page, test } from "@playwright/test";
import { hits } from "../src/data/series";
import type { Brote } from "../src/data/types";
import { addDays } from "../src/data/weeks";
import { count } from "../src/data/words";

// Los números esperados salen de los mismos datos publicados: la prueba vale para cualquier gaceta.
const brote: Brote = JSON.parse(readFileSync(new URL("../public/datos/brote.json", import.meta.url), "utf8"));
const today = addDays(brote.bulletin.cutoff, 9);
const noon = new Date(`${today}T12:00:00-05:00`);

test.beforeEach(async ({ page }) => {
  await page.clock.install({ time: noon });
});

async function accessible(page: Page) {
  await page.waitForTimeout(0);
  const { violations } = await new AxeBuilder({ page }).analyze();
  expect(violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(", ")}`)).toEqual([]);
}

async function fits(page: Page) {
  expect(await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth)).toBeLessThanOrEqual(0);
}

test("elegir una provincia cambia el titular, la llanta y el enlace, y se recuerda", async ({ page }) => {
  await page.goto("./");
  const napo = brote.provinces.find((p) => p.slug === "napo");
  await page.getByLabel("Provincia", { exact: true }).selectOption("napo");
  await expect(page.getByRole("heading", { level: 1 })).toContainText("Napo");
  await expect(page).toHaveURL(/#\/provincia\/napo$/);
  const wheel = page.getByRole("slider", { name: /Napo/ });
  const last = napo?.weekly?.[brote.bulletin.year]?.[brote.bulletin.week - 1] ?? 0;
  await expect(wheel).toHaveAttribute(
    "aria-valuetext",
    new RegExp(`: ${count(last).replace(".", "\\.")} casos? notificados$`),
  );
  await page.goto("./");
  await expect(page.getByRole("heading", { level: 1 })).toContainText("Napo");
});

test("la llanta gira con el teclado, con los botones y arrastrando", async ({ page, isMobile }) => {
  await page.goto("./#/provincia/guayas");
  const wheel = page.getByRole("slider");
  const start = Number(await wheel.getAttribute("aria-valuenow"));
  await wheel.focus();
  await page.keyboard.press("ArrowRight");
  await expect(wheel).toHaveAttribute("aria-valuenow", String(start + 1));
  await expect(wheel).toHaveAttribute("aria-valuetext", /brote calcula entre/);
  await page.getByRole("button", { name: "Semana anterior" }).click();
  await expect(wheel).toHaveAttribute("aria-valuenow", String(start));
  if (isMobile) return;
  const box = await wheel.boundingBox();
  if (!box) throw new Error("sin llanta");
  const [x, y] = [box.x + box.width / 2, box.y + box.height / 2];
  await page.mouse.move(x, y - box.height * 0.4);
  await page.mouse.down();
  await page.mouse.move(x + box.width * 0.28, y - box.height * 0.28, { steps: 8 });
  await page.mouse.up();
  expect(Number(await wheel.getAttribute("aria-valuenow"))).toBeLessThan(start - 4);
});

test("dice cuánto acertó con lo que se sabía cada semana y cuánto le falta a la última", async ({ page }) => {
  test.skip(brote.field.length === 0, "todavía no hay gacetas suficientes para medirlo");
  const [half, most] = hits(brote.field);
  await page.goto("./#/provincia/guayas");
  await expect(
    page.getByText(`cayó ${half} de cada 100 veces en la franja oscura y ${most} en la clara`),
  ).toBeVisible();
  const growth = Math.round(((brote.delay[0] ?? 1) - 1) * 100);
  await expect(page.getByText(`y suele terminar ${growth} % más alta`)).toBeVisible();
  await page.goto("./#/datos");
  await expect(page.getByRole("heading", { name: "Con lo que se sabía cada semana" })).toBeVisible();
  await expect(page.getByText(`En ${brote.field[0]?.bulletins} gacetas`)).toBeVisible();
});

test("una provincia sin curva lo dice en vez de inventar", async ({ page }) => {
  const missing = brote.provinces.find((p) => p.weekly === null);
  test.skip(!missing, "esta gaceta dibuja todas las provincias");
  await page.goto(`./#/provincia/${missing?.slug}`);
  await expect(page.getByText("no publica su cuenta semanal")).toBeVisible();
  await expect(page.getByRole("slider")).toHaveCount(0);
});

test("donde gana la regla simple no hay cálculo, y la página dice por qué", async ({ page }) => {
  const lost = brote.provinces.find((p) => p.gain !== null && p.gain <= 0);
  test.skip(!lost, "en esta gaceta el cálculo gana en todas");
  await page.goto(`./#/provincia/${lost?.slug}`);
  await expect(page.getByText("Aquí brote no calcula lo que viene")).toBeVisible();
  await expect(page.getByText("Calculado por brote")).toHaveCount(0);
  const wheel = page.getByRole("slider");
  await expect(wheel).toHaveAttribute("aria-valuetext", /notificados?$/);
  expect(await wheel.getAttribute("aria-valuenow")).toBe(await wheel.getAttribute("aria-valuemax"));
});

test("de la fiebre a emergencias, con la hoja para el médico", async ({ page }) => {
  await page.goto("./#/fiebre");
  await expect(page.getByRole("link", { name: "Llamar al 911" })).toHaveAttribute("href", "tel:911");
  await page.getByRole("button", { name: "Ver qué hacer hoy" }).click();
  await expect(page.getByText("Elige un día entre")).toBeVisible();

  await page.getByLabel("Otro día").fill(addDays(today, -3));
  await page.getByLabel("De 2 a 64 años").check();
  await page.getByLabel("¿Cómo le dicen?").fill("Persona de prueba");
  await page.getByRole("button", { name: "Ver qué hacer hoy" }).click();
  await expect(page.getByText("Día 4", { exact: true })).toBeVisible();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Empiezan los días de más cuidado");

  await page.getByRole("button", { name: "Guardar revisión" }).click();
  await expect(page.getByText("Falta contestar esta.").first()).toBeVisible();
  await page.getByRole("group", { name: "¿Está tomando líquido?" }).getByLabel("Sí").check();
  await page.getByRole("group", { name: "¿Orinó en las últimas seis horas?" }).getByLabel("Sí").check();
  await page.getByLabel("Temperatura").fill("38,9");
  await page.getByRole("button", { name: "Guardar revisión" }).click();
  await expect(page.getByRole("cell", { name: "38,9 °C" })).toBeVisible();

  await page.getByRole("button", { name: "Ya la vio un médico" }).click();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Son los días de más cuidado");

  await page.clock.fastForward("05:00:00");
  await page.getByLabel("Dolor fuerte de barriga").check();
  await expect(page.getByText("Con una de estas basta")).toBeVisible();
  await page.getByRole("button", { name: "Guardar revisión" }).click();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Vayan ahora a emergencias");
  await expect(page.locator(".sheet")).toContainText("Dolor abdominal intenso y sostenido");
  await accessible(page);

  await page.reload();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Vayan ahora a emergencias");

  const download = page.waitForEvent("download");
  await page.getByRole("button", { name: "Recordatorios al calendario" }).click();
  const file = await (await download).path();
  expect(readFileSync(file, "utf8")).toContain("Día 5: revisar a Persona de prueba");

  await page.getByRole("button", { name: "Terminar y borrar" }).click();
  await page.getByRole("button", { name: "Borrar", exact: true }).click();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("¿Alguien tiene fiebre?");
  expect(await page.evaluate(() => localStorage.getItem("brote.fiebre"))).toBeNull();
});

test("al bajar la fiebre faltan 48 horas, y al día siguiente la cuenta avanza sola", async ({ page }) => {
  await page.goto("./#/fiebre");
  await page.getByLabel("Otro día").fill(addDays(today, -4));
  await page.getByLabel("De 2 a 64 años").check();
  await page.getByRole("button", { name: "Ver qué hacer hoy" }).click();
  await page.getByRole("button", { name: "Ya no tiene fiebre" }).click();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Bajó la fiebre. Faltan 48 horas de cuidado");
  await page.clock.fastForward("24:00:00");
  await expect(page.getByText("Día 6", { exact: true })).toBeVisible();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Bajó la fiebre. Faltan 24 horas de cuidado");
  await page.clock.fastForward("25:00:00");
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Completó 48 horas sin fiebre");
});

test("la ronda se termina, se recuerda y pone primero el sitio con gusarapos", async ({ page }) => {
  await page.goto("./#/ronda");
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Faltan 8 sitios");
  await page.getByRole("button", { name: "Aquí no hay: Canaletas" }).click();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Faltan 7 sitios");
  await page.getByRole("button", { name: "Tenía gusarapos: Floreros" }).click();
  for (const place of ["Tanque", "Llantas", "Botellas y tarrinas", "Baldes", "Platos de maceta", "Bebedero"]) {
    await page.getByRole("button", { name: `Vaciado: ${place}` }).click();
  }
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Casa revisada");
  await expect(page.locator(".history")).toContainText("Gusarapos en floreros");
  await accessible(page);
  await page.clock.fastForward(170 * 3_600_000);
  await page.reload();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Faltan 7 sitios");
  await expect(page.locator(".places h2").first()).toHaveText("Floreros");
});

test("los datos se descargan y dicen de qué gaceta son", async ({ page, request }) => {
  await page.goto("./#/datos");
  await expect(page.getByText(`La de la semana ${brote.bulletin.week} cuadró entera`)).toBeVisible();
  for (const name of ["CSV para Excel", "Parquet", "JSON"]) {
    const href = await page.getByRole("link", { name, exact: true }).getAttribute("href");
    expect((await request.get(new URL(href ?? "", page.url()).href)).ok()).toBe(true);
  }
  for (const { slug } of brote.provinces)
    expect(await (await request.get(`datos/calendario/${slug}.ics`)).text()).toContain("BEGIN:VEVENT");
});

test("abre sin internet después de la primera visita", async ({ page, context }) => {
  await page.goto("./");
  await page.evaluate(async () => {
    await navigator.serviceWorker.ready;
  });
  await page.reload();
  await context.setOffline(true);
  await page.goto("./#/fiebre");
  await page.reload();
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("¿Alguien tiene fiebre?");
  await page.goto("./#/");
  await expect(page.getByRole("slider")).toBeVisible();
});

test("si no llegan los datos, la guía de la fiebre sigue en pie", async ({ page }) => {
  await page.route("**/datos/brote.json", (route) => route.abort());
  await page.goto("./");
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("No llegaron los datos del dengue");
  await page.getByRole("link", { name: "Alguien tiene fiebre" }).click();
  await expect(page.getByRole("button", { name: "Ver qué hacer hoy" })).toBeVisible();
});

test("nada de lo que se anota sale del teléfono", async ({ page }) => {
  const outside: string[] = [];
  const sent: string[] = [];
  page.on("request", (request) => {
    if (new URL(request.url()).origin !== new URL(page.url() === "about:blank" ? request.url() : page.url()).origin)
      outside.push(request.url());
    if (request.method() !== "GET") sent.push(request.url());
  });
  for (const path of ["", "fiebre", "ronda", "datos"]) {
    await page.goto(`./#/${path}`);
    await page.waitForLoadState("networkidle");
  }
  expect(outside).toEqual([]);
  expect(sent).toEqual([]);
});

for (const path of ["", "fiebre", "ronda", "datos"]) {
  test(`accesible y sin desbordes: /${path}`, async ({ page }) => {
    const errors: string[] = [];
    page.on("console", (message) => message.type() === "error" && errors.push(message.text()));
    page.on("pageerror", (error) => errors.push(error.message));
    await page.goto(`./#/${path}`);
    await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
    await page.waitForLoadState("networkidle");
    await accessible(page);
    await fits(page);
    expect(errors).toEqual([]);
  });
}
