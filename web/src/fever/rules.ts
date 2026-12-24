// Qué toca hacer hoy con la persona que tiene fiebre. Son funciones puras: entra lo anotado y la hora,
// sale el consejo. No adivina si es dengue; ordena lo que las guías piden vigilar.
import { addDays, daysBetween, localDay } from "../data/weeks";
import type { AgeId, ConditionId, SignId } from "./guide";

export interface Check {
  /** Momento en que se anotó, en ISO. */
  at: string;
  signs: SignId[];
  drinks: boolean;
  urinates: boolean;
  temperature: number | null;
  /** Qué medicina le dieron, tal como la persona lo escribe. */
  given: string;
}

export interface Patient {
  name: string;
  /** Primer día de fiebre, AAAA-MM-DD. */
  start: string;
  age: AgeId;
  conditions: ConditionId[];
  province: string | null;
  checks: Check[];
  /** Desde cuándo está sin fiebre y sin medicina para bajarla, en ISO. */
  feverEnd: string | null;
  /** Última vez que la vio un médico, en ISO. */
  seen: string | null;
}

export type Level = "casa" | "cuidado" | "medico" | "emergencia" | "alta";
export type Reason =
  | "senal"
  | "no-orina"
  | "no-bebe"
  | "riesgo"
  | "fiebre-larga"
  | "sin-ver"
  | "dias-criticos"
  | "bajo-la-fiebre"
  | "primeros-dias"
  | "recuperada";

export interface Advice {
  level: Level;
  reason: Reason;
  day: number;
  /** Señales que llevan a emergencias, de la anotación más reciente que las tenga. */
  signs: SignId[];
  /** Horas que faltan para completar 48 sin fiebre. */
  hoursLeft: number | null;
}

export const CRITICAL_FIRST = 3;
export const CRITICAL_LAST = 7;
export const WATCH_HOURS = 48;
const HOUR = 3_600_000;

/** Día 1 es el primer día con fiebre. */
export function dayOfIllness(start: string, now: Date): number {
  return daysBetween(start, localDay(now)) + 1;
}

export function atRisk(patient: Pick<Patient, "age" | "conditions">): boolean {
  return patient.age !== "2-a-64" || patient.conditions.length > 0;
}

function hoursSince(moment: string, now: Date): number {
  return (now.getTime() - new Date(moment).getTime()) / HOUR;
}

function after(moment: string, reference: string | null): boolean {
  return reference === null || new Date(moment).getTime() > new Date(reference).getTime();
}

export function advise(patient: Patient, now: Date): Advice {
  const day = dayOfIllness(patient.start, now);
  const without = patient.feverEnd === null ? null : Math.max(0, hoursSince(patient.feverEnd, now));
  const hoursLeft = without === null ? null : Math.max(0, Math.ceil(WATCH_HOURS - without));
  const make = (level: Level, reason: Reason, signs: SignId[] = []): Advice => ({
    level,
    reason,
    day,
    signs,
    hoursLeft,
  });

  // Una señal de alarma no se borra con una anotación mejor: solo un médico la descarta.
  const pending = patient.checks.filter((check) => after(check.at, patient.seen));
  const alarmed = pending.filter((check) => check.signs.length > 0).at(-1);
  if (alarmed) return make("emergencia", "senal", alarmed.signs);

  const latest = pending.at(-1);
  if (latest && !latest.urinates) return make("medico", "no-orina");
  if (latest && !latest.drinks) return make("medico", "no-bebe");

  if (without !== null && without >= WATCH_HOURS) return make("alta", "recuperada");
  if (patient.feverEnd === null && day > CRITICAL_LAST && !seenLately(patient, now))
    return make("medico", "fiebre-larga");
  if (atRisk(patient) && patient.seen === null) return make("medico", "riesgo");
  if (without !== null) return make("cuidado", "bajo-la-fiebre");
  if (day >= CRITICAL_FIRST) return make("cuidado", patient.seen === null ? "sin-ver" : "dias-criticos");
  return make("casa", "primeros-dias");
}

/** La guía pide control cada 24 a 48 horas. */
function seenLately(patient: Patient, now: Date): boolean {
  return patient.seen !== null && hoursSince(patient.seen, now) < WATCH_HOURS;
}

export type Phase = "fiebre" | "critica" | "despues";

/** La línea de días que se dibuja: del primero al décimo, con los de más cuidado marcados. */
export function daysAhead(start: string): { day: number; date: string; phase: Phase }[] {
  return Array.from({ length: 10 }, (_, k) => {
    const day = k + 1;
    const phase: Phase = day < CRITICAL_FIRST ? "fiebre" : day <= CRITICAL_LAST ? "critica" : "despues";
    return { day, date: addDays(start, k), phase };
  });
}

/** Lo que se puede anotar como primer día: hasta dos semanas atrás y nunca en el futuro. */
export function validStart(start: string, now: Date): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(start) || Number.isNaN(Date.parse(start))) return false;
  const day = dayOfIllness(start, now);
  return day >= 1 && day <= 15;
}
