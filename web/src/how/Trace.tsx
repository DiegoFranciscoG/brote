import { createMemo, createSignal, For, onCleanup, onMount, Show } from "solid-js";
import type { Brote } from "../data/types";
import { count } from "../data/words";

const HEIGHT = 230;

/** La curva de este año de la provincia con más casos, como sale en la gaceta y con el número de cada punto. */
export function Trace(props: { brote: Brote }) {
  const [width, setWidth] = createSignal(1200);
  let box: HTMLElement | undefined;
  onMount(() => {
    const observer = new ResizeObserver(([entry]) => entry && setWidth(Math.max(300, entry.contentRect.width)));
    observer.observe(box as HTMLElement);
    onCleanup(() => observer.disconnect());
  });
  const province = createMemo(() =>
    props.brote.provinces.filter((p) => p.weekly).reduce((top, p) => (p.cases > top.cases ? p : top)),
  );
  const weeks = createMemo(() => province().weekly?.[props.brote.bulletin.year] ?? []);
  const highest = () => Math.max(1, ...weeks());
  const x = (k: number) => 14 + ((width() - 28) * k) / Math.max(1, weeks().length - 1);
  const y = (n: number) => 34 + (HEIGHT - 50) * (1 - n / highest());
  // Un número cada tantas semanas, y siempre el último: con todos no se leería ninguno.
  const every = () => Math.ceil(weeks().length / (width() / 62));
  const told = (k: number) => (weeks().length - 1 - k) % every() === 0;

  return (
    <figure class="trace" ref={box}>
      <svg
        width={width()}
        height={HEIGHT}
        role="img"
        aria-label={`Curva semanal de ${province().name} en ${props.brote.bulletin.year}, con los casos que brote leyó en cada punto.`}
      >
        <path
          class="stroke"
          d={weeks()
            .map((n, k) => `${k ? "L" : "M"}${x(k).toFixed(1)} ${y(n).toFixed(1)}`)
            .join("")}
        />
        <For each={weeks()}>
          {(n, k) => (
            <Show when={told(k())}>
              <circle class="knot" cx={x(k())} cy={y(n)} r="5" />
              <text
                x={x(k())}
                y={y(n) - 13}
                text-anchor={k() === weeks().length - 1 ? "end" : k() < 2 ? "start" : "middle"}
              >
                {count(n)}
              </text>
            </Show>
          )}
        </For>
      </svg>
      <figcaption>
        {province().name} en {props.brote.bulletin.year}. En la gaceta solo está la línea; los números los recuperó
        brote.
      </figcaption>
    </figure>
  );
}
