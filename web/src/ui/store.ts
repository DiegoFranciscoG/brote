// Lo que la persona anota se queda en su teléfono. Nada de esto sale por la red.
import { createSignal, type Signal } from "solid-js";

export function saved<T>(key: string, initial: T, valid: (value: unknown) => value is T): Signal<T> {
  let start = initial;
  try {
    const text = localStorage.getItem(key);
    const value: unknown = text === null ? null : JSON.parse(text);
    if (text !== null && valid(value)) start = value;
  } catch {
    // Un navegador privado puede negar el almacenamiento: la página sigue, solo que no recuerda.
  }
  const [get, set] = createSignal<T>(start, { equals: false });
  const write = ((next: unknown) => {
    const value = set(next as never) as T;
    try {
      if (value === null) localStorage.removeItem(key);
      else localStorage.setItem(key, JSON.stringify(value));
    } catch {
      // Igual que al leer.
    }
    return value;
  }) as Signal<T>[1];
  return [get, write];
}
