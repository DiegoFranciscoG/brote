import type { Brote } from "./types";

export async function loadBrote(): Promise<Brote> {
  const response = await fetch("datos/brote.json", { cache: "no-cache" });
  if (!response.ok) throw new Error(`datos/brote.json respondió ${response.status}`);
  return (await response.json()) as Brote;
}
