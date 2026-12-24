import { createMemo, createSignal, For, Show } from "solid-js";
import type { Brote, Province } from "../data/types";
import { localDay } from "../data/weeks";
import { count, weekSpan } from "../data/words";
import { saved } from "../ui/store";
import { CheckForm } from "./CheckForm";
import { reminders } from "./calendar";
import { HOME_CARE, SIGNS, SOURCES } from "./guide";
import { type Advice, advise, CRITICAL_FIRST, CRITICAL_LAST, daysAhead, type Patient } from "./rules";
import { SheetView } from "./SheetView";
import { StartForm } from "./StartForm";

export const EMERGENCY_MAP = "https://www.google.com/maps/search/emergencias+hospital";

const isPatient = (value: unknown): value is Patient | null =>
  value === null ||
  (typeof value === "object" &&
    "start" in value &&
    "checks" in value &&
    Array.isArray(value.checks) &&
    "conditions" in value);

export function Fever(props: { now: Date; brote: Brote | undefined; province: Province | undefined }) {
  const [patient, setPatient] = saved<Patient | null>("brote.fiebre", null, isPatient);
  return (
    <Show when={patient()} fallback={<Start {...props} begin={setPatient} />}>
      {(current) => (
        <Care patient={current()} update={setPatient} now={props.now} brote={props.brote} province={props.province} />
      )}
    </Show>
  );
}

function Start(props: {
  now: Date;
  brote: Brote | undefined;
  province: Province | undefined;
  begin: (patient: Patient) => void;
}) {
  const last = () => {
    const { brote, province } = props;
    const n = brote && province?.weekly?.[brote.bulletin.year]?.[brote.bulletin.week - 1];
    return brote && province && n !== undefined ? { n, province, brote } : null;
  };
  return (
    <div class="fever" data-level="casa">
      <section class="now">
        <h1>¿Alguien tiene fiebre?</h1>
        <div class="first">
          <h2>Si le pasa algo de esto, no llenes nada. Vayan a emergencias.</h2>
          <ul class="signs">
            <For each={SIGNS}>{(sign) => <li>{sign.text}</li>}</For>
          </ul>
          <Emergency />
        </div>
      </section>
      <section class="begin">
        <h2>Si no, dime desde cuándo</h2>
        <p>
          El dengue engaña: puede agravarse justo cuando baja la fiebre. Con el día en que empezó, aquí ves qué toca
          hoy, qué señal obliga a salir y qué contarle al médico.
          <Show when={last()}>
            {(l) => (
              <>
                {" "}
                {l().province.name} notificó {count(l().n)} casos de dengue en la semana{" "}
                {weekSpan(l().brote.bulletin.starts)}.
              </>
            )}
          </Show>
        </p>
        <StartForm now={props.now} province={props.province?.slug ?? null} begin={props.begin} />
      </section>
      <Sources />
    </div>
  );
}

function Emergency() {
  return (
    <p class="actions">
      <a class="block" href="tel:911">
        Llamar al 911
      </a>
      <a class="block outline" href={EMERGENCY_MAP} target="_blank" rel="noreferrer">
        Buscar emergencias cerca
      </a>
    </p>
  );
}

interface Say {
  title: string;
  text: string;
}

function say(advice: Advice, seen: boolean): Say {
  switch (advice.reason) {
    case "senal":
      return {
        title: "Vayan ahora a emergencias",
        text: "No esperen a ver si se le pasa. Al llegar, muestren la hoja de abajo.",
      };
    case "no-orina":
      return {
        title: "Que la vea un médico hoy",
        text: "Más de seis horas sin orinar quiere decir que le falta líquido.",
      };
    case "no-bebe":
      return {
        title: "Que la vea un médico hoy",
        text: "Si no logra tomar líquido, en casa no alcanza: puede necesitar suero.",
      };
    case "fiebre-larga":
      return {
        title: "Que la vea un médico hoy",
        text: "El dengue da fiebre de 2 a 7 días. Si ya pasó una semana, hay que buscar la causa.",
      };
    case "riesgo":
      return {
        title: "Que la vea un médico hoy",
        text: "Aunque se sienta bien. Por su edad o su condición, la guía pide que un médico la revise antes de cuidarla en casa.",
      };
    case "bajo-la-fiebre":
      return {
        title:
          advice.hoursLeft === 1
            ? "Bajó la fiebre. Falta una hora de cuidado"
            : `Bajó la fiebre. Faltan ${advice.hoursLeft} horas de cuidado`,
        text: "Es cuando el dengue puede agravarse. Revísala mañana, tarde y noche hasta completar 48 horas sin fiebre y sin medicina para bajarla.",
      };
    case "sin-ver":
      return {
        title: "Empiezan los días de más cuidado",
        text: "Todavía no la ha visto un médico: llévenla hoy al centro de salud. Y revísala mañana, tarde y noche.",
      };
    case "dias-criticos":
      return {
        title: "Son los días de más cuidado",
        text: "Del día 3 al 7 el dengue puede agravarse, aunque la fiebre baje. Revísala mañana, tarde y noche.",
      };
    case "primeros-dias":
      return {
        title: "Hoy puede quedarse en casa",
        text: `Que descanse, tome líquido y no se quede sola. ${seen ? "" : "Si quieren saber si es dengue, eso lo dice un médico con un examen."}`.trim(),
      };
    case "recuperada":
      return {
        title: "Completó 48 horas sin fiebre",
        text: "Pasó el tiempo de más riesgo. Si vuelve la fiebre o aparece una señal, abre esta hoja otra vez.",
      };
  }
}

