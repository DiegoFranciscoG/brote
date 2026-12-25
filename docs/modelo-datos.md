# Modelo de datos

Los datos viven en `data/`, en CSV. En cada corrida DuckDB los carga en memoria con sus reglas ([001_tables.sql](../engine/sql/001_tables.sql)), hace las cuentas en vistas ([002_views.sql](../engine/sql/002_views.sql)) y los vuelve a escribir en el mismo orden, para que cada commit muestre solo lo que cambió.

```mermaid
erDiagram
  province ||--o{ weekly_case : tiene
  province ||--o{ registry_case : tiene
  province ||--o{ province_total : tiene
  province ||--o{ forecast : tiene
  province ||--o{ exam_province : tiene
  bulletin ||--o{ province_total : trae
  bulletin ||--o{ revision : cambia
  weekly_case ||--o{ revision : "queda en"
  exam ||--o{ forecast : autoriza
  field_exam ||--o{ forecast : autoriza
  revision ||--o{ delay : mide
  delay ||--o{ forecast : completa
  exam_province ||--o{ forecast : autoriza

  province {
    varchar code PK
    varchar name
    varchar region
  }
  bulletin {
    int year PK
    int week PK
    date cutoff
    int cases
    int deaths
    int checks_passed
    varchar url
    varchar sha256
  }
  weekly_case {
    varchar code PK
    int year PK
    int week PK
    int cases
  }
  registry_case {
    varchar code PK
    int year PK
    int week PK
    int cases
  }
  revision {
    int bulletin_year PK
    int bulletin_week PK
    varchar code PK
    int year PK
    int week PK
    int cases
  }
  province_total {
    varchar code PK
    int year PK
    int week PK
    int cases
    int warning
    int severe
    decimal rate
  }
  forecast {
    int made_week PK
    varchar code PK
    int week PK
    int low90
    int low50
    int central
    int high50
    int high90
  }
  exam {
    int made_week PK
    int horizon PK
    double gain
    double gain_low
    double gain_high
  }
  exam_province {
    int made_week PK
    varchar code PK
    double gain
  }
  field_exam {
    int made_week PK
    int horizon PK
    int bulletins
    double score
    double simple_score
  }
  delay {
    int made_week PK
    int weeks_ago PK
    double factor
  }
```

`national_history` va aparte: los casos semanales del país desde 2014, de OpenDengue. El código `00` es el país.

## Cada tabla

| Tabla | Qué guarda |
|---|---|
| `bulletin` | Una fila por gaceta. Con huella SHA-256 si se leyó entera; sin ella si solo se conoce su total |
| `weekly_case` | Lo que mide el lector en la última gaceta, sin tocar |
| `registry_case` | Lo mismo según la base de vigilancia, hasta la semana 36 de 2025 |
| `revision` | Cada número que apareció o cambió, y con qué gaceta. Las 13 últimas semanas de cada gaceta están siempre: de aquí sale el atraso |
| `province_total` | La tabla de la gaceta: total del año, casos con signos de alarma, graves y tasa |
| `forecast` | Pronóstico, solo de las distancias y provincias que pasaron el examen |
| `exam`, `exam_province` | El examen largo, por distancia y por provincia, con los números ya corregidos |
| `field_exam` | El examen de campo: predecir con lo que decía cada gaceta el día que salió |
| `delay` | Por cuánto se multiplica cada una de las 12 últimas semanas para llegar a su número final |

## De un trazo a un número

1. **Dibujo.** Poppler convierte la página del PDF en trazos con coordenadas. Los textos salen aparte, con su posición.
2. **Gráfica.** Cada una se reconoce por su título. Las marcas de los ejes dan la escala: cuántos puntos del papel son una semana y cuántos son un caso. La semana se lee de la etiqueta de cada marca, porque el eje se salta las que no tuvieron casos en ningún año: en la gaceta 48 de 2026, el de Galápagos pasa de la 48 a la 50. En las gráficas angostas, que rotulan una de cada dos, puede no saberse cuál falta. Entonces se escoge la que coincide con los años que ya estaban guardados, y si ninguna gana, la gaceta se rechaza.
3. **Año.** El color de la línea dice el año. Cuando dos años comparten color, los separa el orden en que se dibujaron.
4. **Número.** La altura de cada vértice, dividida para la escala, da los casos. Tiene que caer casi exacta en un entero. La escala sale de las etiquetas impresas y se afina con todos los puntos. Los vértices que el PDF ahorra, porque la línea sigue recta, se completan.
5. **Cuentas.** 39 en la gaceta 49: cada curva contra la tabla de su provincia, la del país contra su total de cada año, y lo que sobra contra las provincias sin gráfica. Si una falla, no se guarda nada.

## Qué número se usa

La vista `case_week` elige uno por semana y dice de dónde salió:

- **De 2022 en adelante, la gaceta.** Se actualiza cada semana. Contra la base de vigilancia, 3430 de 3432 semanas de provincia son idénticas.
- **2021, la base de vigilancia.** La curva de ese año de la gaceta suma 10.639 casos; la base, 20.680, y la OPS, 20.689. Faltan casos en 14 provincias.

## Reglas

- **Semana epidemiológica.** Va de domingo a sábado, y la primera del año es la que tiene al menos cuatro días en enero.
- **La semana 53 de 2021.** El Ministerio la anota, aunque ese año tuvo 52: son el 1 y el 2 de enero. Queda guardada, y no entra en las gráficas ni en el cálculo.
- **Lo normal.** Canal endémico: los cinco años anteriores, cada semana con sus dos vecinas. Son 15 valores; la franja va del percentil 25 al 75 y el centro es la mediana.
- **Cuántas veces lo normal.** Promedio de las cuatro últimas semanas entre la mediana. No se calcula si lo normal es menos de un caso, porque dividir para casi cero infla.
- **Atraso.** Se comparan gacetas seguidas de los últimos seis meses: cuánto dicen de la misma semana, sumando las provincias. Hacen falta cuatro pares; con menos no se corrige nada. Solo cambia lo que entra al cálculo: la página muestra lo que dijo el Ministerio.
- **Pronóstico.** Existe si la distancia le gana a la regla simple con 95 % de confianza en el examen largo, si no pierde en el de campo, y si la provincia tiene ventaja sumando las seis distancias.

## Lo que lee la página

`brote.json` se arma en [publish.jl](../engine/src/publish.jl) y su forma está en [types.ts](../web/src/data/types.ts).

| Campo | Contenido |
|---|---|
| `checkedAt`, `problem` | Cuándo se buscó gaceta y qué falló, si algo falló |
| `bulletin` | Semana, corte, casos, muertes y dirección de la última gaceta |
| `country` | Serie del país, lo normal y la historia desde 2014 |
| `provinces` | 24 provincias: total del año y, en 22, serie semanal, lo normal, situación, ventaja del cálculo y pronóstico |
| `exam`, `field`, `delay` | Los dos exámenes y cuánto le falta a cada semana reciente |
| `contrast`, `late` | La comparación con la base y cuánto creció después cada gaceta |

## Lo que queda en el teléfono

En `localStorage`, y en ningún otro lugar:

| Clave | Contenido |
|---|---|
| `brote.fiebre` | Primer día de fiebre, edad por grupos, condiciones, revisiones y cuándo la vio un médico |
| `brote.ronda` | Qué sitios se revisaron cada semana |
| `brote.provincia` | La última provincia elegida |
