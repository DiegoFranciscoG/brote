import { createMemo, createSignal, For, Show } from "solid-js";
import type { Brote, Province } from "../data/types";
import type { Patient } from "./rules";
import { asText, buildSheet } from "./sheet";

export function SheetView(props: {
  patient: Patient;
  now: Date;
  province: Province | null;
  bulletin: Brote["bulletin"] | null;
}) {
  const sheet = createMemo(() => buildSheet(props.patient, props.now, props.province, props.bulletin));
  const [told, setTold] = createSignal("");

  const share = async () => {
    const text = asText(sheet());
    try {
      if (navigator.share) {
        await navigator.share({ title: "Hoja para el médico", text });
        return;
      }
      await navigator.clipboard.writeText(text);
      setTold("Copiada. Pégala en un mensaje.");
    } catch (error) {
      // Cerrar el menú de compartir no es una falla.
      if (!(error instanceof DOMException && error.name === "AbortError"))
        setTold("No se pudo compartir. Imprímela o muéstrala en la pantalla.");
    }
  };

  return (
    <section class="sheet" aria-labelledby="hoja">
      <h2 id="hoja">La hoja para el médico</h2>
      <h3>{sheet().title}</h3>
      <dl>
        <For each={sheet().lines}>
          {(line) => (
            <div>
              <dt>{line.label}</dt>
              <dd>{line.value}</dd>
            </div>
          )}
        </For>
      </dl>
      <Show when={sheet().checks.length > 0} fallback={<p>Aquí se van sumando las revisiones, con su hora.</p>}>
        <table>
          <thead>
            <tr>
              <th scope="col">Cuándo</th>
              <th scope="col">Temperatura</th>
              <th scope="col">Qué se vio</th>
            </tr>
          </thead>
          <tbody>
            <For each={sheet().checks}>
              {(check) => (
                <tr>
                  <th scope="row">{check.when}</th>
                  <td>{check.temperature}</td>
                  <td>{check.notes}</td>
                </tr>
              )}
            </For>
          </tbody>
        </table>
      </Show>
      <Show when={sheet().place}>
        <p class="small">{sheet().place}</p>
      </Show>
      <p class="small">Anotado por la familia. No es un diagnóstico.</p>
      <p class="actions">
        <button type="button" class="block" onClick={share}>
          Compartir la hoja
        </button>
        <button type="button" class="block outline" onClick={() => print()}>
          Imprimir
        </button>
      </p>
      <p role="status">{told()}</p>
    </section>
  );
}
