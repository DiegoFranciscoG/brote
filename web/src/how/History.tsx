import { createMemo, createSignal, For, onCleanup, onMount, Show } from "solid-js";
import type { Brote } from "../data/types";
import { daysBetween, weekStart } from "../data/weeks";
import { cases, count, weekSpan } from "../data/words";
import { niceTop } from "../home/scale";

const HEIGHT = 260;
const PAD = { top: 16, bottom: 28, left: 52, right: 8 };

/** Toda la serie nacional: OpenDengue hasta 2020 y, desde ahí, el Ministerio. */
export function join(brote: Brote): { starts: string; cases: number }[] {
  const past = brote.country.history.map(([starts, n]) => ({ starts, cases: n }));
  const last = past.at(-1)?.starts ?? "";
  const recent = Object.entries(brote.country.weekly).flatMap(([year, weeks]) =>
    weeks.map((n, k) => ({ starts: weekStart(Number(year), k + 1), cases: n })),
  );
  return [...past, ...recent.filter((week) => week.starts > last)];
}

export function History(props: { brote: Brote }) {
  const [width, setWidth] = createSignal(1000);
  const [hover, setHover] = createSignal<number | null>(null);
  let box: HTMLDivElement | undefined;
  onMount(() => {
    const observer = new ResizeObserver(([entry]) => entry && setWidth(Math.max(300, entry.contentRect.width)));
    observer.observe(box as HTMLDivElement);
    onCleanup(() => observer.disconnect());
  });
  const weeks = createMemo(() => join(props.brote));
  const first = () => weeks()[0]?.starts ?? "2014-01-01";
  const length = () => Math.max(1, daysBetween(first(), weeks().at(-1)?.starts ?? first()));
  const scale = createMemo(() => niceTop(Math.max(...weeks().map((w) => w.cases)), 3));
  const x = (day: string) => PAD.left + ((width() - PAD.left - PAD.right) * daysBetween(first(), day)) / length();
  const y = (n: number) => PAD.top + (HEIGHT - PAD.top - PAD.bottom) * (1 - n / scale().top);
  const area = createMemo(() => {
    const points = weeks().map((w) => `${x(w.starts).toFixed(1)} ${y(w.cases).toFixed(1)}`);
    return `M${PAD.left} ${y(0)}L${points.join("L")}L${x(weeks().at(-1)?.starts ?? first()).toFixed(1)} ${y(0)}Z`;
  });
  const years = createMemo(() => {
    const [from, to] = [Number(first().slice(0, 4)) + 1, Number(weeks().at(-1)?.starts.slice(0, 4))];
    const every = width() < 620 ? 3 : 1;
    return Array.from({ length: to - from + 1 }, (_, k) => from + k).filter((year) => (to - year) % every === 0);
  });
  const highest = createMemo(() => weeks().reduce((top, week) => (week.cases > top.cases ? week : top)));
  const point = (event: PointerEvent) => {
    const at = event.clientX - (box as HTMLDivElement).getBoundingClientRect().left;
    const share = (at - PAD.left) / (width() - PAD.left - PAD.right);
    setHover(Math.min(weeks().length - 1, Math.max(0, Math.round(share * (weeks().length - 1)))));
  };

  return (
    <section class="history-chart">
      <h2>El dengue en Ecuador desde {first().slice(0, 4) === "2013" ? "2014" : first().slice(0, 4)}</h2>
      <p>
        La semana con más casos de toda la serie fue la {weekSpan(highest().starts)} de {highest().starts.slice(0, 4)},
        con {cases(highest().cases)}.
      </p>
      <div class="plot" ref={box} onPointerMove={point} onPointerDown={point} onPointerLeave={() => setHover(null)}>
        <svg
          width={width()}
          height={HEIGHT}
          role="img"
          aria-label={`Casos semanales de dengue en Ecuador. El máximo fue ${count(highest().cases)}.`}
        >
          <For each={scale().ticks}>
            {(tick) => (
              <>
                <line class="grid" x1={PAD.left} x2={width() - PAD.right} y1={y(tick)} y2={y(tick)} />
                <text class="tick" x={PAD.left - 8} y={y(tick) + 4} text-anchor="end">
                  {count(tick)}
                </text>
              </>
            )}
          </For>
          <path class="mass" d={area()} />
          <For each={years()}>
            {(year) => (
              <text class="tick" x={x(`${year}-01-01`)} y={HEIGHT - 8} text-anchor="middle">
                {year}
              </text>
            )}
          </For>
          <Show when={hover() !== null}>
            <line
              class="cross"
              x1={x(weeks()[hover() as number]?.starts ?? first())}
              x2={x(weeks()[hover() as number]?.starts ?? first())}
              y1={PAD.top}
              y2={y(0)}
            />
          </Show>
        </svg>
        <Show when={hover() !== null && weeks()[hover() as number]}>
          {(week) => (
            <div
              class="tip"
              classList={{ left: x(week().starts) > width() / 2 }}
              style={{ "--x": `${x(week().starts)}px` }}
            >
              <strong>
                {weekSpan(week().starts)} de {week().starts.slice(0, 4)}
              </strong>
              <span>{cases(week().cases)}</span>
            </div>
          )}
        </Show>
      </div>
    </section>
  );
}
