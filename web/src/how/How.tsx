import { createMemo, For, Show } from "solid-js";
import { hits } from "../data/series";
import type { Brote } from "../data/types";
import { cases, count, dayInEcuador, decimal, longDay, percent } from "../data/words";
import { SOURCES } from "../fever/guide";
import { ROUND_SOURCE } from "../round/places";
import { History } from "./History";
import { Trace } from "./Trace";

const LIST = new Intl.ListFormat("es");
const REGISTRY = "https://doi.org/10.5281/zenodo.24751583";
const PARQUET = "https://diegofranciscog.github.io/brote/datos/dengue-ecuador-semanal.parquet";

export function How(props: { brote: Brote }) {
  const missing = () => props.brote.provinces.filter((p) => p.weekly === null).map((p) => p.name);
  const gains = createMemo(() => props.brote.exam.map((row) => row.gain));
  const tests = () => props.brote.exam[0]?.predictions ?? 0;
  const late = () => props.brote.late.findLast((row) => row.now > row.said);
  const field = () => props.brote.field;
  const measured = createMemo(() => hits(field().length > 0 ? field() : props.brote.exam));
  const growth = () => (props.brote.delay[0] ?? 1) - 1;

  return (
    <div class="how">
      <section class="intro">
        <h1>El Ministerio dibuja las curvas. brote las vuelve números.</h1>
        <p class="lead">
          Cada semana sale una gaceta en PDF con una línea por provincia, sin las cifras de cada semana. Dentro del
          archivo esas líneas son coordenadas exactas: brote las mide contra los ejes y recupera cuántos casos hubo.
        </p>
        <Trace brote={props.brote} />
      </section>

      <section class="proof">
        <h2>{count(props.brote.bulletin.checks)} cuentas tienen que cuadrar</h2>
        <p>
          La suma de cada curva se compara con la tabla oficial de la misma gaceta. Si una sola no cuadra, esa gaceta no
          entra y la página avisa. La de la semana {props.brote.bulletin.week} cuadró entera:{" "}
          {cases(props.brote.bulletin.cases)} en el año, {count(props.brote.bulletin.deaths)} muertes.
        </p>
        <Show when={props.brote.contrast.compared > 0}>
          <p>
            Hay una segunda prueba. El Ministerio entregó su base de vigilancia a{" "}
            <a href={REGISTRY} rel="noreferrer">
              OBSALUD
            </a>
            , que la publicó en diciembre de 2026. De {count(props.brote.contrast.compared)} semanas de provincia entre
            2022 y 2024, {count(props.brote.contrast.equal)} son idénticas a las que brote midió en la curva.
          </p>
          <p>
            La curva de 2021 sí viene incompleta: suma 10.639 casos y la OPS registra 20.689. Ese año sale de la base,
            no de la gaceta.
          </p>
        </Show>
        <p>
          <Show when={missing().length}>
            De {LIST.format(missing())} la gaceta solo publica el total del año, así que no tienen curva ni cálculo.
          </Show>{" "}
          Se cuentan los casos notificados. Quien no fue al médico no aparece.
        </p>
      </section>

      <section class="exam">
        <h2>Cuánto acierta el cálculo</h2>
        <p>
          Le hicimos predecir semanas que ya pasaron, desde 2023, sin mostrarle el resultado: {count(tests())}{" "}
          predicciones para cada distancia. En promedio le gana por poco a repetir las últimas tres semanas: entre{" "}
          {percent(Math.min(...gains()))} y {percent(Math.max(...gains()))} menos error.
        </p>
        <Gains brote={props.brote} />
        <h3>No acierta igual en todas las provincias</h3>
        <ByProvince brote={props.brote} />
        <Show when={field().length > 0}>
          <h3>Con lo que se sabía cada semana</h3>
          <p>
            Ese examen usa los números ya corregidos. El otro es más duro: predecir con lo que decía cada gaceta el día
            que salió. En {field()[0]?.bulletins} gacetas, el cálculo se equivocó entre{" "}
            {percent(Math.min(...field().map((row) => row.gain)))} y{" "}
            {percent(Math.max(...field().map((row) => row.gain)))} menos que la regla simple.
            {(field()[0]?.bulletins ?? 0) < 26 && " Son pocas todavía: con más gacetas, esa ventaja puede cambiar."}
          </p>
        </Show>
        <p>
          Cuando dice «entre tanto y tanto», el número real cayó ahí {measured()[0]} de cada 100 veces, y en la franja
          más ancha {measured()[1]}. Todo se vuelve a medir con cada gaceta. Si el cálculo deja de ganarle a la regla
          simple, la página se queda con lo notificado.
        </p>
      </section>

      <Show when={late()}>
        {(row) => (
          <section class="late">
            <h2>Las últimas semanas siempre crecen</h2>
            <p>
              Los hospitales reportan con atraso. En la gaceta de la semana {row().week} el país sumaba{" "}
              {cases(row().said)}; ahora, para esas mismas semanas, suma {count(row().now)}. Por eso el último taco de
              la llanta casi siempre se queda corto.
            </p>
            <Show when={growth() >= 0.01}>
              <p>
                Al comparar gacetas seguidas, una semana recién publicada termina {percent(growth(), 0)} más alta. El
                cálculo suma lo que falta antes de mirar hacia adelante. La llanta no: muestra lo que dijo el
                Ministerio.
              </p>
            </Show>
          </section>
        )}
      </Show>

      <History brote={props.brote} />

      <section class="take">
        <h2>Llévate los datos</h2>
        <p>
          Casos por semana y provincia desde 2021. La base que publicó OBSALUD llega a septiembre de 2025; esta suma
          cada gaceta nueva. Sirve para clases, tesis o una sala de situación.
        </p>
        <p class="calendars">
          <a href="datos/dengue-ecuador-semanal.csv" download="">
            CSV para Excel
          </a>
          <a href="datos/dengue-ecuador-semanal.parquet" download="">
            Parquet
          </a>
          <a href="datos/brote.json" download="">
            JSON
          </a>
        </p>
        <p>Con DuckDB se consulta sin descargar nada:</p>
        <pre tabindex="0">
          <code>{`SELECT provincia, sum(casos) AS casos\nFROM '${PARQUET}'\nWHERE anio = ${props.brote.bulletin.year}\nGROUP BY provincia ORDER BY casos DESC;`}</code>
        </pre>
      </section>

      <section class="sources">
        <h2>Fuentes</h2>
        <ul>
          <li>
            <a href="https://www.salud.gob.ec/gacetas-vectoriales/" rel="noreferrer">
              Ministerio de Salud Pública, gacetas de enfermedades transmitidas por vectores
            </a>
          </li>
          <li>
            <a href={REGISTRY} rel="noreferrer">
              OBSALUD, base de vigilancia de dengue del Ministerio de 2021 a 2025 (CC BY 4.0)
            </a>
          </li>
          <li>
            <a href="https://opendengue.org/" rel="noreferrer">
              OpenDengue, serie nacional semanal de 2014 a 2020 (CC BY 4.0)
            </a>
          </li>
          <For each={[...Object.values(SOURCES), ROUND_SOURCE]}>
            {(source) => (
              <li>
                <a href={source.url} rel="noreferrer">
                  {source.name}
                </a>
              </li>
            )}
          </For>
          <li>
            <a href="https://www.naturalearthdata.com/" rel="noreferrer">
              Natural Earth, límites provinciales
            </a>
          </li>
        </ul>
        <p class="small">
          brote buscó gaceta nueva el {longDay(dayInEcuador(props.brote.checkedAt))}.
          <Show when={props.brote.problem}>{(problem) => <> No pudo leerla: {problem().message}.</>}</Show>
        </p>
      </section>
    </div>
  );
}

