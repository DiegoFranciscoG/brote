import { createEffect, createMemo, createSignal, For, on, onMount, Show } from "solid-js";
import type { Week } from "../data/series";
import { parseDay } from "../data/weeks";
import { cases, count, shortSpan, weekSpan } from "../data/words";
import water560 from "../img/agua-560.webp";
import water1000 from "../img/agua-1000.webp";
import tire900 from "../img/llanta-900.webp";
import tire1600 from "../img/llanta-1600.webp";
import { CENTER, clamp, lug, normalLine, REACH, SIZE, step, TIRE, top, turned } from "./wheel";

const MONTHS = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];

export function Wheel(props: { weeks: Week[]; place: string }) {
  const lastReported = () => props.weeks.findLastIndex((week) => week.reported !== null);
  // `turn` lleva decimales mientras el dedo arrastra; al soltar cae en la semana más cercana.
  const [turn, setTurn] = createSignal(Math.max(0, lastReported() - 14));
  const [held, setHeld] = createSignal(false);
  const total = () => props.weeks.length;
  const selected = createMemo(() => clamp(Math.round(turn()), 0, total() - 1));
  const week = () => props.weeks[selected()] as Week;
  const radius = createMemo(() => {
    const highest = top(props.weeks);
    return (n: number) => TIRE + (REACH * Math.min(n, highest)) / highest;
  });

  // El nombre del mes va justo encima de su taco y de los dos vecinos.
  const reach = (k: number) =>
    Math.max(
      ...[k - 1, k, k + 1].map((at) => radius()(props.weeks[at]?.forecast?.high50 ?? props.weeks[at]?.reported ?? 0)),
    );

  // Un solo movimiento al abrir: la llanta rueda hasta la última semana contada.
  onMount(() => requestAnimationFrame(() => setTurn(lastReported())));
  createEffect(
    on(
      () => props.place,
      () => setTurn(lastReported()),
      { defer: true },
    ),
  );

  let dial: HTMLDivElement | undefined;
  let grip: { x: number; y: number } | null = null;
  let travelled = 0;
  const fromCenter = (event: PointerEvent) => {
    const box = (dial as HTMLDivElement).getBoundingClientRect();
    return { x: event.clientX - box.left - box.width / 2, y: event.clientY - box.top - box.height / 2 };
  };
  const down = (event: PointerEvent) => {
    if (event.button !== 0) return;
    grip = fromCenter(event);
    travelled = 0;
  };
  const move = (event: PointerEvent) => {
    if (!grip) return;
    const at = fromCenter(event);
    travelled += Math.hypot(at.x - grip.x, at.y - grip.y);
    if (travelled > 6 && !held()) {
      setHeld(true);
      dial?.setPointerCapture(event.pointerId);
    }
    if (held()) setTurn(clamp(turn() + turned(grip, at, total()), 0, total() - 1));
    grip = at;
  };
  const up = (event: PointerEvent) => {
    if (!grip) return;
    if (!held()) {
      // Un toque sin arrastrar trae arriba la semana tocada.
      const at = fromCenter(event);
      const degrees = (Math.atan2(at.y, at.x) * 180) / Math.PI + 90;
      const reach = Math.hypot(at.x, at.y) / ((dial as HTMLDivElement).offsetWidth / 2);
      const wrapped = degrees > 180 ? degrees - 360 : degrees;
      if (reach > (TIRE * 2) / SIZE - 0.04)
        setTurn(clamp(selected() + Math.round(wrapped / step(total())), 0, total() - 1));
    }
    grip = null;
    setHeld(false);
    setTurn(selected());
  };
  const key = (event: KeyboardEvent) => {
    const moves: Record<string, number> = {
      ArrowRight: 1,
      ArrowUp: 1,
      ArrowLeft: -1,
      ArrowDown: -1,
      PageUp: 4,
      PageDown: -4,
    };
    const by = moves[event.key];
    const target =
      event.key === "Home" ? 0 : event.key === "End" ? total() - 1 : by === undefined ? null : selected() + by;
    if (target === null) return;
    event.preventDefault();
    setTurn(clamp(target, 0, total() - 1));
  };

  const spoken = () => {
    const { forecast, reported, starts } = week();
    if (forecast)
      return `Semana ${weekSpan(starts)}: brote calcula entre ${count(forecast.low50)} y ${cases(forecast.high50)}`;
    return `Semana ${weekSpan(starts)}: ${cases(reported ?? 0)} notificados`;
  };
  const spin = () => ({ transform: `rotate(${-turn() * step(total())}deg)` });

  return (
    <figure class="wheel">
      <div
        class="dial"
        classList={{ held: held() }}
        ref={dial}
        role="slider"
        tabindex="0"
        aria-label={`Semanas de dengue en ${props.place}`}
        aria-valuemin={0}
        aria-valuemax={total() - 1}
        aria-valuenow={selected()}
        aria-valuetext={spoken()}
        onPointerDown={down}
        onPointerMove={move}
        onPointerUp={up}
        onPointerCancel={() => {
          grip = null;
          setHeld(false);
        }}
        onKeyDown={key}
      >
        <img
          class="water"
          src={water560}
          srcset={`${water560} 560w, ${water1000} 1000w`}
          sizes="(min-width: 1000px) 25vw, 45vw"
          width="560"
          height="560"
          alt=""
          draggable={false}
        />
        <div class="spinning" style={spin()}>
          <svg viewBox={`0 0 ${SIZE} ${SIZE}`} aria-hidden="true">
            <For each={props.weeks}>
              {(item, k) => (
                <Show
                  when={item.forecast}
                  fallback={
                    <path
                      class="lug"
                      classList={{ on: k() === selected() }}
                      d={lug(k(), total(), TIRE - 6, radius()(item.reported ?? 0))}
                    />
                  }
                >
                  {(forecast) => (
                    <g class="ahead" classList={{ on: k() === selected() }}>
                      <path class="sure" d={lug(k(), total(), TIRE - 6, radius()(forecast().low50))} />
                      <path
                        class="maybe"
                        d={lug(k(), total(), radius()(forecast().low50), radius()(forecast().high50))}
                      />
                    </g>
                  )}
                </Show>
              )}
            </For>
            <path class="usual" d={normalLine(props.weeks, radius())} />
            <For each={props.weeks}>
              {(item, k) => {
                const month = () => parseDay(item.starts).getUTCMonth();
                const first = () =>
                  k() > 0 && parseDay(props.weeks[k() - 1]?.starts ?? item.starts).getUTCMonth() !== month();
                return (
                  <Show when={first()}>
                    <text
                      class="month"
                      x={CENTER}
                      y={CENTER - reach(k()) - 14}
                      text-anchor="middle"
                      transform={`rotate(${k() * step(total())} ${CENTER} ${CENTER})`}
                    >
                      {MONTHS[month()]}
                    </text>
                  </Show>
                );
              }}
            </For>
          </svg>
          <img
            class="tire"
            src={tire900}
            srcset={`${tire900} 900w, ${tire1600} 1600w`}
            sizes="(min-width: 1000px) 34vw, 72vw"
            width="900"
            height="900"
            alt=""
            draggable={false}
          />
        </div>
        <p class="reading" aria-hidden="true">
          <Show
            when={week().forecast}
            fallback={
              <>
                <strong>{count(week().reported ?? 0)}</strong>
                <span>{Math.round(week().reported ?? 0) === 1 ? "caso" : "casos"} notificados</span>
              </>
            }
          >
            {(forecast) => (
              <>
                <strong class="range">
                  {count(forecast().low50)} a {count(forecast().high50)}
                </strong>
                <span>casos, según el cálculo</span>
              </>
            )}
          </Show>
          <span>{shortSpan(week().starts)}</span>
        </p>
      </div>
      <figcaption>
        <button
          type="button"
          onClick={() => setTurn(clamp(selected() - 1, 0, total() - 1))}
          disabled={selected() === 0}
        >
          Semana anterior
        </button>
        <span>Gira la llanta. Cada taco es una semana; la línea blanca es lo normal.</span>
        <button
          type="button"
          onClick={() => setTurn(clamp(selected() + 1, 0, total() - 1))}
          disabled={selected() === total() - 1}
        >
          Semana siguiente
        </button>
      </figcaption>
    </figure>
  );
}
