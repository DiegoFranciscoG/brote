import {
  createEffect,
  createMemo,
  createResource,
  createSignal,
  ErrorBoundary,
  Match,
  onCleanup,
  Show,
  Switch,
} from "solid-js";
import { loadBrote } from "./data/load";
import { daysOld } from "./data/series";
import type { Brote, Province } from "./data/types";
import { localDay } from "./data/weeks";
import { longDay } from "./data/words";
import { Fever } from "./fever/Fever";
import { Home } from "./home/Home";
import { How } from "./how/How";
import { Round } from "./round/Round";
import { route } from "./router";
import { saved } from "./ui/store";

const TITLES = {
  inicio: "brote: dengue en tu provincia y fiebre en casa",
  fiebre: "Fiebre en casa, brote",
  ronda: "La ronda de la semana, brote",
  datos: "Cómo sabemos, brote",
};

export function App() {
  const [data, { refetch }] = createResource(loadBrote);
  const [slug, setSlug] = saved<string | null>(
    "brote.provincia",
    null,
    (v): v is string | null => v === null || typeof v === "string",
  );

  // La hora entra una sola vez y se renueva cada minuto: una página abierta toda la noche cambia de día sola.
  const [now, setNow] = createSignal(new Date());
  const clock = setInterval(() => setNow(new Date()), 60_000);
  onCleanup(() => clearInterval(clock));
  const today = createMemo(() => localDay(now()));

  const loaded = () => (data.error ? undefined : data());
  const province = createMemo<Province | undefined>(() => {
    const all = loaded()?.provinces;
    const current = route();
    const wanted = (current.page === "inicio" && current.province) || slug();
    return all?.find((p) => p.slug === wanted) ?? all?.reduce((top, p) => (p.cases > top.cases ? p : top));
  });
  const choose = (next: string) => {
    setSlug(next);
    if (route().page === "inicio") history.replaceState(null, "", `#/provincia/${next}`);
    dispatchEvent(new HashChangeEvent("hashchange"));
  };
  createEffect(() => {
    document.title = TITLES[route().page];
  });

  return (
    <div class="page" data-page={route().page}>
      <button type="button" class="skip" onClick={() => document.getElementById("contenido")?.focus()}>
        Saltar al contenido
      </button>
      <Header />
      <main id="contenido" tabindex="-1">
        <ErrorBoundary fallback={(error) => <Broken message={String(error)} />}>
          <Switch>
            <Match when={route().page === "fiebre"}>
              <Fever now={now()} brote={loaded()} province={province()} />
            </Match>
            <Match when={route().page === "ronda"}>
              <Round today={today()} province={province()} />
            </Match>
            <Match when={data.error}>
              <NoData retry={() => refetch()} />
            </Match>
            <Match when={route().page === "datos" && loaded()}>{(brote) => <How brote={brote()} />}</Match>
            <Match when={loaded() && province()}>
              {(chosen) => <Home brote={loaded() as Brote} province={chosen()} today={today()} choose={choose} />}
            </Match>
          </Switch>
        </ErrorBoundary>
      </main>
      <Footer brote={loaded()} today={today()} />
    </div>
  );
}

function Header() {
  const link = (href: string, page: string, text: string) => (
    <a href={href} aria-current={route().page === page ? "page" : undefined}>
      {text}
    </a>
  );
  return (
    <header class="top">
      <a class="wordmark" href="#/">
        brote
      </a>
      <nav aria-label="Secciones">
        {link("#/fiebre", "fiebre", "Fiebre en casa")}
        {link("#/ronda", "ronda", "Ronda")}
        {link("#/datos", "datos", "Cómo sabemos")}
      </nav>
    </header>
  );
}

function NoData(props: { retry: () => void }) {
  return (
    <section class="notice">
      <h1>No llegaron los datos del dengue</h1>
      <p>Puede ser tu conexión. Lo que sirve para cuidar a alguien con fiebre funciona sin internet.</p>
      <div class="actions">
        <button type="button" class="block" onClick={props.retry}>
          Volver a intentar
        </button>
        <a class="block outline" href="#/fiebre">
          Alguien tiene fiebre
        </a>
      </div>
    </section>
  );
}

function Broken(props: { message: string }) {
  return (
    <section class="notice">
      <h1>Esta parte se dañó</h1>
      <p>
        Recarga la página. Si alguien con fiebre tiene una señal de alarma, no esperen: vayan a emergencias o llamen al
        911.
      </p>
      <p class="small">{props.message}</p>
    </section>
  );
}

function Footer(props: { brote: Brote | undefined; today: string }) {
  return (
    <footer class="bottom">
      <Show when={props.brote}>
        {(brote) => (
          <p>
            Los casos son del{" "}
            <a href={brote().bulletin.url} rel="noreferrer">
              Ministerio de Salud Pública, gaceta de la semana {brote().bulletin.week} de {brote().bulletin.year}
            </a>
            , contados hasta el {longDay(brote().bulletin.cutoff)}. Son preliminares: el Ministerio los corrige en las
            semanas siguientes. Lo que viene es un cálculo de brote.
            <Show when={daysOld(brote().bulletin, props.today) > 21}>
              {" "}
              Esa gaceta ya tiene {daysOld(brote().bulletin, props.today)} días.
            </Show>
          </p>
        )}
      </Show>
      <p>
        brote no diagnostica ni reemplaza a un médico. Lo que anotas se queda en este teléfono y no se envía a ningún
        lado.
      </p>
      <p>
        Hecho en Cuenca por Diego Granda.{" "}
        <a href="https://github.com/DiegoFranciscoG/brote" rel="noreferrer">
          Código y datos abiertos en GitHub
        </a>
        .
      </p>
    </footer>
  );
}
