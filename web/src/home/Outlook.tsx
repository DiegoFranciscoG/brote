// La misma cuenta de la llanta, en línea recta: sirve para comparar alturas y leer la incertidumbre.
import { createMemo, createSignal, For, onCleanup, onMount, Show } from "solid-js";
import type { Week } from "../data/series";
import { addDays, daysBetween } from "../data/weeks";
import { cases, count, shortDay, shortSpan, weekSpan } from "../data/words";
import { niceTop } from "./scale";

const SHOWN = 26;
const PAD = { top: 34, right: 12, bottom: 30, left: 46 };

export function Outlook(props: { weeks: Week[]; place: string; today: string }) {
  const [width, setWidth] = createSignal(900);
  const [hover, setHover] = createSignal<number | null>(null);
  let box: HTMLDivElement | undefined;
  onMount(() => {
    const observer = new ResizeObserver(([entry]) => entry && setWidth(Math.max(300, entry.contentRect.width)));
    observer.observe(box as HTMLDivElement);
    onCleanup(() => observer.disconnect());
  });

  const height = () => (width() < 620 ? 300 : 420);
  const weeks = createMemo(() =>
    props.weeks.slice(-((width() < 620 ? 16 : SHOWN) + props.weeks.filter((w) => w.forecast).length)),
  );
  const highest = createMemo(() =>
    niceTop(Math.max(...weeks().map((w) => Math.max(w.reported ?? 0, w.forecast?.high90 ?? 0, w.normal?.high ?? 0)))),
  );
  const x = (k: number) => PAD.left + ((width() - PAD.left - PAD.right) * k) / Math.max(1, weeks().length - 1);
  const y = (n: number) => PAD.top + (height() - PAD.top - PAD.bottom) * (1 - n / highest().top);
  const line = (points: (readonly [number, number])[]) =>
    points.map(([a, b], k) => `${k ? "L" : "M"}${a.toFixed(1)} ${b.toFixed(1)}`).join("");
  const band = (low: (w: Week) => number | null, high: (w: Week) => number | null) => {
    const inside = weeks().flatMap((w, k) => {
      const [a, b] = [low(w), high(w)];
      return a === null || b === null ? [] : [{ k, a, b }];
    });
    if (inside.length === 0) return "";
    return `${line(inside.map((p) => [x(p.k), y(p.b)] as const))}${line(inside.toReversed().map((p) => [x(p.k), y(p.a)] as const)).replace("M", "L")}Z`;
  };
  // El cálculo arranca en el último dato, así que la franja se abre desde ese punto.
  const lastIndex = createMemo(() => weeks().findLastIndex((w) => w.reported !== null));
  const from = (pick: (f: NonNullable<Week["forecast"]>) => number) => (w: Week) =>
    w.forecast ? pick(w.forecast) : w === weeks()[lastIndex()] ? w.reported : null;
  const reported = createMemo(() =>
    weeks().flatMap((w, k) => (w.reported === null ? [] : [[x(k), y(w.reported)] as const])),
  );
  const calculated = () => props.weeks.some((w) => w.forecast);
  const central = createMemo(() =>
    weeks().flatMap((w, k) => {
      const value = from((f) => f.central)(w);
      return value === null ? [] : [[x(k), y(value)] as const];
    }),
  );
  const todayAt = createMemo(() => {
    const first = weeks()[0];
    if (!first) return null;
    const position = daysBetween(first.starts, props.today) / 7;
    return position >= 0 && position <= weeks().length - 1 ? x(position) : null;
  });
  const ticks = createMemo(() => {
    const every = width() < 620 ? 5 : 4;
    return weeks().flatMap((w, k) => ((weeks().length - 1 - k) % every === 0 ? [{ k, text: shortDay(w.starts) }] : []));
  });
  const point = (event: PointerEvent) => {
    const at = event.clientX - (box as HTMLDivElement).getBoundingClientRect().left;
    const k = Math.round(((at - PAD.left) / (width() - PAD.left - PAD.right)) * (weeks().length - 1));
    setHover(Math.min(weeks().length - 1, Math.max(0, k)));
  };

  return (
    <div class="outlook">
      <div class="plot" ref={box} onPointerMove={point} onPointerDown={point} onPointerLeave={() => setHover(null)}>
        <svg
          width={width()}
          height={height()}
          role="img"
          aria-label={`Casos semanales de dengue en ${props.place}: lo notificado, lo normal y lo que calcula brote. La tabla de abajo tiene los mismos números.`}
        >
          <For each={highest().ticks}>
            {(tick) => (
              <>
                <line class="grid" x1={PAD.left} x2={width() - PAD.right} y1={y(tick)} y2={y(tick)} />
                <text class="tick" x={PAD.left - 8} y={y(tick) + 4} text-anchor="end">
                  {count(tick)}
                </text>
              </>
            )}
          </For>
          <path
            class="normal"
            d={band(
              (w) => w.normal?.low ?? null,
              (w) => w.normal?.high ?? null,
            )}
          />
          <path
            class="band90"
            d={band(
              from((f) => f.low90),
              from((f) => f.high90),
            )}
          />
          <path
            class="band50"
            d={band(
              from((f) => f.low50),
              from((f) => f.high50),
            )}
          />
          <path class="central" d={line(central())} />
          <path class="reported" d={line(reported())} />
          <For each={ticks()}>
            {(tick) => (
              <text
                class="tick"
                x={x(tick.k)}
                y={height() - 8}
                text-anchor={tick.k === weeks().length - 1 ? "end" : tick.k === 0 ? "start" : "middle"}
              >
                {tick.text}
              </text>
            )}
          </For>
          <Show when={todayAt()}>
            {(at) => (
              <>
                <line class="now" x1={at()} x2={at()} y1={PAD.top - 12} y2={height() - PAD.bottom} />
                <text class="label" x={at()} y={PAD.top - 18} text-anchor="middle">
                  hoy
                </text>
              </>
            )}
          </Show>
          <Show when={hover() !== null}>
            <line
              class="cross"
              x1={x(hover() as number)}
              x2={x(hover() as number)}
              y1={PAD.top}
              y2={height() - PAD.bottom}
            />
          </Show>
        </svg>
        <Show when={hover() !== null && weeks()[hover() as number]}>
          {(week) => (
            <div
              class="tip"
              classList={{ left: x(hover() as number) > width() / 2 }}
              style={{ "--x": `${x(hover() as number)}px` }}
            >
              <strong>{weekSpan(week().starts)}</strong>
              <Show when={week().forecast} fallback={<span>{cases(week().reported ?? 0)} notificados</span>}>
                {(f) => (
                  <>
                    <span>
                      Entre {count(f().low50)} y {count(f().high50)}, según el cálculo
                    </span>
                    <span>
                      Casi seguro entre {count(f().low90)} y {count(f().high90)}
                    </span>
                  </>
                )}
              </Show>
              <Show when={week().normal}>
                {(normal) => (
                  <span>
                    Lo normal: {count(normal().low)} a {count(normal().high)}
                  </span>
                )}
              </Show>
            </div>
          )}
        </Show>
      </div>
      <ul class="legend">
        <li class="k-reported">Notificado por el Ministerio</li>
        <Show when={calculated()}>
          <li class="k-central">Calculado por brote</li>
        </Show>
        <li class="k-normal">Lo normal en los cinco años anteriores</li>
      </ul>
      <details>
        <summary>Ver los números en una tabla</summary>
        <section class="scroll" tabindex="0" aria-label="Tabla de casos por semana">
          <table>
            <thead>
              <tr>
                <th scope="col">Semana</th>
                <th scope="col">Notificados</th>
                <Show when={calculated()}>
                  <th scope="col">Calculados</th>
                </Show>
                <th scope="col">Lo normal</th>
              </tr>
            </thead>
            <tbody>
              <For each={weeks().toReversed()}>
                {(w) => (
                  <tr>
                    <th scope="row">{shortSpan(w.starts)}</th>
                    <td>{w.reported === null ? "" : count(w.reported)}</td>
                    <Show when={calculated()}>
                      <td>{w.forecast ? `${count(w.forecast.low50)} a ${count(w.forecast.high50)}` : ""}</td>
                    </Show>
                    <td>{w.normal ? `${count(w.normal.low)} a ${count(w.normal.high)}` : ""}</td>
                  </tr>
                )}
              </For>
            </tbody>
          </table>
        </section>
      </details>
      <p class="small">
        Cada fecha es el domingo en que empieza la semana. Los datos llegan hasta el{" "}
        {shortDay(addDays(weeks()[lastIndex()]?.starts ?? props.today, 6))}.
      </p>
    </div>
  );
}
