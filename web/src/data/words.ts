// Cómo se dicen las cifras. Todo lo que se lee en la página con un número pasa por aquí.
import type { Now } from "./types";
import { addDays, parseDay } from "./weeks";

const whole = new Intl.NumberFormat("es-EC", { maximumFractionDigits: 0, useGrouping: "always" });
const tenth = new Intl.NumberFormat("es-EC", { maximumFractionDigits: 1 });
const MONTHS = [
  "enero",
  "febrero",
  "marzo",
  "abril",
  "mayo",
  "junio",
  "julio",
  "agosto",
  "septiembre",
  "octubre",
  "noviembre",
  "diciembre",
];
const DAYS = ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"];

export const count = (n: number): string => whole.format(Math.round(n));
export const decimal = (n: number): string => tenth.format(n);
export const percent = (share: number, digits: 0 | 1 = 1): string =>
  `${(digits ? tenth : whole).format(share * 100)} %`;

export function cases(n: number): string {
  const rounded = Math.round(n);
  return rounded === 1 ? "1 caso" : `${count(rounded)} casos`;
}

export function longDay(day: string): string {
  const date = parseDay(day);
  return `${date.getUTCDate()} de ${MONTHS[date.getUTCMonth()]}`;
}

/** Día en Ecuador de un instante en UTC: a las siete de la noche allá ya es mañana en UTC. */
export function dayInEcuador(instant: string): string {
  return new Date(Date.parse(instant) - 5 * 3_600_000).toISOString().slice(0, 10);
}

export function shortDay(day: string): string {
  const date = parseDay(day);
  return `${date.getUTCDate()} ${MONTHS[date.getUTCMonth()]?.slice(0, 3)}`;
}

export function weekday(day: string): string {
  return `${DAYS[parseDay(day).getUTCDay()]}`;
}

export function monthName(day: string): string {
  return MONTHS[parseDay(day).getUTCMonth()] ?? "";
}

/** "del 6 al 12 de diciembre", o "del 29 de noviembre al 5 de diciembre" si cambia el mes. */
export function weekSpan(starts: string): string {
  const ends = addDays(starts, 6);
  const [a, b] = [parseDay(starts), parseDay(ends)];
  return a.getUTCMonth() === b.getUTCMonth()
    ? `del ${a.getUTCDate()} al ${longDay(ends)}`
    : `del ${longDay(starts)} al ${longDay(ends)}`;
}

export function shortSpan(starts: string): string {
  const ends = addDays(starts, 6);
  const [a, b] = [parseDay(starts), parseDay(ends)];
  return a.getUTCMonth() === b.getUTCMonth()
    ? `${a.getUTCDate()} al ${shortDay(ends)}`
    : `${shortDay(starts)} al ${shortDay(ends)}`;
}

/** Lo que sigue al nombre del lugar en el titular. */
export function headline(now: Now | null, total: number, year: number): string {
  if (!now) return `suma ${cases(total)} de dengue en ${year}`;
  switch (now.state) {
    case "casi-nada":
      return "casi no tiene dengue ahora";
    case "bajo":
      return "tiene menos dengue de lo normal";
    case "normal":
      return "tiene el dengue normal para estas semanas";
    case "alto":
      if (now.times === null) return "tiene dengue donde casi nunca hay";
      return now.times < 2 ? "tiene más dengue de lo normal" : `tiene ${count(now.times)} veces el dengue normal`;
  }
}

/** La frase con las dos cuentas detrás del titular: cuánto hay y cuánto solía haber. */
export function explanation(now: Now): string {
  const have = `En las últimas cuatro semanas con dato hubo ${perWeek(now.cases)}.`;
  if (now.high < 1) return `${have} En los cinco años anteriores, por estas fechas, lo usual fue ninguno.`;
  const [low, high] = [Math.round(now.low), Math.round(now.high)];
  const usual = low === high ? `alrededor de ${count(high)}` : `entre ${count(low)} y ${count(high)}`;
  return `${have} En los cinco años anteriores, por estas fechas, lo usual fue ${usual}.`;
}

function perWeek(n: number): string {
  if (n < 1) return "menos de un caso por semana";
  return `${cases(n)} por semana`;
}
