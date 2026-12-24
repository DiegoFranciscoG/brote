import { createSignal, For, Show } from "solid-js";
import { addDays, localDay } from "../data/weeks";
import { longDay, weekday } from "../data/words";
import { AGES, type AgeId, CONDITIONS, type ConditionId } from "./guide";
import { type Patient, validStart } from "./rules";

export function StartForm(props: { now: Date; province: string | null; begin: (patient: Patient) => void }) {
  const today = () => localDay(props.now);
  const quick = () => ["hoy", "ayer", "anteayer"].map((text, back) => ({ text, day: addDays(today(), -back) }));
  const [start, setStart] = createSignal("");
  const [age, setAge] = createSignal<AgeId | null>(null);
  const [conditions, setConditions] = createSignal<ConditionId[]>([]);
  const [name, setName] = createSignal("");
  const [tried, setTried] = createSignal(false);
  const badStart = () => !validStart(start(), props.now);

  const submit = (event: SubmitEvent) => {
    event.preventDefault();
    setTried(true);
    const years = age();
    if (badStart() || years === null) {
      document.querySelector<HTMLElement>(badStart() ? "#inicio-fecha" : "#edad input")?.focus();
      return;
    }
    props.begin({
      name: name(),
      start: start(),
      age: years,
      conditions: conditions(),
      province: props.province,
      checks: [],
      feverEnd: null,
      seen: null,
    });
    scrollTo(0, 0);
  };

  return (
    <form class="form" onSubmit={submit} noValidate>
      <fieldset>
        <legend>¿Qué día empezó la fiebre?</legend>
        <div class="choices">
          <For each={quick()}>
            {(option) => (
              <button
                type="button"
                class="choice"
                aria-pressed={start() === option.day}
                onClick={() => setStart(option.day)}
              >
                {option.text}, {weekday(option.day)}
              </button>
            )}
          </For>
          <label class="field">
            <span>Otro día</span>
            <input
              id="inicio-fecha"
              type="date"
              value={start()}
              min={addDays(today(), -14)}
              max={today()}
              onInput={(event) => setStart(event.currentTarget.value)}
              aria-invalid={tried() && badStart()}
              aria-describedby="inicio-error"
            />
          </label>
        </div>
        <p class="error" id="inicio-error" role="alert">
          <Show when={tried() && badStart()}>Elige un día entre el {longDay(addDays(today(), -14))} y hoy.</Show>
        </p>
      </fieldset>
      <fieldset id="edad">
        <legend>¿Qué edad tiene?</legend>
        <div class="choices">
          <For each={AGES}>
            {(option) => (
              <label class="choice">
                <input
                  type="radio"
                  name="edad"
                  value={option.id}
                  checked={age() === option.id}
                  onChange={() => setAge(option.id)}
                />
                {option.text}
              </label>
            )}
          </For>
        </div>
        <p class="error" role="alert">
          <Show when={tried() && age() === null}>Falta la edad: cambia lo que hay que hacer.</Show>
        </p>
      </fieldset>
      <fieldset>
        <legend>¿Tiene algo de esto? Si no, sigue.</legend>
        <div class="choices">
          <For each={CONDITIONS}>
            {(option) => (
              <label class="choice">
                <input
                  type="checkbox"
                  checked={conditions().includes(option.id)}
                  onChange={(event) =>
                    setConditions(
                      event.currentTarget.checked
                        ? [...conditions(), option.id]
                        : conditions().filter((id) => id !== option.id),
                    )
                  }
                />
                {option.text}
              </label>
            )}
          </For>
        </div>
      </fieldset>
      <label class="field wide">
        <span>¿Cómo le dicen? Puede quedar vacío</span>
        <input
          type="text"
          value={name()}
          maxLength={40}
          autocomplete="off"
          onInput={(event) => setName(event.currentTarget.value)}
        />
      </label>
      <button type="submit" class="block big">
        Ver qué hacer hoy
      </button>
    </form>
  );
}
