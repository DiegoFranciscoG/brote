// Rutas en el fragmento: funcionan en cualquier servidor de archivos y sin internet.
import { createSignal } from "solid-js";

export type Route =
  { page: "inicio"; province: string | null } | { page: "fiebre" } | { page: "ronda" } | { page: "datos" };

export function parseRoute(hash: string): Route {
  const [first, second] = hash.replace(/^#?\/?/, "").split("/");
  if (first === "fiebre" || first === "ronda" || first === "datos") return { page: first };
  return { page: "inicio", province: first === "provincia" && second ? decodeURIComponent(second) : null };
}

const [route, setRoute] = createSignal<Route>(parseRoute(location.hash));
let before = route().page;
addEventListener("hashchange", () => {
  const next = parseRoute(location.hash);
  setRoute(next);
  // Cambiar de provincia no mueve la página; cambiar de sección empieza desde arriba.
  if (next.page !== before) scrollTo(0, 0);
  before = next.page;
});

export { route };
