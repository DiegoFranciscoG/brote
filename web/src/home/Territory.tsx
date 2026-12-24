import { createMemo, createSignal, For, Show } from "solid-js";
import { recentRate } from "../data/series";
import type { Brote, Province } from "../data/types";
import { cases, count, decimal } from "../data/words";
import map from "./map.json";

/** Casos por 100 mil habitantes en cuatro semanas. Cortes fijos: así el color significa lo mismo cada semana. */
export const CUTS = [2, 10, 30, 80] as const;
export const shade = (rate: number | null): string =>
  rate === null ? "none" : String(CUTS.filter((cut) => rate >= cut).length);
const LEGEND = ["menos de 2", "2 a 10", "10 a 30", "30 a 80", "80 o más"];

export function Territory(props: { brote: Brote; chosen: Province; choose: (slug: string) => void }) {
  const [pointed, setPointed] = createSignal<string | null>(null);
  const byCode = createMemo(() => new Map(props.brote.provinces.map((p) => [p.code, p])));
  const ranked = createMemo(() =>
    [...props.brote.provinces].sort((a, b) => (recentRate(b) ?? -1) - (recentRate(a) ?? -1)),
  );
  const shown = () => byCode().get(pointed() ?? "") ?? props.chosen;
  const [x, y, w, h] = map.inset as [number, number, number, number];

  return (
    <section class="territory" aria-labelledby="mapa">
      <div class="words">
        <h2 id="mapa">Dónde está más fuerte</h2>
        <p>Casos de las últimas cuatro semanas por cada 100 mil habitantes. Así se puede comparar a Guayas con Napo.</p>
      </div>
      <div class="map">
        {/* El mapa repite la lista de al lado, que es la que se lee y se recorre con teclado. */}
        <svg viewBox={`0 0 ${map.width} ${map.height}`} aria-hidden="true">
          <defs>
            <pattern id="sin-dato" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
              <rect width="7" height="7" class="blank" />
              <line x1="0" y1="0" x2="0" y2="7" class="hatch" />
            </pattern>
          </defs>
          <rect class="inset" x={x} y={y} width={w} height={h} />
          <For each={map.shapes}>
            {(shape) => {
              const province = () => byCode().get(shape.code);
              return (
                <path
                  d={shape.d}
                  class={`p${shade(recentRate(province() as Province))}`}
                  classList={{ chosen: shape.code === props.chosen.code }}
                  onPointerEnter={() => setPointed(shape.code)}
                  onPointerLeave={() => setPointed(null)}
                  onClick={() => props.choose((province() as Province).slug)}
                />
              );
            }}
          </For>
          {/* La elegida se dibuja otra vez encima para que su borde no quede tapado por las vecinas. */}
          <path class="ring" d={map.shapes.find((s) => s.code === shown().code)?.d} />
        </svg>
        <p class="pointed">
          <strong>{shown().name}</strong>
          <Show when={recentRate(shown())} fallback={<span>{cases(shown().cases)} en el año; sin cuenta semanal</span>}>
            {(rate) => (
              <span>
                {decimal(rate())} por 100 mil, {cases(shown().now?.cases ?? 0)} por semana, {count(shown().cases)} en el
                año
              </span>
            )}
          </Show>
        </p>
        <ul class="shades">
          <For each={LEGEND}>{(text, k) => <li class={`s${k()}`}>{text}</li>}</For>
          <li class="snone">sin cuenta semanal</li>
        </ul>
      </div>
      <ol class="ranking">
        <For each={ranked()}>
          {(p) => (
            <li>
              <button
                type="button"
                aria-pressed={p.code === props.chosen.code}
                onClick={() => props.choose(p.slug)}
                onPointerEnter={() => setPointed(p.code)}
                onPointerLeave={() => setPointed(null)}
              >
                <span class="name">{p.name}</span>
                <span class={`swatch s${shade(recentRate(p))}`} />
                <span class="rate">{recentRate(p) === null ? "sin dato" : decimal(recentRate(p) as number)}</span>
                <span class="year">{count(p.cases)} en el año</span>
              </button>
            </li>
          )}
        </For>
      </ol>
    </section>
  );
}
