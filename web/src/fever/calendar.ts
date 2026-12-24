// Los recordatorios como archivo de calendario: funcionan con la página cerrada y sin internet.
import { addDays } from "../data/weeks";
import { CRITICAL_FIRST, CRITICAL_LAST, type Patient } from "./rules";

const escaped = (text: string) => text.replace(/([\\;,])/g, "\\$1").replace(/\n/g, "\\n");

/** RFC 5545 corta cada línea a 75 octetos; las tildes ocupan dos. */
export function fold(line: string): string {
  const encoder = new TextEncoder();
  const out: string[] = [];
  let current = "";
  let size = 0;
  for (const letter of line) {
    const weight = encoder.encode(letter).length;
    if (size + weight > 74) {
      out.push(current);
      current = " ";
      size = 1;
    }
    current += letter;
    size += weight;
  }
  return [...out, current].join("\r\n");
}

const compact = (day: string) => day.replaceAll("-", "");
const local = (moment: Date) => {
  const two = (n: number) => String(n).padStart(2, "0");
  return `${moment.getFullYear()}${two(moment.getMonth() + 1)}${two(moment.getDate())}T${two(moment.getHours())}${two(moment.getMinutes())}00`;
};

export function reminders(patient: Patient, now: Date, page: string): string {
  const stamp = `${now.toISOString().replace(/[-:]/g, "").slice(0, 15)}Z`;
  const who = patient.name || "la persona con fiebre";
  const events: { uid: string; starts: string; title: string; body: string }[] = [];
  const body = `Barriga, vómito, sangrado, si está muy decaída, si respira bien, si tomó líquido y si orinó. Si hay una señal, vayan a emergencias.\n${page}`;
  for (let day = CRITICAL_FIRST; day <= CRITICAL_LAST; day++) {
    const date = addDays(patient.start, day - 1);
    for (const hour of ["07", "13", "20"]) {
      const starts = `${compact(date)}T${hour}0000`;
      if (starts <= local(now)) continue;
      events.push({ uid: `fiebre-${date}-${hour}`, starts, title: `Día ${day}: revisar a ${who}`, body });
    }
  }
  if (patient.feverEnd) {
    const until = new Date(new Date(patient.feverEnd).getTime() + 48 * 3_600_000);
    if (until > now)
      events.push({
        uid: `alta-${patient.start}`,
        starts: local(until),
        title: `48 horas sin fiebre: revisar a ${who}`,
        body,
      });
  }
  const lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//brote//fiebre en casa//ES", "CALSCALE:GREGORIAN"];
  for (const event of events) {
    lines.push(
      "BEGIN:VEVENT",
      `UID:${event.uid}@brote`,
      `DTSTAMP:${stamp}`,
      `DTSTART:${event.starts}`,
      "DURATION:PT10M",
      `SUMMARY:${escaped(event.title)}`,
      `DESCRIPTION:${escaped(event.body)}`,
      "BEGIN:VALARM",
      "ACTION:DISPLAY",
      `DESCRIPTION:${escaped(event.title)}`,
      "TRIGGER:PT0M",
      "END:VALARM",
      "END:VEVENT",
    );
  }
  return `${[...lines, "END:VCALENDAR"].map(fold).join("\r\n")}\r\n`;
}
