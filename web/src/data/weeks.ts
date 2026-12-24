// Semanas epidemiológicas: van de domingo a sábado, y la semana 1 es la primera con al menos cuatro
// días de enero. Todo se calcula en UTC con la fecha sola, para que la hora del teléfono no la mueva.

const DAY = 86_400_000;

export function parseDay(day: string): Date {
  return new Date(`${day.slice(0, 10)}T00:00:00Z`);
}

export function isoDay(date: Date): string {
  return date.toISOString().slice(0, 10);
}

/** La fecha del calendario de la persona, no la de Greenwich. */
export function localDay(now: Date): string {
  const two = (n: number) => String(n).padStart(2, "0");
  return `${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}`;
}

export function addDays(day: string, count: number): string {
  return isoDay(new Date(parseDay(day).getTime() + count * DAY));
}

export function daysBetween(from: string, to: string): number {
  return Math.round((parseDay(to).getTime() - parseDay(from).getTime()) / DAY);
}

/** El domingo en que empieza la semana 1. */
export function firstWeek(year: number): string {
  const fourth = `${year}-01-04`;
  return addDays(fourth, -parseDay(fourth).getUTCDay());
}

export function weekStart(year: number, week: number): string {
  return addDays(firstWeek(year), (week - 1) * 7);
}

export function weekOf(day: string): { year: number; week: number } {
  const calendar = parseDay(day).getUTCFullYear();
  for (const year of [calendar + 1, calendar, calendar - 1]) {
    const since = daysBetween(firstWeek(year), day);
    if (since >= 0) return { year, week: Math.floor(since / 7) + 1 };
  }
  throw new RangeError(day);
}
