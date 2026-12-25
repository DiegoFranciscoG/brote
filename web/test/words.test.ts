import { describe, expect, it } from "vitest";
import type { Now } from "../src/data/types";
import { cases, count, dayInEcuador, explanation, headline, shortSpan, weekSpan } from "../src/data/words";

const now = (over: Partial<Now>): Now => ({
  cases: 572.5,
  normal: 33.25,
  low: 23.9,
  high: 49.25,
  state: "alto",
  times: 17.2,
  ...over,
});

describe("cómo se dicen las cifras", () => {
  it("escribe miles y singulares", () => {
    expect(count(56629)).toBe("56.629");
    expect(count(1949)).toBe("1.949");
    expect(cases(1)).toBe("1 caso");
    expect(cases(0)).toBe("0 casos");
  });

  it("dice el día de Ecuador, no el de Greenwich", () => {
    expect(dayInEcuador("2026-12-25T00:31:28Z")).toBe("2026-12-24");
    expect(dayInEcuador("2026-12-25T11:17:00Z")).toBe("2026-12-25");
  });

  it("nombra la semana aunque cambie de mes", () => {
    expect(weekSpan("2026-12-06")).toBe("del 6 al 12 de diciembre");
    expect(weekSpan("2026-11-29")).toBe("del 29 de noviembre al 5 de diciembre");
    expect(shortSpan("2026-12-27")).toBe("27 dic al 2 ene");
  });

  it("no dice cuántas veces cuando lo normal es cero", () => {
    expect(headline(now({}), 16663, 2026)).toBe("tiene 17 veces el dengue normal");
    expect(headline(now({ times: null, normal: 0.2 }), 901, 2026)).toBe("tiene dengue donde casi nunca hay");
    expect(headline(now({ times: 1.6 }), 901, 2026)).toBe("tiene más dengue de lo normal");
    expect(headline(null, 18, 2026)).toBe("suma 18 casos de dengue en 2026");
  });

  it("siempre muestra las dos cuentas", () => {
    expect(explanation(now({}))).toContain("573 casos por semana");
    expect(explanation(now({}))).toContain("entre 24 y 49");
    expect(explanation(now({ low: 0, high: 0.25 }))).toContain("lo usual fue ninguno");
    expect(explanation(now({ low: 1.1, high: 1.3 }))).toContain("alrededor de 1");
  });
});
