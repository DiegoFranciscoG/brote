/** null si no la midieron; undefined si lo escrito no puede ser la temperatura de una persona. */
export function parseTemperature(text: string): number | null | undefined {
  if (!text.trim()) return null;
  const value = Number(text.trim().replace(",", "."));
  return Number.isFinite(value) && value >= 33 && value <= 43 ? Math.round(value * 10) / 10 : undefined;
}
