// La geometría de la llanta: cada semana es un taco que sale del caucho, tan largo como sus casos.
import type { Week } from "../data/series";

export const SIZE = 1000;
export const CENTER = SIZE / 2;
export const TIRE = 318;
export const REACH = 150;
/** Dos espacios vacíos separan la semana más vieja de la más lejana. */
export const GAP = 2;

const point = (radius: number, degrees: number): string => {
  const a = ((degrees - 90) * Math.PI) / 180;
  return `${(CENTER + radius * Math.cos(a)).toFixed(1)} ${(CENTER + radius * Math.sin(a)).toFixed(1)}`;
};

export const step = (count: number): number => 360 / (count + GAP);

/** Un taco: sector de anillo entre dos radios, centrado en su semana. */
export function lug(index: number, count: number, from: number, to: number, fill = 0.76): string {
  const wide = (step(count) * fill) / 2;
  const at = index * step(count);
  // Los lados son paralelos, como en un taco de verdad: arriba ocupa el mismo ancho que abajo.
  const narrow = (wide * TIRE) / Math.max(to, 1);
  const base = (wide * TIRE) / Math.max(from, 1);
  return `M${point(from, at - base)}L${point(to, at - narrow)}A${to} ${to} 0 0 1 ${point(to, at + narrow)}L${point(from, at + base)}A${from} ${from} 0 0 0 ${point(from, at - base)}Z`;
}

/** La línea de lo normal: un arco por semana, unidos por escalones. */
export function normalLine(weeks: Week[], radius: (cases: number) => number): string {
  const count = weeks.length;
  const half = step(count) / 2;
  let path = "";
  weeks.forEach((week, k) => {
    if (!week.normal) return;
    const r = radius(week.normal.high);
    const at = k * step(count);
    path += `${path ? "L" : "M"}${point(r, at - half)}A${r.toFixed(1)} ${r.toFixed(1)} 0 0 1 ${point(r, at + half)}`;
  });
  return path;
}

export function top(weeks: Week[]): number {
  return Math.max(1, ...weeks.map((w) => Math.max(w.reported ?? 0, w.forecast?.high50 ?? 0, w.normal?.high ?? 0)));
}

/** Cuántas semanas gira la llanta al mover el dedo de un punto a otro. */
export function turned(from: { x: number; y: number }, to: { x: number; y: number }, count: number): number {
  let degrees = ((Math.atan2(to.y, to.x) - Math.atan2(from.y, from.x)) * 180) / Math.PI;
  if (degrees > 180) degrees -= 360;
  if (degrees < -180) degrees += 360;
  return -degrees / step(count);
}

export const clamp = (value: number, low: number, high: number): number => Math.min(high, Math.max(low, value));
