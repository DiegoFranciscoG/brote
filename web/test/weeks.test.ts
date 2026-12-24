import * as fc from "fast-check";
import { describe, expect, it } from "vitest";
import { addDays, daysBetween, firstWeek, localDay, weekOf, weekStart } from "../src/data/weeks";

const day = fc.integer({ min: 0, max: 20_000 }).map((n) => addDays("2000-01-01", n));

describe("semanas epidemiológicas", () => {
  it("empiezan donde dice el calendario del Ministerio", () => {
    expect(firstWeek(2026)).toBe("2026-01-04");
    expect(weekStart(2026, 49)).toBe("2026-12-06");
    expect(firstWeek(2021)).toBe("2021-01-03");
    expect(weekOf("2021-01-02")).toEqual({ year: 2020, week: 53 });
    expect(weekOf("2027-01-02")).toEqual({ year: 2026, week: 52 });
  });

  it("toda fecha cae en la semana que la contiene", () => {
    fc.assert(
      fc.property(day, (d) => {
        const { year, week } = weekOf(d);
        const since = daysBetween(weekStart(year, week), d);
        expect(since).toBeGreaterThanOrEqual(0);
        expect(since).toBeLessThan(7);
        expect(week).toBeGreaterThanOrEqual(1);
        expect(week).toBeLessThanOrEqual(53);
      }),
    );
  });

  it("usa el día de la persona y no el de Greenwich", () => {
    const night = new Date(2026, 11, 24, 23, 30);
    expect(localDay(night)).toBe("2026-12-24");
  });
});
