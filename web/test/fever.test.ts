import * as fc from "fast-check";
import { describe, expect, it } from "vitest";
import { fold, reminders } from "../src/fever/calendar";
import { AGES, CONDITIONS, SIGNS, SOURCES } from "../src/fever/guide";
import { advise, atRisk, type Check, dayOfIllness, daysAhead, type Patient, validStart } from "../src/fever/rules";
import { asText, buildSheet } from "../src/fever/sheet";
import { parseTemperature } from "../src/fever/temperature";

const at = (day: number, hour = 10) => new Date(2026, 11, day, hour);
const check = (when: Date, over: Partial<Check> = {}): Check => ({
  at: when.toISOString(),
  signs: [],
  drinks: true,
  urinates: true,
  temperature: null,
  given: "",
  ...over,
});
const patient = (over: Partial<Patient> = {}): Patient => ({
  name: "",
  start: "2026-12-21",
  age: "2-a-64",
  conditions: [],
  province: null,
  checks: [],
  feverEnd: null,
  seen: null,
  ...over,
});

describe("qué toca hacer hoy", () => {
  it("cuenta como día 1 el primer día de fiebre", () => {
    expect(dayOfIllness("2026-12-21", at(21, 23))).toBe(1);
    expect(dayOfIllness("2026-12-21", at(24, 0))).toBe(4);
  });

  it("los dos primeros días se queda en casa y del 3 al 7 pide más cuidado", () => {
    expect(advise(patient(), at(22)).level).toBe("casa");
    expect(advise(patient(), at(23))).toMatchObject({ level: "cuidado", reason: "sin-ver", day: 3 });
    expect(advise(patient({ seen: at(22).toISOString() }), at(25))).toMatchObject({
      level: "cuidado",
      reason: "dias-criticos",
    });
  });

  it("cualquiera de las señales manda a emergencias, el día que sea y con cualquier otra respuesta", () => {
    fc.assert(
      fc.property(
        fc.constantFrom(...SIGNS.map((s) => s.id)),
        fc.integer({ min: 0, max: 12 }),
        fc.boolean(),
        fc.boolean(),
        fc.boolean(),
        fc.constantFrom(...AGES.map((a) => a.id)),
        fc.subarray(CONDITIONS.map((c) => c.id)),
        (sign, days, drinks, urinates, ended, age, conditions) => {
          const now = at(21 + days, 12);
          const advice = advise(
            patient({
              age,
              conditions,
              feverEnd: ended ? at(21).toISOString() : null,
              checks: [check(now, { signs: [sign], drinks, urinates })],
            }),
            now,
          );
          expect(advice.level).toBe("emergencia");
          expect(advice.signs).toEqual([sign]);
        },
      ),
    );
  });

  it("una revisión buena después no borra la señal; que la vea un médico, sí", () => {
    const checks = [check(at(24, 8), { signs: ["abdomen"] }), check(at(24, 12))];
    expect(advise(patient({ checks }), at(24, 13)).level).toBe("emergencia");
    expect(advise(patient({ checks, seen: at(24, 11).toISOString() }), at(24, 13)).level).toBe("cuidado");
  });

  it("sin orinar o sin tomar líquido la ve un médico hoy", () => {
    expect(advise(patient({ checks: [check(at(22), { urinates: false })] }), at(22, 11)).reason).toBe("no-orina");
    expect(advise(patient({ checks: [check(at(22), { drinks: false })] }), at(22, 11)).reason).toBe("no-bebe");
  });

  it("por edad o condición no se queda en casa sin que la vea un médico", () => {
    for (const { id } of CONDITIONS) expect(advise(patient({ conditions: [id] }), at(21)).reason).toBe("riesgo");
    expect(atRisk(patient({ age: "hasta-1" }))).toBe(true);
    expect(atRisk(patient({ age: "65-o-mas" }))).toBe(true);
    expect(atRisk(patient())).toBe(false);
    expect(advise(patient({ conditions: ["asma"], seen: at(21, 9).toISOString() }), at(21)).level).toBe("casa");
  });

  it("cuando baja la fiebre vigila 48 horas completas", () => {
    const calm = patient({ feverEnd: at(25, 10).toISOString(), seen: at(24).toISOString() });
    expect(advise(calm, at(25, 10))).toMatchObject({ level: "cuidado", reason: "bajo-la-fiebre", hoursLeft: 48 });
    expect(advise(calm, at(27, 9))).toMatchObject({ level: "cuidado", hoursLeft: 1 });
    expect(advise(calm, at(27, 10))).toMatchObject({ level: "alta", reason: "recuperada" });
  });

  it("más de siete días de fiebre es motivo para ir al médico", () => {
    expect(advise(patient(), at(28)).reason).toBe("fiebre-larga");
    expect(advise(patient({ seen: at(27, 12).toISOString() }), at(28)).reason).toBe("dias-criticos");
  });

  it("nunca aconseja quedarse en casa a partir del día 3", () => {
    fc.assert(
      fc.property(fc.integer({ min: 3, max: 15 }), fc.boolean(), (day, seen) => {
        const now = at(20 + day);
        expect(advise(patient({ seen: seen ? at(21).toISOString() : null }), now).level).not.toBe("casa");
      }),
    );
  });

  it("solo acepta un comienzo de las últimas dos semanas", () => {
    expect(validStart("2026-12-24", at(24))).toBe(true);
    expect(validStart("2026-12-25", at(24))).toBe(false);
    expect(validStart("2026-12-10", at(24))).toBe(true);
    expect(validStart("2026-12-09", at(24))).toBe(false);
    expect(validStart("", at(24))).toBe(false);
    expect(validStart("2026-13-40", at(24))).toBe(false);
  });

  it("marca del 3 al 7 como los días de más cuidado", () => {
    expect(
      daysAhead("2026-12-30")
        .filter((d) => d.phase === "critica")
        .map((d) => d.day),
    ).toEqual([3, 4, 5, 6, 7]);
    expect(daysAhead("2026-12-30")[3]?.date).toBe("2027-01-02");
  });
});

