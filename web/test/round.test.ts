import { describe, expect, it } from "vitest";
import { PLACES } from "../src/round/places";
import {
  complete,
  emptyHouse,
  type House,
  mark,
  nextRound,
  openRound,
  ordered,
  present,
  repeated,
  toggleAbsent,
} from "../src/round/round";

const day = "2026-12-24";
const all = (house: House, today: string, dirty: string[] = []) =>
  present(house).reduce(
    (h, place) => mark(h, today, place.id, dirty.includes(place.id) ? "gusarapos" : "limpio"),
    house,
  );

describe("la ronda", () => {
  it("se termina cuando cada sitio que hay en la casa está marcado", () => {
    let house = toggleAbsent(emptyHouse(), "canaleta");
    house = mark(house, day, "tanque", "limpio");
    expect(complete(house, openRound(house, day) as never)).toBe(false);
    house = all(house, day);
    expect(complete(house, openRound(house, day) as never)).toBe(true);
    expect(present(house)).toHaveLength(PLACES.length - 1);
  });

  it("la siguiente toca a los siete días y no antes de hoy", () => {
    const house = all(emptyHouse(), day);
    expect(nextRound(house, "2026-12-26")).toBe("2026-12-31");
    expect(nextRound(house, "2027-01-09")).toBe("2027-01-09");
    expect(nextRound(emptyHouse(), day)).toBe(day);
  });

  it("pasada una semana empieza otra y guarda la anterior", () => {
    let house = all(emptyHouse(), day, ["florero"]);
    expect(openRound(house, "2026-12-30")).not.toBeNull();
    expect(openRound(house, "2026-12-31")).toBeNull();
    house = mark(house, "2026-12-31", "florero", "gusarapos");
    expect(house.rounds).toHaveLength(2);
    expect(repeated(house, "florero")).toBe(2);
  });

  it("pone primero el sitio que tuvo gusarapos la vez pasada", () => {
    const house = all(emptyHouse(), day, ["florero"]);
    expect(ordered(house, "2027-01-02")[0]?.id).toBe("florero");
    expect(ordered(house, day)[0]?.id).toBe("tanque");
  });

  it("desmarcar el único sitio borra la ronda vacía", () => {
    const house = mark(mark(emptyHouse(), day, "balde", "limpio"), day, "balde", null);
    expect(house.rounds).toHaveLength(0);
  });

  it("decir que un sitio no existe quita su marca, y se puede deshacer", () => {
    const marked = mark(mark(emptyHouse(), day, "balde", "limpio"), day, "tanque", "limpio");
    const gone = toggleAbsent(marked, "balde");
    expect(gone.rounds[0]?.marks).toEqual({ tanque: "limpio" });
    expect(toggleAbsent(gone, "balde").absent).toEqual([]);
  });

  it("guarda medio año", () => {
    let house = emptyHouse();
    for (let week = 0; week < 40; week++)
      house = mark(house, new Date(Date.UTC(2026, 0, 4 + week * 7)).toISOString().slice(0, 10), "balde", "limpio");
    expect(house.rounds).toHaveLength(26);
  });
});
