/** Un tope redondo y sus marcas: 1, 2 o 5 por una potencia de diez. */
export function niceTop(highest: number, marks = 4): { top: number; ticks: number[] } {
  const rough = Math.max(highest, 4) / marks;
  const power = 10 ** Math.floor(Math.log10(rough));
  const unit =
    [1, 2, 2.5, 5, 10].map((m) => m * power).find((step) => step >= rough && Number.isInteger(step)) ?? 10 * power;
  const top = unit * Math.ceil(highest / unit) || unit;
  return { top, ticks: Array.from({ length: Math.round(top / unit) + 1 }, (_, k) => k * unit) };
}
