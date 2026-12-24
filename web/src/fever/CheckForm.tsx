import { createSignal, For, Show } from "solid-js";
import { SIGNS, type SignId } from "./guide";
import type { Check } from "./rules";
import { parseTemperature } from "./temperature";

export function CheckForm(props: { save: (check: Check) => void }) {
  const [signs, setSigns] = createSignal<SignId[]>([]);
  const [drinks, setDrinks] = createSignal<boolean | null>(null);
  const [urinates, setUrinates] = createSignal<boolean | null>(null);
  const [heat, setHeat] = createSignal("");
  const [given, setGiven] = createSignal("");
  const [tried, setTried] = createSignal(false);
  const [done, setDone] = createSignal(false);
  const temperature = () => parseTemperature(heat());

  const submit = (event: SubmitEvent) => {
    event.preventDefault();
    setTried(true);
    const degrees = temperature();
    // Con una señal marcada no hace falta contestar nada más.
    if (degrees === undefined || (signs().length === 0 && (drinks() === null || urinates() === null))) return;
    props.save({
      at: new Date().toISOString(),
      signs: signs(),
      drinks: drinks() ?? true,
      urinates: urinates() ?? true,
      temperature: degrees,
      given: given(),
    });
    setSigns([]);
    setDrinks(null);
    setUrinates(null);
    setHeat("");
    setGiven("");
    setTried(false);
    setDone(true);
    scrollTo({ top: 0, behavior: "smooth" });
  };

  const yesNo = (legend: string, name: string, value: () => boolean | null, set: (v: boolean) => void) => (
    <fieldset>
      <legend>{legend}</legend>
      <div class="choices">
        <For each={[true, false]}>
          {(option) => (
            <label class="choice">
              <input type="radio" name={name} checked={value() === option} onChange={() => set(option)} />
              {option ? "Sí" : "No"}
            </label>
          )}
        </For>
      </div>
      <p class="error" role="alert">
        <Show when={tried() && signs().length === 0 && value() === null}>Falta contestar esta.</Show>
      </p>
    </fieldset>
  );

  return (
    <form class="form" onSubmit={submit} noValidate onInput={() => setDone(false)}>
      <fieldset>
        <legend>¿Le pasa algo de esto?</legend>
        <div class="choices tall">
          <For each={SIGNS}>
            {(sign) => (
              <label class="choice">
                <input
                  type="checkbox"
                  checked={signs().includes(sign.id)}
                  onChange={(event) =>
                    setSigns(
                      event.currentTarget.checked ? [...signs(), sign.id] : signs().filter((id) => id !== sign.id),
                    )
                  }
                />
                {sign.text}
              </label>
            )}
          </For>
        </div>
      </fieldset>
      <Show when={signs().length > 0}>
        <p class="alarm" role="alert">
          Con una de estas basta: vayan ya a emergencias. <a href="tel:911">Llamar al 911</a>
        </p>
      </Show>
      {yesNo("¿Está tomando líquido?", "bebe", drinks, setDrinks)}
      {yesNo("¿Orinó en las últimas seis horas?", "orina", urinates, setUrinates)}
      <div class="pair">
        <label class="field">
          <span>Temperatura, si la midieron (°C)</span>
          <input
            type="text"
            inputmode="decimal"
            value={heat()}
            placeholder="38,5"
            onInput={(event) => setHeat(event.currentTarget.value)}
            aria-invalid={temperature() === undefined}
            aria-describedby="calor"
          />
        </label>
        <label class="field">
          <span>¿Le dieron alguna medicina? Cuál y a qué hora</span>
          <input
            type="text"
            value={given()}
            maxLength={120}
            autocomplete="off"
            onInput={(event) => setGiven(event.currentTarget.value)}
          />
        </label>
      </div>
      <p class="error" id="calor" role="alert">
        <Show when={temperature() === undefined}>Escribe la temperatura en grados, entre 33 y 43.</Show>
      </p>
      <button type="submit" class="block big">
        Guardar revisión
      </button>
      <p role="status">
        <Show when={done()}>Revisión guardada.</Show>
      </p>
    </form>
  );
}
