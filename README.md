# brote

Dengue por provincia en Ecuador, con lo que se espera para las próximas semanas y una guía para cuidar a alguien con fiebre.

[![CI](https://github.com/DiegoFranciscoG/brote/actions/workflows/ci.yml/badge.svg)](https://github.com/DiegoFranciscoG/brote/actions/workflows/ci.yml)
[![Actualizar y publicar](https://github.com/DiegoFranciscoG/brote/actions/workflows/actualizar.yml/badge.svg)](https://github.com/DiegoFranciscoG/brote/actions/workflows/actualizar.yml)
![Julia](https://img.shields.io/badge/Julia-1.12-9558B2)
![DuckDB](https://img.shields.io/badge/DuckDB-2.0-FFF000)
![SolidJS](https://img.shields.io/badge/SolidJS-1.9-2C4F7C)
![Licencia MIT](https://img.shields.io/badge/licencia-MIT-green)

**Demo:** https://diegofranciscog.github.io/brote/

![Manabí en la semana 49 de 2026: 641 casos notificados y una llanta donde cada taco es una semana](docs/img/portada.webp)

## Problema que resuelve

El 24 de octubre de 2026, el año ya era el segundo con más dengue en Ecuador desde 1994 ([Primicias](https://www.primicias.ec/sociedad/dengue-casos-ecuador-fenomeno-nino-ministerio-salud-135931/)). En casa eso se traduce en una pregunta: alguien tiene fiebre, ¿espero o salgo al hospital? El dengue engaña, porque los días de más peligro empiezan cuando la fiebre baja.

El Ministerio de Salud publica cada semana una gaceta en PDF. Trae la curva de cada provincia dibujada, sin los números de cada semana: para sumarla o compararla hay que medirla con regla o pedir la base al Ministerio.

brote hace dos cosas:

- **A quien cuida a un enfermo** le dice en qué día va, qué señal obliga a salir y qué mostrarle al médico al llegar.
- **A quien trabaja en salud, estudia o informa** le entrega la serie semanal por provincia desde 2021, al día con cada gaceta.

## Funcionalidades

- **Fiebre en casa.** Se anota el primer día de fiebre y, tres veces al día, lo que se ve. brote lleva la cuenta de los días críticos y de las 48 horas sin fiebre, manda a emergencias con una sola señal de alarma y arma una hoja para el médico que se comparte o se imprime. Deja recordatorios en el calendario del teléfono.
- **Tu provincia.** Casos de la última semana frente a lo normal en los cinco años anteriores, y entre cuánto y cuánto se espera en las seis siguientes. Donde el cálculo no le gana a una regla simple, no se muestra y se dice por qué.
- **La ronda.** Los ocho sitios de la casa donde nace el mosquito, uno por uno, cada semana. Los que tenían larvas la vez pasada salen primero.
- **Se actualiza sola.** Busca gaceta nueva dos veces al día. Si no la puede leer, la página lo dice y conserva la anterior.
- **Funciona sin internet** después de la primera visita, y no envía nada de lo que se anota.

| La persona con fiebre | La señal que obliga a salir | La ronda |
|---|---|---|
| ![Día 4 de fiebre: son los días de más cuidado](docs/img/dia.webp) | ![Vayan ahora a emergencias, con el botón para llamar al 911](docs/img/emergencia.webp) | ![Faltan 8 sitios por revisar, empezando por el tanque](docs/img/ronda.webp) |

Las anotaciones de fiebre de estas capturas son un ejemplo de uso, no una persona real. Los casos de dengue son los de la gaceta.

![Lo que viene en Manabí y el mapa de casos por cada 100 mil habitantes](docs/img/viene.webp)

### Qué es oficial y qué es cálculo

| Dato | De quién es |
|---|---|
| Casos y muertes | Ministerio de Salud Pública. Son **preliminares**: el propio Ministerio los corrige en las semanas siguientes, casi siempre hacia arriba. |
| Casos de cada semana por provincia | Ministerio, medidos por brote sobre la curva de la gaceta. Solo entran si suman lo mismo que la tabla oficial. 2021 sale de su base de vigilancia, porque esa curva viene incompleta. |
| Lo normal | Cuenta de brote con los cinco años anteriores. |
| Lo que viene | **Estimación de brote**, con su margen. No es un dato del Ministerio. |
| Días, señales y cuidados | Organización Panamericana de la Salud (2024) y CDC, con página en [docs/investigacion.md](docs/investigacion.md#la-guía-de-la-fiebre). |

brote no diagnostica ni reemplaza a un médico.

## Arquitectura

```mermaid
flowchart LR
  MSP[Gaceta semanal en PDF<br/>Ministerio de Salud] -->|dos veces al día| L[Lector<br/>Julia y Poppler]
  L -->|39 cuentas cuadran| D[(CSV en el repositorio<br/>DuckDB en memoria)]
  L -->|una no cuadra| A[Aviso en la página]
  D --> C[Cálculo y examen<br/>Julia]
  C --> D
  D --> P[brote.json, CSV,<br/>Parquet y calendarios]
  P --> W[Página<br/>SolidJS]
  W --> T[Teléfono<br/>lo anotado no sale de aquí]
```

| Carpeta | Contenido |
|---|---|
| `engine/` | Lector de la gaceta, cálculo, examen y publicación. Julia y SQL de DuckDB |
| `data/` | Los datos, en CSV: cada gaceta nueva es un commit que muestra qué cambió |
| `web/` | La página. SolidJS y TypeScript |
| `art/` | Los objetos en 3D y el mapa, con el código que los genera |
| `entrada/` | Para dejar un PDF a mano si el sitio del Ministerio no responde |
| `deploy/` | Configuración de nginx para Docker |
| `docs/` | Investigación, modelo de datos y capturas |

## Stack y por qué

| Tecnología | Por qué |
|---|---|
| Julia 1.12 | El examen repite el cálculo en cada semana desde 2023. En Julia eso es código corriente y tarda segundos, sin pasar a otro lenguaje por velocidad. |
| DuckDB 2 | Lee los CSV, comprueba sus reglas, calcula lo normal con SQL y exporta Parquet, todo sin servidor. |
| Poppler | Abre el PDF y entrega los trazos de cada curva con sus coordenadas. |
| SolidJS 1.9 y TypeScript 7 | La página completa pesa poco y abre en un teléfono con mala señal. |
| GitHub Actions y Pages | Lee, calcula y publica cada semana sin pagar un servidor. |
| Blender 5 | Una llanta con agua es donde nace el mosquito. Aquí también es la gráfica: cada taco es una semana. |

## Modelo de datos

Nueve tablas en CSV, sus reglas y el camino de un trazo del PDF a un número, en [docs/modelo-datos.md](docs/modelo-datos.md).

## Ejecutar en local

### Con Docker

```bash
docker compose up --build                       # http://localhost:8080, con los datos guardados
docker compose run --rm motor actualizar        # busca una gaceta nueva
docker compose run --rm motor leer /entrada/gaceta.pdf
```

### Sin Docker

Necesitas [Julia](https://julialang.org/downloads/) 1.12, Poppler (`pdftotext` y `pdftocairo`), curl y Node 24.

```bash
julia --project=engine -e 'using Pkg; Pkg.instantiate()'
julia --project=engine engine/bin/brote.jl publicar web/public/datos
cd web && npm ci && npm run dev                 # http://localhost:5173
```

### El motor

| Orden | Qué hace |
|---|---|
| `actualizar [--anteriores N]` | Busca gacetas nuevas, las comprueba y las guarda. `N` lee además gacetas viejas, para medir cuánto cambian los números |
| `leer archivo.pdf [--url URL]` | Guarda una gaceta que ya tienes |
| `comprobar archivo.pdf` | Muestra las cuentas una por una, sin guardar |
| `calcular` | Repite el examen y el pronóstico |
| `base archivo.csv` | Guarda la [base de vigilancia que publicó OBSALUD](https://doi.org/10.5281/zenodo.24751583) y la compara con las gacetas |
| `publicar carpeta` | Escribe lo que usa la página |

## Variables de entorno

| Variable | Para qué | Obligatoria |
|---|---|---|
| `BROTE_PORT` | Puerto de la página con Docker; 8080 | No |
| `BROTE_DATA` | Carpeta de los datos sin Docker; `data/` | No |

brote no usa claves ni cuentas.

## Datos abiertos

Se rehacen con cada gaceta y se pueden enlazar.

| Archivo | Contenido |
|---|---|
| [`dengue-ecuador-semanal.csv`](https://diegofranciscog.github.io/brote/datos/dengue-ecuador-semanal.csv) | Casos por semana, 22 provincias y el país, desde 2021. La columna `fuente` dice si salió de la gaceta o de la base |
| [`dengue-ecuador-semanal.parquet`](https://diegofranciscog.github.io/brote/datos/dengue-ecuador-semanal.parquet) | Lo mismo, para DuckDB, Python o R |
| [`brote.json`](https://diegofranciscog.github.io/brote/datos/brote.json) | Todo lo que muestra la página, con pronóstico y examen |
| `calendario/{provincia}.ics` | Calendario para suscribirse: un aviso cada sábado |

```sql
SELECT provincia, sum(casos) AS casos
FROM 'https://diegofranciscog.github.io/brote/datos/dengue-ecuador-semanal.parquet'
WHERE anio = 2026
GROUP BY provincia ORDER BY casos DESC;
```

## Tests y cobertura

| Parte | Qué se prueba | Cobertura |
|---|---|---|
| `engine` | Una gaceta dibujada por la propia prueba, con curvas conocidas, para comparar cada número leído. Que el futuro no se cuele en el cálculo, que copiar a la regla simple no cuente como ganarle, descargas rotas y enlaces que salen del Ministerio. | 98 % |
| `web` | Las reglas de la fiebre con fechas al azar, las 48 horas, los textos y la escala de la gráfica. | 86 % |
| Navegador | El recorrido completo en computadora y teléfono: de la fiebre a emergencias, sin internet, sin datos, accesibilidad con axe y que ninguna petición salga de la página. | |

```bash
julia --project=engine engine/test/runtests.jl
cd web && npm run lint && npm test && npm run build && npm run e2e
```

Las pruebas usan datos inventados. La página, no.

### Cuánto acierta el lector

La lectura de los trazos se comparó con la base de vigilancia del Ministerio, que OBSALUD obtuvo con un pedido de información pública y publicó en diciembre de 2026.

| Año | Semanas de provincia | Idénticas |
|---|---|---|
| 2022 | 1144 | 1144 |
| 2023 | 1144 | 1143 |
| 2024 | 1144 | 1143 |

La misma comparación mostró que la curva de 2021 de la gaceta está incompleta en 14 provincias: suma 10.639 casos y la OPS registra 20.689. Usarla habría dicho que Pichincha está 39 veces por encima de lo normal, cuando son 17. Ese año sale de la base.

### Cuánto acierta el cálculo

Se le pidió predecir cada semana desde 2023 con lo que se sabía entonces. Compite contra repetir el promedio de las tres últimas semanas, la mejor de las dos reglas simples que se probaron.

| Semanas adelante | Predicciones | Menos error que la regla | Con 95 % de confianza |
|---|---|---|---|
| 1 | 4510 | 5,1 % | de 3,1 a 7,1 |
| 2 | 4488 | 5,6 % | de 2,5 a 8,5 |
| 3 | 4466 | 6,3 % | de 2,5 a 9,9 |
| 4 | 4444 | 7,7 % | de 3,1 a 12,3 |
| 5 | 4422 | 8,9 % | de 3,1 a 14,0 |
| 6 | 4400 | 9,8 % | de 3,0 a 15,8 |

En promedio la ventaja es pequeña. Por provincia cambia mucho: 26 % en Guayas, 22 % en Manabí y El Oro, 3 % en Galápagos. En Cotopaxi, Napo, Cañar, Santo Domingo y Pichincha pierde, y ahí la página no muestra pronóstico.

- El margen de 9 de cada 10 acertó 89 veces de cada 100. El de 1 de cada 2, 48.
- El error es el puntaje de intervalos ponderado, en escala logarítmica. Resultado de la gaceta 49; se repite con cada una.

### Con lo que se sabía cada semana

Ese examen usa los números ya corregidos. En la práctica la última semana llega incompleta: al comparar gacetas seguidas, una semana recién publicada termina 19 % más alta. El cálculo la completa antes de mirar hacia adelante, y se vuelve a examinar con lo que decía cada gaceta el día que salió.

| En 9 gacetas de 2026, 748 predicciones | Sin completar | Completando el atraso |
|---|---|---|
| Error frente a la regla simple | 0,7 % más | 8,7 % menos |
| Acierto del margen de 1 de cada 2 | 35 de cada 100 | 43 de cada 100 |
| Acierto del margen de 9 de cada 10 | 83 de cada 100 | 87 de cada 100 |

- El atraso se mide solo con las gacetas anteriores a cada predicción.
- **Son pocas gacetas, y de una sola temporada.** La ventaja puede cambiar cuando haya más.
- **Este año se quedó corto.** Donde hubo 30 casos o más, el número real pasó del valor central 82 de cada 100 veces: el dengue subió en meses en que suele bajar.

![El examen del cálculo, por distancia y por provincia](docs/img/examen.webp)

## Despliegue

[actualizar.yml](.github/workflows/actualizar.yml) corre a las 6:17 y a las 18:17 de Ecuador, y después de cada CI en verde:

1. Busca la gaceta nueva en la lista del Ministerio y la lee.
2. Si las cuentas cuadran, guarda los datos con un commit y rehace el examen y el pronóstico.
3. Construye la página y la publica en GitHub Pages.

Si el Ministerio no deja entrar al robot, no se insiste: se sube el PDF a `entrada/` y el mismo flujo hace el resto.

## Seguridad aplicada

- Lo que se anota de un enfermo vive en el navegador y se borra con un botón. No hay servidor que lo reciba, y una prueba vigila que no salga ninguna petición.
- Política de contenido sin orígenes externos: ni fuentes, ni analítica, ni mapas de terceros.
- El trabajo que abre archivos de internet no puede escribir en el repositorio. Otro, que no abre nada, guarda los datos.
- Solo se descarga del dominio del Ministerio, por HTTPS y con tope de tamaño. Lo hace el curl del sistema, que se actualiza con el sistema; el que trae Julia arrastraba fallas conocidas.
- Contenedor sin root, de solo lectura y sin privilegios. gitleaks y Trivy en cada cambio.

Modelo de amenazas en [SECURITY.md](SECURITY.md).

## Decisiones técnicas

- **Leer los trazos, no la imagen.** Las curvas del PDF son vectores. Medir sus coordenadas contra los ejes recupera el número exacto; reconocerlas en una foto daría aproximaciones.
- **O cuadra todo, o no entra nada.** Un número mal leído es peor que uno de la semana pasada.
- **El cálculo se gana su lugar en cada provincia.** Un promedio nacional favorable no basta para mostrarle un pronóstico a Pichincha.
- **Una señal basta.** La guía pide atención inmediata con un solo signo de alarma, así que la app no suma puntos ni pondera.
- **Solo señales que se ven en casa.** La guía incluye el hematocrito y el tamaño del hígado, que necesitan examen. No están en la lista, y la página lo dice.
- **Dos exámenes, y hay que pasar los dos.** El largo dice si el cálculo sirve en general; el de campo, si sirve con los números incompletos de cada semana.
- **Los CSV son la base.** Se leen en GitHub, y el historial muestra qué corrigió el Ministerio y cuándo.
- **Sin clima, por ahora.** Hay trabajos que usan lluvia y temperatura para anticipar la temporada con meses. Aquí se miran seis semanas y no se probó si el clima agrega algo; cada fuente más es otra que puede fallar un día.

## Roadmap

- [x] Medir el error con los números tal como salieron cada semana
- [x] Completar las últimas semanas por el atraso con que se notifica
- [ ] Leer las gacetas con el formato de enero a julio de 2026, que trae tasas y no casos por provincia
- [ ] Pedir al Ministerio la serie de Carchi y Tungurahua, que la gaceta no dibuja
- [ ] Probar si la lluvia y la temperatura mejoran el examen
- [ ] Revisar la guía de la fiebre con un médico de atención primaria

## Fuentes de datos y licencias

- Código bajo licencia [MIT](LICENSE).
- Casos: [gacetas de enfermedades transmitidas por vectores](https://www.salud.gob.ec/gacetas-vectoriales/), Ministerio de Salud Pública del Ecuador.
- Casos de 2021 y comprobación del lector: Ortiz-Prado y otros, [*Ecuador national dengue surveillance records, 2021–2025*](https://doi.org/10.5281/zenodo.24751583), OBSALUD, licencia CC BY 4.0. brote los suma por provincia y semana.
- Serie nacional de 2014 a 2020: [OpenDengue](https://opendengue.org/) V1.4, licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- Límites provinciales: [Natural Earth](https://www.naturalearthdata.com/), dominio público.
- Letras: Anybody y Hanken Grotesk, con licencia [SIL OFL 1.1](docs/licencias).
- brote no pertenece al Ministerio de Salud ni a la OPS.

## Autor

**Diego Francisco Granda Zhingre**. [GitHub](https://github.com/DiegoFranciscoG) y [LinkedIn](https://www.linkedin.com/in/diego-francisco-g-61b793254/).