/** Mejora frente a la regla simple, con su margen: si la barra tocara el cero, no habría ventaja demostrada. */
function Gains(props: { brote: Brote }) {
  const highest = () => Math.max(0.05, ...props.brote.exam.map((row) => row.gainHigh)) * 1.05;
  const at = (gain: number) => `${(100 * Math.max(0, gain)) / highest()}%`;
  return (
    <table class="gains">
      <caption>Menos error que la regla simple, según cuán lejos se mire</caption>
      <thead class="sr">
        <tr>
          <th scope="col">Distancia</th>
          <th scope="col">Mejora</th>
          <th scope="col">Margen</th>
        </tr>
      </thead>
      <tbody>
        <For each={props.brote.exam}>
          {(row) => (
            <tr>
              <th scope="row">{row.horizon === 1 ? "A una semana" : `A ${row.horizon} semanas`}</th>
              <td class="n">{percent(row.gain)}</td>
              <td class="bar">
                <span class="sr">
                  entre {decimal(row.gainLow * 100)} y {percent(row.gainHigh)}
                </span>
                <span class="track" aria-hidden="true">
                  <span class="span" style={{ left: at(row.gainLow), right: `calc(100% - ${at(row.gainHigh)})` }} />
                  <span class="dot" style={{ left: at(row.gain) }} />
                </span>
              </td>
            </tr>
          )}
        </For>
      </tbody>
    </table>
  );
}

/** Una barra por provincia: a la derecha del cero gana el cálculo, a la izquierda la regla simple. */
function ByProvince(props: { brote: Brote }) {
  const rows = createMemo(() =>
    props.brote.provinces
      .flatMap(({ name, gain }) => (gain === null ? [] : [{ name, gain }]))
      .toSorted((a, b) => b.gain - a.gain),
  );
  const low = () => Math.min(0, ...rows().map((row) => row.gain));
  const span = () => Math.max(0.05, ...rows().map((row) => row.gain)) - low();
  const at = (gain: number) => (100 * (gain - low())) / span();
  const lost = () =>
    rows()
      .filter((row) => row.gain <= 0)
      .map((row) => row.name);
  return (
    <>
      <p>
        <Show when={rows()[0]}>
          {(best) => (
            <>
              En {best().name} se equivoca {percent(best().gain)} menos.{" "}
            </>
          )}
        </Show>
        <Show when={lost().length > 0} fallback="En ninguna provincia le gana la regla simple.">
          En {LIST.format(lost())} acierta más la regla simple, y ahí la página no muestra cálculo.
        </Show>
      </p>
      <ol class="by-province" style={{ "--filas": String(Math.ceil(rows().length / 2)) }}>
        <For each={rows()}>
          {(row) => (
            <li classList={{ out: row.gain <= 0 }}>
              <span>{row.name}</span>
              <span class="n">{percent(row.gain)}</span>
              <span class="track" aria-hidden="true">
                <span
                  class="fill"
                  style={{ left: `${at(Math.min(0, row.gain))}%`, width: `${Math.abs(at(row.gain) - at(0))}%` }}
                />
                <span class="zero" style={{ left: `${at(0)}%` }} />
              </span>
            </li>
          )}
        </For>
      </ol>
    </>
  );
}
