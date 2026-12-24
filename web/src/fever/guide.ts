// Lo que dicen las guías, con su fuente en cada línea. Si una señal no está en una guía oficial, no entra.

export interface Source {
  name: string;
  url: string;
  /** Qué se tomó y en qué página del PDF está. */
  used: string;
}

export const SOURCES = {
  ops2024: {
    name: "OPS, Algoritmos para el manejo clínico de los casos de dengue (2024)",
    url: "https://www.paho.org/sites/default/files/2024-05/2024-cde-algoritmos-manejo-clinico-dengue-es_0.pdf",
    used: "Días de fiebre y días críticos, páginas 5 y 6. Señales de alarma y dengue grave, 9 y 10. Quién puede cuidarse en casa y quién no, 14 y 15. Cuidados y las 48 horas, 19.",
  },
  ops2023: {
    name: "OPS, Definiciones de caso, clasificación clínica y fases de la enfermedad (2023)",
    url: "https://www.paho.org/sites/default/files/2023-09/2023-cde-definiciones-caso-dengue-chik-zika-es.pdf",
    used: "La fase crítica empieza cuando la temperatura baja.",
  },
  cdc: {
    name: "CDC, Clinical Features of Dengue (2026)",
    url: "https://www.cdc.gov/dengue/hcp/clinical-signs/index.html",
    used: "Cuántos vómitos son demasiados: 3 en una hora o 4 en seis.",
  },
  cdcHome: {
    name: "CDC, Cuidado de una persona con dengue (hoja para la familia)",
    url: "https://stacks.cdc.gov/view/cdc/35715",
    used: "Cómo se ven las señales en casa, dormir bajo toldo, y no dar aspirina ni ibuprofeno.",
  },
} satisfies Record<string, Source>;

export type SignId =
  "abdomen" | "vomito" | "sangrado" | "sangre-interna" | "aletargada" | "desmayo" | "respira" | "piel-fria";

export interface Sign {
  id: SignId;
  /** Como lo ve alguien en casa. */
  text: string;
  /** Como lo escribe la hoja para el médico. */
  clinical: string;
  source: keyof typeof SOURCES;
}

export const SIGNS: readonly Sign[] = [
  {
    id: "abdomen",
    text: "Dolor fuerte de barriga que no se le pasa",
    clinical: "Dolor abdominal intenso y sostenido",
    source: "ops2024",
  },
  {
    id: "vomito",
    text: "Vomita sin parar: 3 veces en una hora o 4 en seis horas",
    clinical: "Vómitos persistentes",
    source: "cdc",
  },
  { id: "sangrado", text: "Le sangran las encías o la nariz", clinical: "Sangrado de mucosas", source: "ops2024" },
  {
    id: "sangre-interna",
    text: "Hay sangre en el vómito o en las heces",
    clinical: "Sangre en vómito o heces",
    source: "cdcHome",
  },
  {
    id: "aletargada",
    text: "Está muy decaída, cuesta despertarla, o muy irritable",
    clinical: "Letargo o irritabilidad",
    source: "ops2024",
  },
  {
    id: "desmayo",
    text: "Se desmaya o se marea al pararse",
    clinical: "Lipotimia o hipotensión postural",
    source: "ops2024",
  },
  { id: "respira", text: "Le cuesta respirar", clinical: "Dificultad respiratoria", source: "ops2024" },
  {
    id: "piel-fria",
    text: "Tiene la piel pálida, fría o sudada",
    clinical: "Piel pálida, fría o húmeda",
    source: "cdcHome",
  },
];

export type AgeId = "hasta-1" | "2-a-64" | "65-o-mas";
export const AGES: readonly { id: AgeId; text: string }[] = [
  { id: "hasta-1", text: "Hasta 1 año" },
  { id: "2-a-64", text: "De 2 a 64 años" },
  { id: "65-o-mas", text: "65 años o más" },
];

export type ConditionId =
  | "embarazo"
  | "diabetes"
  | "hipertension"
  | "asma"
  | "rinon"
  | "higado"
  | "sangre"
  | "gastritis"
  | "anticoagulante"
  | "obesidad"
  | "sola"
  | "lejos";

/** Condiciones asociadas y riesgo social con que la guía no manda a nadie a casa sin médico (grupo B1). */
export const CONDITIONS: readonly { id: ConditionId; text: string }[] = [
  { id: "embarazo", text: "Está embarazada" },
  { id: "diabetes", text: "Diabetes" },
  { id: "hipertension", text: "Presión alta" },
  { id: "asma", text: "Asma" },
  { id: "rinon", text: "Enfermedad del riñón" },
  { id: "higado", text: "Enfermedad crónica del hígado" },
  { id: "sangre", text: "Anemia falciforme u otra enfermedad de la sangre" },
  { id: "gastritis", text: "Úlcera o gastritis" },
  { id: "anticoagulante", text: "Toma anticoagulantes" },
  { id: "obesidad", text: "Obesidad mórbida" },
  { id: "sola", text: "Vive sola" },
  { id: "lejos", text: "Vive lejos o sin cómo llegar a un hospital" },
];

export const HOME_CARE: readonly { text: string; source: keyof typeof SOURCES }[] = [
  {
    text: "Que descanse y tome líquido seguido: agua, suero oral, sopa, jugo. Tiene que orinar al menos cada seis horas.",
    source: "ops2024",
  },
  {
    text: "Nada de aspirina ni ibuprofeno: pueden hacerla sangrar. Para la fiebre, paracetamol, con la dosis que diga el médico o la etiqueta.",
    source: "cdcHome",
  },
  { text: "Si la fiebre sube, paños de agua tibia en la frente.", source: "ops2024" },
  {
    text: "Mientras tenga fiebre, que duerma bajo toldo. Un mosquito que la pique puede llevar el virus al resto de la casa.",
    source: "cdcHome",
  },
];
