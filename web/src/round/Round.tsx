import { createMemo, createSignal, For, Show } from "solid-js";
import type { Province } from "../data/types";
import { daysBetween } from "../data/weeks";
import { longDay, weekday } from "../data/words";
import { CalendarLinks } from "../home/CalendarLinks";
import { saved } from "../ui/store";
import { PICTURES } from "./pictures";
import { PLACES, type PlaceId, ROUND_SOURCE } from "./places";
import {
  complete,
  emptyHouse,
  type House,
  type Mark,
  mark,
  nextRound,
  openRound,
  ordered,
  present,
  repeated,
  toggleAbsent,
} from "./round";

const isHouse = (value: unknown): value is House =>
  typeof value === "object" &&
  value !== null &&
  "absent" in value &&
  Array.isArray(value.absent) &&
  "rounds" in value &&
  Array.isArray(value.rounds);

export function Round(props: { today: string; province: Province | undefined }) {
  const [house, setHouse] = saved<House>("brote.ronda", emptyHouse(), isHouse);
  // El orden se fija al abrir: que una foto salte de sitio al marcarla confunde.
  const order = ordered(house(), props.today);
  const [told, setTold] = createSignal("");
  const round = createMemo(() => openRound(house(), props.today));
  const left = createMemo(() => present(house()).filter((place) => !round()?.marks[place.id]).length);
  const done = createMemo(() => {
    const open = round();
    return open !== null && complete(house(), open);
  });
  const found = createMemo(() => PLACES.filter((place) => round()?.marks[place.id] === "gusarapos"));
  const next = createMemo(() => nextRound(house(), props.today));

  const press = (place: PlaceId, value: Mark) =>
    setHouse(mark(house(), props.today, place, round()?.marks[place] === value ? null : value));

  const share = async () => {
    const names = found().map((place) => place.name.toLowerCase());
    const text = [
      `Ronda de la casa, ${longDay(round()?.day ?? props.today)}.`,
      names.length ? `Había gusarapos en: ${names.join(", ")}. Ya se vació.` : "No había gusarapos.",
      `La próxima toca el ${weekday(next())} ${longDay(next())}.`,
      new URL("#/ronda", document.baseURI).href,
    ].join("\n");
    try {
      if (navigator.share) await navigator.share({ text });
      else {
        await navigator.clipboard.writeText(text);
        setTold("Copiada. Pégala en el grupo de la casa.");
      }
    } catch {
      setTold("");
    }
  };

  return (
    <div class="round">
      <section class="intro">
        <h1>{done() ? "Casa revisada" : left() === 1 ? "Falta un sitio" : `Faltan ${left()} sitios`}</h1>
        <p class="lead" aria-live="polite">
          <Show
            when={done()}
            fallback="Los gusarapos son los hijos del mosquito: se mueven en el agua quieta. Si los ves, en unos días vuelan. Vacía el agua y cepilla, porque los huevos se quedan pegados."
          >
            {found().length > 0
              ? `Había gusarapos en ${found().length === 1 ? "un sitio" : `${found().length} sitios`}. La próxima vez van primero.`
              : "No había gusarapos."}{" "}
            La próxima toca el {weekday(next())} {longDay(next())}
            {daysBetween(props.today, next()) > 0 ? "." : ", hoy mismo."}
          </Show>
        </p>
        <Show when={done()}>
          <p class="actions">
            <button type="button" class="block" onClick={share}>
              Contarle a la casa
            </button>
          </p>
          <p role="status">{told()}</p>
        </Show>
      </section>
      <ul class="places">
        <For each={order}>
          {(place) => {
            const absent = () => house().absent.includes(place.id);
            const value = () => round()?.marks[place.id];
            const again = () => repeated(house(), place.id);
            return (
              <li
                class={`place-${place.id}`}
                classList={{ absent: absent(), clean: value() === "limpio", found: value() === "gusarapos" }}
              >
                <img src={PICTURES[place.id]} width="640" height="640" alt="" loading="lazy" />
                <div>
                  <h2>{place.name}</h2>
                  <Show when={!absent()} fallback={<p>No hay en esta casa.</p>}>
                    <p>{place.todo}</p>
                    <Show when={again() > 1}>
                      <p class="again">Ya van {again()} rondas con gusarapos aquí. Mejor tápalo o quítalo.</p>
                    </Show>
                    <p class="marks">
                      <button
                        type="button"
                        aria-label={`Vaciado: ${place.name}`}
                        aria-pressed={value() === "limpio"}
                        onClick={() => press(place.id, "limpio")}
                      >
                        Vaciado
                      </button>
                      <button
                        type="button"
                        aria-label={`Tenía gusarapos: ${place.name}`}
                        aria-pressed={value() === "gusarapos"}
                        onClick={() => press(place.id, "gusarapos")}
                      >
                        Tenía gusarapos
                      </button>
                    </p>
                  </Show>
                  <button
                    type="button"
                    class="plain"
                    aria-label={`${absent() ? "Sí hay" : "Aquí no hay"}: ${place.name}`}
                    onClick={() => setHouse(toggleAbsent(house(), place.id))}
                  >
                    {absent() ? "Sí hay" : "Aquí no hay"}
                  </button>
                </div>
              </li>
            );
          }}
        </For>
      </ul>
      <Show when={house().rounds.length > 0}>
        <section class="history">
          <h2>Tus rondas</h2>
          <ol>
            <For each={house().rounds.toReversed()}>
              {(item) => {
                const larvae = PLACES.filter((place) => item.marks[place.id] === "gusarapos").map((place) =>
                  place.name.toLowerCase(),
                );
                return (
                  <li>
                    <strong>{longDay(item.day)}</strong>{" "}
                    {larvae.length ? `Gusarapos en ${larvae.join(", ")}` : "Sin gusarapos"}
                  </li>
                );
              }}
            </For>
          </ol>
        </section>
      </Show>
      <section class="remind">
        <h2>Que no se pase la semana</h2>
        <Show when={props.province}>{(province) => <CalendarLinks province={province()} />}</Show>
        <p class="small">
          Qué hacer en cada sitio:{" "}
          <a href={ROUND_SOURCE.url} rel="noreferrer">
            {ROUND_SOURCE.name}
          </a>
          .
        </p>
      </section>
    </div>
  );
}
