import type { Province } from "../data/types";

/** Tres caminos porque cada teléfono tiene el suyo: el de Android no sabe seguir un calendario ajeno. */
export function CalendarLinks(props: { province: Province }) {
  const file = () => new URL(`datos/calendario/${props.province.slug}.ics`, document.baseURI).href;
  const page = () => new URL("#/ronda", document.baseURI).href;
  const google = () => {
    const query = new URLSearchParams({
      action: "TEMPLATE",
      text: "Ronda de la casa: vaciar lo que guarda agua",
      details: `La lista de tu casa: ${page()}`,
      dates: "20260103/20260104",
      recur: "RRULE:FREQ=WEEKLY;BYDAY=SA",
    });
    return `https://calendar.google.com/calendar/render?${query}`;
  };
  return (
    <p class="calendars">
      <a href={file().replace(/^https?:/, "webcal:")}>En iPhone o computadora</a>
      <a href={file()} download={`ronda-${props.province.slug}.ics`}>
        Descargar el archivo
      </a>
      <a href={google()} target="_blank" rel="noreferrer">
        En Google Calendar
      </a>
    </p>
  );
}
