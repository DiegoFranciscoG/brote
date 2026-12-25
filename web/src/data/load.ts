import type { Brote } from "./types";

export async function loadBrote(): Promise<Brote> {
  const response = await fetch("datos/brote.json", { cache: "no-cache" });
  if (!response.ok) throw new Error(`datos/brote.json respondió ${response.status}`);
  // Sin conexión puede llegar una copia guardada antes de que existieran estas dos medidas.
  return { field: [], delay: [], ...(await response.json()) } as Brote;
}
