// La forma de datos/brote.json. La escribe engine/src/publish.jl cada vez que hay gaceta nueva.

export type Situation = "alto" | "normal" | "bajo" | "casi-nada";

export interface Now {
  /** Casos por semana, promedio de las últimas cuatro semanas con dato. */
  cases: number;
  normal: number;
  low: number;
  high: number;
  state: Situation;
  /** Cuántas veces lo normal. Queda vacío donde lo normal es no tener casos. */
  times: number | null;
}

export interface Normal {
  low: number[];
  middle: number[];
  high: number[];
}

export interface ForecastWeek {
  year: number;
  week: number;
  starts: string;
  low90: number;
  low50: number;
  central: number;
  high50: number;
  high90: number;
}

export interface Province {
  code: string;
  name: string;
  slug: string;
  region: "costa" | "sierra" | "amazonia" | "insular";
  /** Casos del año según la tabla de la gaceta. */
  cases: number;
  warning: number;
  severe: number;
  /** Casos del año por cada 100 mil habitantes, según la misma tabla. */
  rate: number;
  /** Vacío en las provincias que la gaceta no dibuja. */
  weekly: Record<string, number[]> | null;
  normal: Record<string, Normal> | null;
  now: Now | null;
  /** Cuánto menos se equivoca el cálculo aquí que la regla simple. Si no es mayor que cero, no hay pronóstico. */
  gain: number | null;
  forecast: ForecastWeek[];
}

export interface ExamRow {
  horizon: number;
  predictions: number;
  score: number;
  simpleScore: number;
  simpleName: string;
  gain: number;
  gainLow: number;
  gainHigh: number;
  inside50: number;
  inside90: number;
}

/** El examen con lo que decía cada gaceta el día que salió, antes de las correcciones. */
export interface FieldRow {
  horizon: number;
  bulletins: number;
  predictions: number;
  gain: number;
  inside50: number;
  inside90: number;
}

export interface LateReport {
  year: number;
  week: number;
  said: number;
  now: number;
}

export interface Brote {
  checkedAt: string;
  /** Qué falló en la última búsqueda. `week` viene vacío si no se pudo ni abrir la lista. */
  problem: { week: string | null; message: string } | null;
  bulletin: {
    year: number;
    week: number;
    starts: string;
    ends: string;
    cutoff: string;
    cases: number;
    deaths: number;
    checks: number;
    url: string;
  };
  country: {
    weekly: Record<string, number[]>;
    normal: Record<string, Normal>;
    now: Now;
    history: [string, number][];
  };
  provinces: Province[];
  exam: ExamRow[];
  /** Vacío mientras no haya gacetas suficientes para medir el atraso. */
  field: FieldRow[];
  /** Por cuánto se multiplica cada semana reciente para llegar a su número final. La primera es la última publicada. */
  delay: number[];
  /** Semanas de provincia comparadas con la base de vigilancia del Ministerio, y cuántas son idénticas. */
  contrast: { compared: number; equal: number };
  late: LateReport[];
}
