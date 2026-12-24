// La hoja para el médico: lo que preguntan al llegar, en el orden en que lo preguntan.
import type { Brote, Province } from "../data/types";
import { localDay } from "../data/weeks";
import { count, decimal, longDay, weekSpan } from "../data/words";
import { AGES, CONDITIONS, SIGNS } from "./guide";
import { type Check, dayOfIllness, type Patient } from "./rules";

export interface Line {
  label: string;
  value: string;
}

export interface Sheet {
  title: string;
  lines: Line[];
  checks: { when: string; temperature: string; notes: string }[];
  place: string | null;
}

export function moment(at: string): string {
  const date = new Date(at);
  const two = (n: number) => String(n).padStart(2, "0");
  return `${longDay(localDay(date))}, ${two(date.getHours())}:${two(date.getMinutes())}`;
}

export function clinical(check: Check): string {
  const parts = check.signs.map((id) => SIGNS.find((sign) => sign.id === id)?.clinical ?? id);
  if (!check.drinks) parts.push("No tolera líquidos");
  if (!check.urinates) parts.push("Más de 6 horas sin orinar");
  if (parts.length === 0) parts.push("Sin señales de alarma; bebe y orina");
  if (check.given.trim()) parts.push(`Recibió: ${check.given.trim()}`);
  return `${parts.join(". ")}.`;
}

export function buildSheet(
  patient: Patient,
  now: Date,
  province: Province | null,
  bulletin: Brote["bulletin"] | null,
): Sheet {
  const conditions = patient.conditions.map((id) => CONDITIONS.find((c) => c.id === id)?.text ?? id);
  const temperatures = patient.checks.flatMap((check) => (check.temperature === null ? [] : [check.temperature]));
  const lines: Line[] = [
    { label: "Primer día de fiebre", value: longDay(patient.start) },
    { label: "Día de enfermedad", value: `${dayOfIllness(patient.start, now)}` },
    { label: "Edad", value: AGES.find((age) => age.id === patient.age)?.text ?? "" },
    { label: "Condiciones", value: conditions.length ? conditions.join(", ") : "Ninguna anotada" },
    {
      label: "Temperatura más alta",
      value: temperatures.length ? `${decimal(Math.max(...temperatures))} °C` : "No se midió",
    },
    { label: "Sin fiebre desde", value: patient.feverEnd ? moment(patient.feverEnd) : "Sigue con fiebre" },
  ];
  const last = province?.weekly?.[bulletin?.year ?? 0]?.[(bulletin?.week ?? 0) - 1];
  const place =
    province && bulletin && last !== undefined
      ? `${province.name} notificó ${count(last)} casos de dengue en la semana ${weekSpan(bulletin.starts)} (gaceta ${bulletin.week} del Ministerio de Salud, dato preliminar).`
      : null;
  return {
    title: patient.name.trim() || "Persona con fiebre",
    lines,
    checks: [...patient.checks].reverse().map((check) => ({
      when: moment(check.at),
      temperature: check.temperature === null ? "" : `${decimal(check.temperature)} °C`,
      notes: clinical(check),
    })),
    place,
  };
}

export function asText(sheet: Sheet): string {
  const out = [sheet.title, ...sheet.lines.map((line) => `${line.label}: ${line.value}`), ""];
  for (const check of sheet.checks)
    out.push(`${check.when}${check.temperature ? `, ${check.temperature}` : ""}: ${check.notes}`);
  if (sheet.place) out.push("", sheet.place);
  out.push("", "Anotado por la familia con brote. No es un diagnóstico.");
  return out.join("\n");
}
