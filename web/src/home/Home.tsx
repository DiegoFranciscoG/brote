import { createMemo, For, Show } from "solid-js";
import { currentForecast, daysOld, hits, timeline } from "../data/series";
import type { Brote, Province } from "../data/types";
import { cases, count, dayInEcuador, explanation, headline, longDay, percent, weekSpan } from "../data/words";
import { PICTURES } from "../round/pictures";
import { PLACES } from "../round/places";
import { CalendarLinks } from "./CalendarLinks";
import { Outlook } from "./Outlook";
import { Territory } from "./Territory";
import { Wheel } from "./Wheel";

const PAST = 46;

export function Home(props: { brote: Brote; province: Province; today: string; choose: (slug: string) => void }) {
  const weeks = createMemo(() => (props.province.weekly ? timeline(props.province, props.brote.bulletin, PAST) : []));
  const last = () => props.province.weekly?.[props.brote.bulletin.year]?.[props.brote.bulletin.week - 1];
  const current = () => currentForecast(props.province, props.today);
  const measured = createMemo(() => hits(props.brote.field.length > 0 ? props.brote.field : props.brote.exam));
  /** Cuánto le falta a la última semana publicada, según cómo crecieron las anteriores. */
  const growth = () => (props.brote.delay[0] ?? 1) - 1;
  const names = createMemo(() => [...props.brote.provinces].sort((a, b) => a.name.localeCompare(b.name, "es")));

  return (
    <>
      <section class="hero">
        <div class="words">
          <h1>
            <label class="place">
              <span class="chosen">{props.province.name}</span>
              <span class="change">cambiar</span>
              <select aria-label="Provincia" onChange={(event) => props.choose(event.currentTarget.value)}>
                <For each={names()}>
                  {(p) => (
                    <option value={p.slug} selected={p.slug === props.province.slug}>
                      {p.name}
                    </option>
                  )}
                </For>
              </select>
            </label>{" "}
            <span aria-live="polite">
              {headline(props.province.now, props.province.cases, props.brote.bulletin.year)}
            </span>
          </h1>
          <p class="lead">
            <Show
              when={props.province.now}
              fallback="El Ministerio no publica su cuenta semanal, solo el total del año."
            >
              {(now) => explanation(now())}
            </Show>
          </p>
          <div class="actions">
            <a class="block big" href="#/fiebre">
              <strong>Alguien tiene fiebre</strong>
              <span>Qué hacer hoy y cuándo salir al hospital</span>
            </a>
            <a class="block big outline" href="#/ronda">
              <strong>Revisar mi casa</strong>
              <span>Los ocho sitios donde nace el mosquito</span>
            </a>
          </div>
          <Freshness brote={props.brote} today={props.today} />
        </div>
        <Show when={weeks().length > 0}>
          <Wheel weeks={weeks()} place={props.province.name} />
        </Show>
      </section>

      <Show when={weeks().length > 0}>
        <section class="ahead-of" aria-labelledby="viene">
          <div class="words">
            <Show
              when={props.province.forecast.length > 0}
              fallback={
                <>
                  <h2 id="viene">Los últimos meses en {props.province.name}</h2>
                  <p>
                    Aquí brote no calcula lo que viene. Al probarlo con semanas que ya pasaron, repetir el promedio de
                    las tres anteriores acertó más. <a href="#/datos">Dónde acierta y dónde no</a>.
                  </p>
                </>
              }
            >
              <h2 id="viene">Lo que viene en {props.province.name}</h2>
              <p>
                <Show
                  when={current()}
                  fallback={
                    <>
                      El cálculo parte de la última gaceta y llega seis semanas más allá del{" "}
                      {longDay(props.brote.bulletin.cutoff)}.
                    </>
                  }
                >
                  {(week) => (
                    <>
                      Esta semana, {weekSpan(week().starts)}, brote calcula entre {count(week().low50)} y{" "}
                      {cases(week().high50)}. La última semana que contó el Ministerio va en {count(last() ?? 0)}
                      {growth() >= 0.01 && `, y suele terminar ${percent(growth(), 0)} más alta`}.
                    </>
                  )}
                </Show>
              </p>
              <p>
                En las predicciones que ya se pudieron comprobar, el número real cayó {measured()[0]} de cada 100 veces
                en la franja oscura y {measured()[1]} en la clara. <a href="#/datos">Cuánto acierta y cuánto no</a>.
              </p>
            </Show>
          </div>
          <Outlook weeks={weeks()} place={props.province.name} today={props.today} />
        </section>
      </Show>

      <Territory brote={props.brote} chosen={props.province} choose={props.choose} />

      <section class="weekly" aria-labelledby="semanal">
        <div class="words">
          <h2 id="semanal">Del huevo al mosquito pasan de 7 a 10 días</h2>
          <p>
            Por eso la ronda va cada semana. Pon el recordatorio en tu calendario para cada sábado
            {props.province.forecast.length > 0 && `; trae también lo que se calcula para ${props.province.name}`}.
          </p>
          <CalendarLinks province={props.province} />
          <a class="block" href="#/ronda">
            Empezar la ronda de esta semana
          </a>
        </div>
        <ul class="yard">
          <For each={PLACES.filter((place) => ["tanque", "llanta", "maceta", "balde"].includes(place.id))}>
            {(place) => (
              <li>
                <img src={PICTURES[place.id]} width="640" height="640" alt={place.name} loading="lazy" />
              </li>
            )}
          </For>
        </ul>
      </section>
    </>
  );
}

function Freshness(props: { brote: Brote; today: string }) {
  return (
    <p class="fresh">
      Gaceta de la semana {props.brote.bulletin.week}, con casos hasta el {longDay(props.brote.bulletin.cutoff)}. brote
      buscó una nueva el {longDay(dayInEcuador(props.brote.checkedAt))}.
      <Show when={props.brote.problem}>
        {(problem) => (
          <strong>
            {" "}
            No pudo leer{" "}
            {problem().week ? `la gaceta de la semana ${Number(problem().week?.slice(6))}` : "la lista del Ministerio"},
            así que estos son los datos anteriores.
          </strong>
        )}
      </Show>
      <Show when={daysOld(props.brote.bulletin, props.today) > 21}>
        <strong> Esos casos tienen ya {daysOld(props.brote.bulletin, props.today)} días.</strong>
      </Show>
    </p>
  );
}
