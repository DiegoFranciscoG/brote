-- Los casos que se usan. En 2021 la gaceta dibuja 10.639 y la OPS registra 20.689: a la curva de 14
-- provincias le faltan casos. Ese año sale de la base de vigilancia y los demás, que coinciden, de la gaceta.
CREATE VIEW case_week AS
SELECT w.code, w.year, w.week,
       coalesce(r.cases, w.cases)                              AS cases,
       CASE WHEN r.cases IS NULL THEN 'gaceta' ELSE 'base' END AS source
FROM weekly_case w
LEFT JOIN registry_case r ON r.code = w.code AND r.year = w.year AND r.week = w.week AND r.year = 2021;

-- La lectura de los trazos contra la base de vigilancia, en los años que ya estaban cerrados en las dos.
CREATE VIEW reading_check AS
SELECT w.year, count(*) AS compared, count(*) FILTER (w.cases = r.cases) AS equal
FROM weekly_case w
JOIN registry_case r USING (code, year, week)
WHERE w.code <> '00' AND w.year BETWEEN 2022 AND 2024
GROUP BY w.year
ORDER BY w.year;

-- Las semanas de calendario, sin las 53 que el Ministerio anota en años de 52 semanas.
CREATE VIEW calendar_week AS
SELECT DISTINCT w.year, w.week
FROM weekly_case w
WHERE w.code = '00'
  AND (w.week <= 52 OR EXISTS (
        SELECT 1 FROM long_year l WHERE l.year = w.year));

-- Todas las semanas de cada provincia numeradas en orden, para poder restarlas.
CREATE VIEW ordered_case AS
SELECT w.code, w.year, w.week, w.cases, w.source,
       row_number() OVER (PARTITION BY w.code ORDER BY w.year, w.week) AS position
FROM case_week w
JOIN calendar_week USING (year, week);

-- Lo normal para cada semana del año: canal endémico con los cinco años anteriores (Bortman, 1999).
-- Cada semana se compara consigo misma y con sus dos vecinas, 15 valores en total.
CREATE VIEW normal_range AS
WITH past AS (
    SELECT code, year, week, cases FROM ordered_case
),
target AS (
    SELECT DISTINCT p.code, y.year, k.week
    FROM past p
    CROSS JOIN (SELECT max(year) AS year FROM past UNION SELECT max(year) + 1 FROM past) y
    CROSS JOIN range(1, 54) k(week)
)
SELECT t.code, t.year, t.week,
       quantile_cont(p.cases, 0.25) AS low,
       quantile_cont(p.cases, 0.50) AS middle,
       quantile_cont(p.cases, 0.75) AS high,
       count(DISTINCT p.year)       AS years
FROM target t
JOIN past p ON p.code = t.code
           AND p.year BETWEEN t.year - 5 AND t.year - 1
           AND abs(p.week - t.week) <= 1
GROUP BY t.code, t.year, t.week;

-- Cuánto creció después lo que dijo cada gaceta, al comparar las mismas semanas con la última.
CREATE VIEW late_reports AS
SELECT b.year, b.week, b.cases AS said,
       sum(w.cases)::INTEGER AS now,
       sum(w.cases) FILTER (w.week = b.week)::INTEGER AS last_week_now
FROM bulletin b
JOIN weekly_case w ON w.code = '00' AND w.year = b.year AND w.week <= b.week
GROUP BY ALL
ORDER BY b.year, b.week;
