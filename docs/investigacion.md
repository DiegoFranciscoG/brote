# Investigación

Qué se consultó antes de construir brote y qué se tomó de cada fuente. Todas las consultas son del 24 de diciembre de 2026.

## El problema en Ecuador

| # | Fuente | Qué se tomó |
|---|---|---|
| 1 | [Gaceta de enfermedades transmitidas por vectores, semana 49 de 2026, MSP](https://www.salud.gob.ec/wp-content/uploads/2026/12/ETV_Gaceta_49.pdf) | 56.629 casos y 63 muertes hasta el 12 de diciembre. Tabla del año por provincia y curvas semanales de 22 provincias desde 2021, dibujadas y sin cifras. La propia gaceta llama preliminares a sus datos. |
| 2 | [Lista de gacetas de 2026, MSP](https://www.salud.gob.ec/gacetas-vectoriales-2026/) | Una página por año. El texto del enlace dice la semana; el nombre del archivo cambia de forma y a veces no coincide, así que el lector se guía por el texto. |
| 3 | [Primicias, 29 oct 2026](https://www.primicias.ec/sociedad/dengue-casos-ecuador-fenomeno-nino-ministerio-salud-135931/) | Con los casos hasta el 24 de octubre, 2026 ya superaba a 2015 y era el segundo año con más dengue desde 1994, después de 2024. |

## La guía de la fiebre

Las señales, los días y los cuidados salen de aquí. La página es la del archivo PDF.

| # | Fuente | Página | Qué se tomó |
|---|---|---|---|
| 4 | [OPS, *Algoritmos para el manejo clínico de los casos de dengue* (2024)](https://www.paho.org/sites/default/files/2024-05/2024-cde-algoritmos-manejo-clinico-dengue-es_0.pdf) | 5 | La fase febril dura de 2 a 7 días. |
| | | 6 | La fase crítica llega en los primeros 3 a 7 días, cuando la temperatura baja a 37,5 °C o menos, y dura de 24 a 48 horas. |
| | | 9 | Signos de alarma: piden vigilancia estricta y atención médica inmediata. |
| | | 10 | Dengue grave: choque o dificultad para respirar, sangrado grave, daño de órganos. |
| | | 14 | Quién puede cuidarse en casa: tolera líquidos, orina al menos una vez cada seis horas y no tiene otra condición. |
| | | 15 | Quién no: embarazo, hasta un año, desde 65, obesidad mórbida, presión alta, diabetes, asma, enfermedad del riñón, de la sangre o crónica del hígado, úlcera o gastritis, anticoagulantes; quien vive solo, lejos o sin transporte. |
| | | 19 | Cuidados en casa, y control hasta 48 horas después de que baja la fiebre sin medicina. |
| 5 | [OPS, *Definiciones de caso, clasificación clínica y fases de la enfermedad* (2023)](https://www.paho.org/sites/default/files/2023-09/2023-cde-definiciones-caso-dengue-chik-zika-es.pdf) | | La fase crítica empieza cuando baja la temperatura. |
| 6 | [CDC, *Clinical Features of Dengue*](https://www.cdc.gov/dengue/hcp/clinical-signs/index.html) | | Vómito persistente: 3 o más en una hora, o 4 en seis. |
| 7 | [CDC, *Caring for a family member with dengue*](https://stacks.cdc.gov/view/cdc/35715) | | Sangre en vómito o heces, piel pálida, fría o húmeda; dormir bajo toldo; evitar aspirina e ibuprofeno. |
| 8 | [OPS, *Semana de acción contra los mosquitos*, nota conceptual (2025)](https://www.paho.org/sites/default/files/nota-conceptual-sam-2025_2.pdf) | | De huevo a adulto pasan de 7 a 10 días: por eso la ronda es semanal. Qué hacer en cada recipiente. |

**Lo que la guía incluye y la app no.** El aumento del hematocrito, el hígado crecido y la acumulación de líquidos se ven con un examen o los encuentra un médico. La pobreza extrema es un criterio de riesgo social que no se pregunta. La página dice que solo están las señales que se pueden ver en casa.

## Datos

| # | Fuente | Qué se tomó |
|---|---|---|
| 9 | [Ortiz-Prado y otros, *Ecuador national dengue surveillance records, 2021–2025*, OBSALUD (Zenodo, 2 dic 2026)](https://doi.org/10.5281/zenodo.24751583), CC BY 4.0 | La base de vigilancia del Ministerio, obtenida con un pedido de información pública: 58.750 registros hasta la semana 36 de 2025. Sirvió para comprobar el lector y para reemplazar el 2021 de la gaceta. Se usó la [copia de los autores en GitHub](https://github.com/OneHealthUDLA/OBSALUDDENGUE). |
| 10 | [Clarke y otros, *A global dataset of publicly available dengue case count data*, *Scientific Data* (2024)](https://doi.org/10.1038/s41597-024-03120-7), OpenDengue V1.4, CC BY 4.0 | Serie semanal del país desde 2014, y los totales anuales que confirman que el 2021 de la gaceta está incompleto (20.689 casos según la OPS). |
| 11 | [Natural Earth](https://www.naturalearthdata.com/), dominio público | Límites de las provincias. |

## Predecir el dengue

| # | Fuente | Qué se tomó |
|---|---|---|
| 12 | [Lowe y otros, *Climate services for health: predicting the evolution of the 2016 dengue season in Machala, Ecuador*, *The Lancet Planetary Health* 1(4), 2017](https://doi.org/10.1016/S2542-5196(17)30064-5) | Antecedente en Ecuador: usa el clima y El Niño para anticipar la temporada de una ciudad con meses. brote mira algo distinto, todas las provincias y pocas semanas. |
| 13 | [Wu y otros, *Ensemble approaches for short-term dengue fever forecasts*, *PNAS* 122(33), 2025](https://doi.org/10.1073/pnas.2422335122) | En 187 lugares ningún modelo gana siempre. Por eso el examen se hace y se muestra provincia por provincia. |
| 14 | [*2024 Dengue Forecasting Sprint* de Brasil, *PNAS*](https://doi.org/10.1073/pnas.2508989123) | Calificar pronósticos con margen, no solo con un número, y siempre contra una referencia. |
| 15 | [Codeço y otros, *InfoDengue: a nowcasting system for the surveillance of dengue fever transmission*, bioRxiv 046193](https://www.biorxiv.org/content/10.1101/046193) | Los últimos datos llegan incompletos. brote mide cuánto les falta y los completa antes de predecir. |
| 16 | [Bosse y otros, *Scoring epidemiological forecasts on transformed scales*, *PLOS Computational Biology* (2023)](https://doi.org/10.1371/journal.pcbi.1011393) | Calificar en escala logarítmica, para que una provincia grande no decida sola el resultado. |
| 17 | [Bortman, *Elaboración de corredores o canales endémicos mediante planillas de cálculo*, *Rev Panam Salud Pública* (1999)](https://iris.paho.org/handle/10665.2/8562) | Lo normal de cada semana, con los cinco años anteriores. |

## Qué existe y qué aporta brote

- **Las gacetas del Ministerio** tienen los casos de cada semana, en un PDF con las curvas dibujadas.
- **La base de OBSALUD** tiene más detalle que brote, hasta el establecimiento. Se entregó una vez y llega a septiembre de 2025.
- **OpenDengue** tiene la serie del país; por provincia y semana, para Ecuador, solo tramos entre 2018 y 2020.
- **InfoDengue** hace alertas semanales, para Brasil.

No se encontró para Ecuador una serie semanal por provincia que se actualice sola, ni un pronóstico público por provincia. brote aporta eso y lo une a la decisión que toma una familia cuando hay fiebre en casa.

## Lo que se midió al construirlo

- **El lector.** 3430 de 3432 semanas de provincia entre 2022 y 2024 son idénticas a la base de vigilancia. En 2025 coinciden 687 de 792; las demás cambiaron después, porque los casos se reportan tarde.
- **El 2021 de la gaceta.** Ocho provincias están completas. En las otras catorce faltan casos: Guayas dibuja 6519 y la base tiene 8251; Manabí, 502 y 3237.
- **El atraso.** Con 18 gacetas de 2026, de la semana 31 a la 49, una semana recién publicada termina 19 % más alta; la anterior, 9 %; la de once semanas atrás, 0,1 %. Es la razón entre lo que dicen dos gacetas seguidas de la misma semana, sumando las provincias: el método *chain ladder*, que usan los seguros para sus reclamos tardíos.
- **El cálculo con lo que se sabía.** Sin completar el atraso empataba con la regla simple. Completándolo se equivoca 8,7 % menos, en 9 gacetas.
- **El cálculo.** Medido solo en 2025 y 2026, la ventaja es parecida a la del examen completo, y con tan pocas semanas no se puede asegurar para las distancias de cuatro a seis.

## Supuestos

- **El mismo atraso en todas partes.** Lo que falta se mide para el país y se aplica igual a cada provincia. Con más gacetas se podrá medir una por una.
- **Los números finales tampoco son finales.** Para calificar se esperan cuatro semanas. A esa edad todavía falta cerca de 2 %.
- **Notificado no es contagiado.** Quien no fue al médico no aparece, y una provincia que reporta mejor parece tener más dengue.
- **La provincia es la del establecimiento**, no siempre la de la persona o la del contagio.
- **La guía de la fiebre no la revisó un médico.** Se copió de las fuentes citadas y se simplificó el lenguaje. Conviene esa revisión antes de recomendarla en un centro de salud.