function Care(props: {
  patient: Patient;
  update: (patient: Patient | null) => void;
  now: Date;
  brote: Brote | undefined;
  province: Province | undefined;
}) {
  const advice = createMemo(() => advise(props.patient, props.now));
  const words = createMemo(() => say(advice(), props.patient.seen !== null));
  const own = () => props.brote?.provinces.find((p) => p.slug === props.patient.province) ?? props.province ?? null;
  const [asking, setAsking] = createSignal(false);
  const stamp = () => new Date().toISOString();
  let forms: HTMLElement | undefined;

  const download = () => {
    const page = new URL("#/fiebre", document.baseURI).href;
    const file = new Blob([reminders(props.patient, new Date(), page)], { type: "text/calendar;charset=utf-8" });
    const link = document.createElement("a");
    link.href = URL.createObjectURL(file);
    link.download = "fiebre-recordatorios.ics";
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 10_000);
  };

  return (
    <div class="fever" data-level={advice().level}>
      <section class="now" aria-live="polite">
        <p class="who">{props.patient.name.trim() || "La persona con fiebre"}</p>
        <p class="day">Día {advice().day}</p>
        <h1>{words().title}</h1>
        <p class="lead">{words().text}</p>
        <Show when={advice().signs.length > 0}>
          <ul class="signs">
            <For each={advice().signs}>{(id) => <li>{SIGNS.find((sign) => sign.id === id)?.text}</li>}</For>
          </ul>
        </Show>
        <Show
          when={advice().level === "emergencia" || advice().level === "medico"}
          fallback={
            <Show when={advice().level !== "alta"}>
              <p class="actions">
                <button type="button" class="block" onClick={() => forms?.scrollIntoView({ behavior: "smooth" })}>
                  Revisarla ahora
                </button>
              </p>
            </Show>
          }
        >
          <Show
            when={advice().level === "emergencia"}
            fallback={
              <p class="actions">
                <a
                  class="block"
                  href="https://www.google.com/maps/search/centro+de+salud"
                  target="_blank"
                  rel="noreferrer"
                >
                  Buscar un centro de salud cerca
                </a>
              </p>
            }
          >
            <Emergency />
          </Show>
        </Show>
        <Days patient={props.patient} today={advice().day} />
      </section>

      <section class="review" ref={forms}>
        <h2>Revísala</h2>
        <CheckForm save={(check) => props.update({ ...props.patient, checks: [...props.patient.checks, check] })} />
        <div class="turns">
          <Show
            when={props.patient.feverEnd === null}
            fallback={
              <button
                type="button"
                class="block outline"
                onClick={() => props.update({ ...props.patient, feverEnd: null })}
              >
                Volvió la fiebre
              </button>
            }
          >
            <button
              type="button"
              class="block outline"
              onClick={() => props.update({ ...props.patient, feverEnd: stamp() })}
            >
              Ya no tiene fiebre
            </button>
          </Show>
          <button type="button" class="block outline" onClick={() => props.update({ ...props.patient, seen: stamp() })}>
            Ya la vio un médico
          </button>
          <button type="button" class="block outline" onClick={download}>
            Recordatorios al calendario
          </button>
        </div>
        <p class="small">
          Marca que ya no tiene fiebre solo si no tomó nada para bajarla. Los recordatorios son tres al día, del día{" "}
          {CRITICAL_FIRST} al {CRITICAL_LAST}, y suenan con esta página cerrada.
        </p>
      </section>

      <SheetView patient={props.patient} now={props.now} province={own()} bulletin={props.brote?.bulletin ?? null} />

      <section class="homecare">
        <h2>Mientras esté en casa</h2>
        <ul>
          <For each={HOME_CARE}>{(line) => <li>{line.text}</li>}</For>
        </ul>
      </section>

      <section class="erase">
        <Show
          when={asking()}
          fallback={
            <button type="button" class="plain" onClick={() => setAsking(true)}>
              Terminar y borrar todo lo anotado
            </button>
          }
        >
          <p>
            Se borra de este teléfono y no hay copia. Si el médico la va a pedir, comparte antes la hoja.{" "}
            <button type="button" class="plain" onClick={() => props.update(null)}>
              Borrar
            </button>{" "}
            <button type="button" class="plain" onClick={() => setAsking(false)}>
              Conservar
            </button>
          </p>
        </Show>
      </section>
      <Sources />
    </div>
  );
}

function Days(props: { patient: Patient; today: number }) {
  const checked = createMemo(() => new Set(props.patient.checks.map((check) => localDay(new Date(check.at)))));
  return (
    <ol class="days" aria-label="Los diez primeros días">
      <For each={daysAhead(props.patient.start)}>
        {(item) => (
          <li
            class={item.phase}
            classList={{ today: item.day === props.today, past: item.day < props.today }}
            aria-current={item.day === props.today ? "date" : undefined}
          >
            <span class="n">{item.day}</span>
            <span class="d">{item.date.slice(8).replace(/^0/, "")}</span>
            <Show when={checked().has(item.date)}>
              <span class="ok">revisada</span>
            </Show>
          </li>
        )}
      </For>
    </ol>
  );
}

function Sources() {
  return (
    <section class="sources">
      <h2>De dónde sale esto</h2>
      <p>
        brote no diagnostica ni reemplaza a un médico. Los días, las señales y los cuidados son los de estas guías; aquí
        solo están las señales que se pueden ver en casa.
      </p>
      <ul>
        <For each={Object.values(SOURCES)}>
          {(source) => (
            <li>
              <a href={source.url} rel="noreferrer">
                {source.name}
              </a>
              . {source.used}
            </li>
          )}
        </For>
      </ul>
    </section>
  );
}
