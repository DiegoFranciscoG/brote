// Los ocho sitios de la ronda. Qué hacer en cada uno sale de la nota de la OPS para la Semana de acción
// contra los mosquitos de 2025; el orden es el de la casa, de afuera hacia adentro.

export type PlaceId = "tanque" | "llanta" | "canaleta" | "botellas" | "balde" | "maceta" | "bebedero" | "florero";

export interface Place {
  id: PlaceId;
  name: string;
  todo: string;
}

export const ROUND_SOURCE = {
  name: "OPS, Semana de acción contra los mosquitos, nota conceptual (2025)",
  url: "https://www.paho.org/sites/default/files/nota-conceptual-sam-2025_2.pdf",
};

export const PLACES: readonly Place[] = [
  {
    id: "tanque",
    name: "Tanque",
    todo: "Cepilla las paredes por dentro, donde quedan pegados los huevos, y tápalo bien.",
  },
  { id: "llanta", name: "Llantas", todo: "Vacíala y guárdala bajo techo. Si no sirve, que se la lleven." },
  { id: "canaleta", name: "Canaletas", todo: "Saca las hojas para que el agua corra." },
  { id: "botellas", name: "Botellas y tarrinas", todo: "Bota las que sobran y deja las otras boca abajo." },
  { id: "balde", name: "Baldes", todo: "Vacíalo, cepíllalo y guárdalo boca abajo." },
  { id: "maceta", name: "Platos de maceta", todo: "Bota el agua y lava el plato." },
  { id: "bebedero", name: "Bebedero", todo: "Cambia el agua y friega el plato." },
  { id: "florero", name: "Floreros", todo: "Cambia el agua y lava el florero por dentro." },
];