describe("la guía", () => {
  it("cada señal cita una fuente que existe", () => {
    for (const sign of SIGNS) expect(SOURCES[sign.source].url).toMatch(/^https:\/\//);
    expect(new Set(SIGNS.map((s) => s.id)).size).toBe(SIGNS.length);
  });
});

describe("la hoja para el médico", () => {
  it("dice lo anotado con palabras de médico, de lo más nuevo a lo más viejo", () => {
    const sheet = buildSheet(
      patient({
        checks: [
          check(at(23, 8), { temperature: 39.1, given: "paracetamol 08:00" }),
          check(at(24, 7), { signs: ["vomito"], temperature: 37.2, urinates: false }),
        ],
      }),
      at(24),
      null,
      null,
    );
    const text = asText(sheet);
    expect(text).toContain("Día de enfermedad: 4");
    expect(text).toContain("Temperatura más alta: 39,1 °C");
    expect(text).toContain("Vómitos persistentes. Más de 6 horas sin orinar.");
    expect(text).toContain("Recibió: paracetamol 08:00.");
    expect(text).toContain("No es un diagnóstico.");
    expect(sheet.checks[0]?.when).toBe("24 de diciembre, 07:00");
    expect(sheet.place).toBeNull();
  });
});

describe("la temperatura", () => {
  it("acepta coma y punto, y rechaza lo que no es una temperatura", () => {
    expect(parseTemperature("38,5")).toBe(38.5);
    expect(parseTemperature("39.04")).toBe(39);
    expect(parseTemperature("  ")).toBeNull();
    for (const bad of ["385", "20", "fiebre"]) expect(parseTemperature(bad)).toBeUndefined();
  });
});

describe("los recordatorios", () => {
  it("son tres al día del 3 al 7, solo hacia adelante", () => {
    const file = reminders(patient(), at(23, 9), "https://ejemplo.test/#/fiebre");
    expect(file.match(/BEGIN:VEVENT/g)).toHaveLength(14);
    expect(file).toContain("DTSTART:20261223T130000");
    expect(file).not.toContain("DTSTART:20261223T070000");
    expect(file.endsWith("END:VCALENDAR\r\n")).toBe(true);
  });

  it("agrega el final de las 48 horas", () => {
    expect(reminders(patient({ feverEnd: at(28, 9).toISOString() }), at(28, 10), "x")).toContain(
      "DTSTART:20261230T090000",
    );
  });

  it("corta las líneas a 75 octetos sin perder letras", () => {
    fc.assert(
      fc.property(
        fc.string({ unit: "grapheme", maxLength: 300 }).filter((s) => !/[\r\n]/.test(s)),
        (text) => {
          const folded = fold(text);
          for (const line of folded.split("\r\n"))
            expect(new TextEncoder().encode(line).length).toBeLessThanOrEqual(75);
          expect(folded.replaceAll("\r\n ", "")).toBe(text);
        },
      ),
    );
  });
});
