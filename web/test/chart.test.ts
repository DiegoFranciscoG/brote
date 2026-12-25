import * as fc from "fast-check";
import { describe, expect, it } from "vitest";
import { currentForecast, daysOld, hits, recentRate, timeline } from "../src/data/series";
import type { Brote, Province } from "../src/data/types";
import { addDays } from "../src/data/weeks";
import { niceTop } from "../src/home/scale";
import { CENTER, clamp, lug, normalLine, step, TIRE, top, turned } from "../src/home/wheel";

// Provincia inventada: solo sirve para probar cuentas y nunca llega a la página.
const flat = (n: number, length = 52) => Array.from({ length }, () => n);
const province: Province = {
  code: "99",
  name: "Prueba",
  slug: "prueba",
  region: "costa",
  cases: 490,
  warning: 0,
  severe: 0,
  rate: 49,
  weekly: { "2025": flat(5, 53), "2026": flat(10, 49) },
  normal: {
    "2025": { low: flat(1), middle: flat(2), high: flat(3) },
    "2026": { low: flat(1), middle: flat(2), high: flat(4) },
    "2027": { low: flat(0), middle: flat(1), high: flat(2) },
  },
  now: { cases: 10, normal: 2, low: 1, high: 4, state: "alto", times: 5 },
  gain: 0.1,
  forecast: Array.from({ length: 6 }, (_, k) => ({
    year: k < 3 ? 2026 : 2027,
    week: k < 3 ? 50 + k : k - 2,
    starts: addDays("2026-12-13", 7 * k),
    low90: 1,
    low50: 5,
    central: 10,
    high50: 20,
    high90: 40,
  })),
};
const bulletin = {
  year: 2026,
  week: 49,
  starts: "2026-12-06",
  ends: "2026-12-12",
  cutoff: "2026-12-12",
  cases: 1,
  deaths: 0,
  checks: 1,
  url: "",
} satisfies Brote["bulletin"];

describe("la fila de semanas", () => {
  it("une lo notificado con lo calculado sin saltarse el cambio de año", () => {
    const weeks = timeline(province, bulletin, 60);
    expect(weeks).toHaveLength(66);
    expect(weeks[59]).toMatchObject({ year: 2026, week: 49, reported: 10, starts: "2026-12-06" });
    expect(weeks[10]).toMatchObject({ year: 2025, week: 53, reported: 5, normal: { high: 3 } });
    expect(weeks[63]).toMatchObject({ year: 2027, week: 1, reported: null, normal: { high: 2 } });
    for (let k = 1; k < weeks.length; k++) expect(weeks[k]?.starts).toBe(addDays(weeks[k - 1]?.starts ?? "", 7));
  });

  it("encuentra la semana de hoy y la tasa reciente", () => {
    expect(currentForecast(province, "2026-12-26")?.week).toBe(51);
    expect(currentForecast(province, "2026-12-12")).toBeNull();
    expect(recentRate(province)).toBeCloseTo(4);
    expect(recentRate({ ...province, now: null })).toBeNull();
    expect(daysOld(bulletin, "2026-12-24")).toBe(12);
  });
});

describe("cuánto acierta", () => {
  it("junta las distancias según cuántas predicciones tiene cada una", () => {
    const rows = [
      { predictions: 300, inside50: 0.4, inside90: 0.9 },
      { predictions: 100, inside50: 0.6, inside90: 0.7 },
    ];
    expect(hits(rows)).toEqual([45, 85]);
    expect(hits([])).toEqual([0, 0]);
  });
});

describe("la llanta", () => {
  it("da la vuelta completa con un espacio entre la primera y la última semana", () => {
    expect(step(52) * 54).toBeCloseTo(360);
  });

  it("dibuja tacos que empiezan en el caucho", () => {
    expect(lug(0, 52, TIRE, TIRE + 100)).toMatch(/^M\d/);
    expect(lug(0, 52, TIRE, TIRE + 100)).not.toContain("NaN");
    expect(normalLine(timeline(province, bulletin, 46), (n) => TIRE + n)).toContain("A");
    expect(top(timeline(province, bulletin, 46))).toBe(20);
    expect(CENTER).toBe(500);
  });

  it("arrastrar un taco hacia la izquierda avanza una semana", () => {
    const angle = (step(52) * Math.PI) / 180;
    const moved = turned({ x: 0, y: -100 }, { x: -100 * Math.sin(angle), y: -100 * Math.cos(angle) }, 52);
    expect(moved).toBeCloseTo(1);
    // Cruzar la izquierda, donde el ángulo salta de 180 a -180, no da media vuelta.
    expect(Math.abs(turned({ x: -100, y: 1 }, { x: -100, y: -1 }, 52))).toBeLessThan(1);
    expect(clamp(9, 0, 5)).toBe(5);
  });
});

describe("la escala", () => {
  it("cubre siempre el valor más alto con marcas enteras", () => {
    fc.assert(
      fc.property(fc.integer({ min: 0, max: 200_000 }), (highest) => {
        const { top: limit, ticks } = niceTop(highest);
        expect(limit).toBeGreaterThanOrEqual(highest);
        expect(ticks.every(Number.isInteger)).toBe(true);
        expect(ticks.length).toBeLessThanOrEqual(6);
      }),
    );
  });
});
