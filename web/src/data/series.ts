// Junta lo notificado, lo normal y lo calculado en una sola fila de semanas.
import type { Brote, ForecastWeek, Normal, Province } from "./types";
import { addDays, daysBetween, weekOf, weekStart } from "./weeks";

export interface Week {
  year: number;
  week: number;
  starts: string;
  /** Lo que notificó el Ministerio, o null si la semana aún no tiene dato. */
  reported: number | null;
  forecast: ForecastWeek | null;
  normal: { low: number; middle: number; high: number } | null;
}

function normalAt(normal: Record<string, Normal> | null, year: number, week: number): Week["normal"] {
  const range = normal?.[year];
  // La semana 53 casi nunca existe: se compara con la 52.
  const at = Math.min(week, range?.high.length ?? 0) - 1;
  if (!range || at < 0) return null;
  return { low: range.low[at] ?? 0, middle: range.middle[at] ?? 0, high: range.high[at] ?? 0 };
}

/** Las últimas `past` semanas con dato y, detrás, las que calculó el modelo. */
export function timeline(province: Province, bulletin: Brote["bulletin"], past: number): Week[] {
  const last = weekStart(bulletin.year, bulletin.week);
  const weeks: Week[] = [];
  for (let back = past - 1; back >= 0; back--) {
    const starts = addDays(last, -7 * back);
    const { year, week } = weekOf(starts);
    weeks.push({
      year,
      week,
      starts,
      reported: province.weekly?.[year]?.[week - 1] ?? null,
      forecast: null,
      normal: normalAt(province.normal, year, week),
    });
  }
  for (const forecast of province.forecast) {
    const { year, week, starts } = forecast;
    weeks.push({ year, week, starts, reported: null, forecast, normal: normalAt(province.normal, year, week) });
  }
  return weeks;
}

/** Casos de las últimas cuatro semanas por cada 100 mil habitantes, con la población que usa la gaceta. */
export function recentRate(province: Province): number | null {
  if (!province.now || !province.cases) return null;
  return (province.now.cases * 4 * province.rate) / province.cases;
}

/** La semana de hoy, si está entre las que calculó el modelo. */
export function currentForecast(province: Province, today: string): ForecastWeek | null {
  return province.forecast.find((f) => f.starts <= today && today < addDays(f.starts, 7)) ?? null;
}

/** De cada cien veces, cuántas cayó el número real en cada franja, juntando todas las distancias. */
export function hits(rows: { predictions: number; inside50: number; inside90: number }[]): [number, number] {
  const total = rows.reduce((sum, row) => sum + row.predictions, 0);
  const share = (pick: (row: (typeof rows)[number]) => number) =>
    Math.round((100 * rows.reduce((sum, row) => sum + pick(row) * row.predictions, 0)) / Math.max(1, total));
  return [share((row) => row.inside50), share((row) => row.inside90)];
}

/** Días desde el último día contado. Las gacetas salen cada semana: con más de tres, algo pasó. */
export function daysOld(bulletin: Brote["bulletin"], today: string): number {
  return daysBetween(bulletin.cutoff, today);
}
