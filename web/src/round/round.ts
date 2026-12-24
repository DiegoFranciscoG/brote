// La ronda de la semana: qué sitios hay en la casa, cuáles ya se vaciaron y dónde hubo gusarapos.
import { addDays, daysBetween } from "../data/weeks";
import { PLACES, type Place, type PlaceId } from "./places";

export type Mark = "limpio" | "gusarapos";

export interface Round {
  day: string;
  marks: Partial<Record<PlaceId, Mark>>;
}

export interface House {
  /** Sitios que esta casa no tiene. */
  absent: PlaceId[];
  /** La ronda abierta y las terminadas, de la más antigua a la más nueva. */
  rounds: Round[];
}

export const EVERY = 7;
export const emptyHouse = (): House => ({ absent: [], rounds: [] });

export function present(house: House): Place[] {
  return PLACES.filter((place) => !house.absent.includes(place.id));
}

export function complete(house: House, round: Round): boolean {
  const places = present(house);
  return places.length > 0 && places.every((place) => round.marks[place.id]);
}

/** La ronda en curso: la última, mientras no se haya terminado y no pase una semana. */
export function openRound(house: House, today: string): Round | null {
  const last = house.rounds.at(-1);
  if (!last || daysBetween(last.day, today) >= EVERY) return null;
  return last;
}

export function mark(house: House, today: string, place: PlaceId, value: Mark | null): House {
  const open = openRound(house, today);
  const base: Round = open ?? { day: today, marks: {} };
  const marks = { ...base.marks };
  if (value === null) delete marks[place];
  else marks[place] = value;
  const rest = open ? house.rounds.slice(0, -1) : house.rounds;
  const rounds = Object.keys(marks).length ? [...rest, { day: base.day, marks }] : rest;
  // Medio año de rondas alcanza para ver si un sitio vuelve a tener gusarapos.
  return { ...house, rounds: rounds.slice(-26) };
}

export function toggleAbsent(house: House, place: PlaceId): House {
  const gone = house.absent.includes(place);
  const rounds = house.rounds.map((round, k) => {
    if (gone || k !== house.rounds.length - 1) return round;
    const { [place]: _, ...marks } = round.marks;
    return { ...round, marks };
  });
  return {
    absent: gone ? house.absent.filter((id) => id !== place) : [...house.absent, place],
    rounds: rounds.filter((r) => Object.keys(r.marks).length),
  };
}

/** Primero los sitios donde la vez pasada hubo gusarapos. */
export function ordered(house: House, today: string): Place[] {
  const open = openRound(house, today);
  const before = (open ? house.rounds.slice(0, -1) : house.rounds).at(-1);
  const had = (place: Place) => (before?.marks[place.id] === "gusarapos" ? 0 : 1);
  return [...PLACES].sort((a, b) => had(a) - had(b));
}

export function nextRound(house: House, today: string): string {
  const last = house.rounds.at(-1);
  if (!last) return today;
  const next = addDays(last.day, EVERY);
  return next < today ? today : next;
}

export function repeated(house: House, place: PlaceId): number {
  return house.rounds.filter((round) => round.marks[place] === "gusarapos").length;
}
