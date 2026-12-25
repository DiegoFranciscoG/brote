# La base abierta. Los CSV de `data/` son lo que se versiona; DuckDB los junta, los comprueba con sus
# restricciones, hace las cuentas en SQL y exporta el Parquet.

const COUNTRY = "00"
const SQL_DIR = joinpath(@__DIR__, "..", "sql")

"Carpeta de datos del repositorio."
struct Archive
    dir::String
end
path(a::Archive, name) = joinpath(a.dir, name)

const TABLE_FILES = ["bulletin", "weekly_case", "registry_case", "revision", "province_total", "national_history", "forecast", "exam", "exam_province",
    "delay", "field_exam"]

rows(connection, query, args = ()) = DBInterface.execute(connection, query, args)

"Ejecuta un archivo de SQL, sentencia por sentencia."
function run_script(connection, file)
    text = replace(read(file, String), r"--[^\n]*" => "")
    for statement in split(text, ';')
        isempty(strip(statement)) || DBInterface.execute(connection, statement)
    end
end

"Abre una base en memoria con todo lo que hay en los CSV."
function open_store(a::Archive)
    connection = DBInterface.connect(DuckDB.DB, ":memory:")
    run_script(connection, joinpath(SQL_DIR, "001_tables.sql"))
    DBInterface.execute(connection, "CREATE TABLE long_year (year INTEGER PRIMARY KEY)")
    for year in 2010:2060
        weeks_in_year(year) == 53 && DBInterface.execute(connection, "INSERT INTO long_year VALUES (?)", (year,))
    end
    for p in PROVINCES
        DBInterface.execute(connection, "INSERT INTO province VALUES (?, ?, ?)", (p.code, p.name, p.region))
    end
    for table in TABLE_FILES
        file = path(a, "$table.csv")
        isfile(file) || continue
        DBInterface.execute(connection, "COPY $table FROM '$(escape(file))' (HEADER, NULLSTR '')")
    end
    run_script(connection, joinpath(SQL_DIR, "002_views.sql"))
    return connection
end

escape(text) = replace(text, "'" => "''")

const ORDER = Dict(
    "bulletin" => "year, week",
    "weekly_case" => "code, year, week",
    "registry_case" => "code, year, week",
    "revision" => "bulletin_year, bulletin_week, code, year, week",
    "province_total" => "year, week, code",
    "national_history" => "starts",
    "forecast" => "made_year, made_week, code, year, week",
    "exam" => "made_year, made_week, horizon",
    "exam_province" => "made_year, made_week, code",
    "delay" => "made_year, made_week, weeks_ago",
    "field_exam" => "made_year, made_week, horizon",
)

"Vuelve a escribir los CSV, siempre en el mismo orden para que los cambios se vean en el historial."
function save_store(connection, a::Archive)
    mkpath(a.dir)
    for table in TABLE_FILES
        file = escape(path(a, "$table.csv"))
        DBInterface.execute(connection, "COPY (SELECT * FROM $table ORDER BY $(ORDER[table])) TO '$file' (HEADER, NULLSTR '')")
    end
end

"Semana de la última gaceta leída por completo, o `nothing` si no hay."
function latest_bulletin(connection)
    for row in rows(connection, "SELECT year, week FROM bulletin WHERE sha256 IS NOT NULL ORDER BY year DESC, week DESC LIMIT 1")
        return EpiWeek(row.year, row.week)
    end
    return nothing
end

"¿Ya se leyó la gaceta de esta semana?"
has_bulletin(connection, w::EpiWeek) =
    !isempty(collect(rows(connection, "SELECT 1 FROM bulletin WHERE sha256 IS NOT NULL AND year = ? AND week = ?", (w.year, w.week))))

"Casos guardados de una provincia en una semana, o `nothing` si no hay."
function known_cases(connection)
    cases = Dict((r.code, r.year, r.week) => Int(r.cases) for r in rows(connection, "SELECT code, year, week, cases FROM weekly_case"))
    return (code, year, week) -> get(cases, (code, year, week), nothing)
end

struct UnverifiedBulletin <: Exception
    week::EpiWeek
    failed::Vector{Check}
end
function Base.showerror(io::IO, e::UnverifiedBulletin)
    print(io, "la gaceta ", e.week, " no cuadra y no se guardó:")
    foreach(c -> print(io, "\n  - ", c.name, " (", c.detail, ")"), e.failed)
end

"""
Guarda una gaceta leída. Si una sola cuenta no cuadra, no guarda nada: es mejor quedarse con la
semana pasada que publicar un número mal leído.
"""
function record!(connection, b::Bulletin; url, sha256)
    checks = verify(b)
    failed = filter(c -> !c.ok, checks)
    isempty(failed) || throw(UnverifiedBulletin(b.week, failed))
    newest = latest_bulletin(connection)
    y, w = b.week.year, b.week.week

    DBInterface.execute(connection, "BEGIN")
    try
        stage!(connection, "incoming", "code VARCHAR, year INTEGER, week INTEGER, cases INTEGER",
            ((code, year, week, n) for (code, chart) in [(COUNTRY, b.national); collect(b.provinces)]
             for (year, cases) in chart.years for (week, n) in enumerate(cases)))
        # Las últimas semanas se guardan siempre, cambien o no: con ellas se mide el atraso.
        fresh = b.week - DELAYS
        # Una gaceta vieja que se lee después sirve para saber qué dijo de su año, no para pisar lo nuevo.
        late = newest !== nothing && b.week < newest
        late && DBInterface.execute(connection, "DELETE FROM incoming WHERE year < ? AND (year, week) < (?, ?)", (y, fresh.year, fresh.week))
        DBInterface.execute(connection, """
            INSERT OR REPLACE INTO revision
            SELECT ?, ?, i.* FROM incoming i
            LEFT JOIN weekly_case w USING (code, year, week)
            WHERE w.cases IS DISTINCT FROM i.cases OR (i.year, i.week) >= (?, ?)""", (y, w, fresh.year, fresh.week))
        late || DBInterface.execute(connection, "INSERT OR REPLACE INTO weekly_case SELECT * FROM incoming")
        stage!(connection, "incoming_total",
            "code VARCHAR, cases INTEGER, warning INTEGER, severe INTEGER, rate DOUBLE",
            ((t.code, t.cases, t.warning, t.severe, t.rate) for t in b.totals))
        DBInterface.execute(connection, """
            INSERT OR REPLACE INTO province_total
            SELECT code, ?, ?, cases, warning, severe, rate FROM incoming_total""", (y, w))
        DBInterface.execute(connection, "INSERT OR REPLACE INTO bulletin VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (y, w, something(b.cutoff, missing), b.yearly[y], something(b.deaths, missing), length(checks), length(checks), url, sha256))
        DBInterface.execute(connection, "COMMIT")
    catch
        DBInterface.execute(connection, "ROLLBACK")
        rethrow()
    end
    return checks
end

"""
Guarda la base de vigilancia que publicó OBSALUD, sumada por provincia y semana. Una semana sin registros
es una semana sin casos, y el país suma también lo que no tiene provincia.
"""
function import_registry!(connection, file)
    DBInterface.execute(connection, "DELETE FROM registry_case")
    DBInterface.execute(connection, """
        INSERT INTO registry_case
        WITH raw AS (
            SELECT trim("Cod_Provincia", '''') AS code, "Año"::INTEGER AS year, "Semana"::INTEGER AS week,
                   "Total_casos"::INTEGER AS cases
            FROM read_csv('$(escape(file))', header = true, all_varchar = true)
        ),
        place AS (SELECT code FROM province UNION ALL SELECT '$COUNTRY')
        SELECT p.code, w.year, w.week, coalesce(sum(r.cases), 0)
        FROM place p
        CROSS JOIN (SELECT DISTINCT year, week FROM raw) w
        LEFT JOIN raw r ON r.year = w.year AND r.week = w.week AND (r.code = p.code OR p.code = '$COUNTRY')
        GROUP BY ALL""")
    return [NamedTuple(row) for row in rows(connection, "SELECT * FROM reading_check")]
end

"Carga filas de golpe en una tabla temporal. Insertarlas una por una tarda minutos."
function stage!(connection, table, columns, records)
    DBInterface.execute(connection, "CREATE OR REPLACE TEMP TABLE $table ($columns)")
    appender = DuckDB.Appender(connection, table)
    for record in records
        foreach(value -> DuckDB.append(appender, value), record)
        DuckDB.end_row(appender)
    end
    DuckDB.close(appender)
end

function first_value(connection, query, args = ())
    for row in rows(connection, query, args)
        return first(values(row))
    end
    return nothing
end

"Serie semanal de las provincias que tienen curva, como la necesita el cálculo."
function load_series(connection)
    curves = Dict{String,Dict{Int,Vector{Int}}}()
    for row in rows(connection, "SELECT code, year, week, cases FROM case_week WHERE code <> '$COUNTRY' ORDER BY code, year, week")
        weeks = get!(get!(curves, row.code, Dict{Int,Vector{Int}}()), row.year, Int[])
        push!(weeks, row.cases)
    end
    return CaseSeries(curves)
end

"Lo que dijo cada gaceta guardada de sus últimas semanas, con las provincias en el orden de `codes`."
function load_reports(connection, codes)
    place = Dict(code => i for (i, code) in enumerate(codes))
    reports = Dict{EpiWeek,Report}()
    for row in rows(connection, "SELECT * FROM revision WHERE code <> '$COUNTRY'")
        row.week <= weeks_in_year(row.year) && haskey(place, row.code) || continue
        made = EpiWeek(row.bulletin_year, row.bulletin_week)
        ago = made - EpiWeek(row.year, row.week)
        0 <= ago <= DELAYS || continue
        report = get!(() -> Report(made, fill(-1, length(codes), DELAYS + 1)), reports, made)
        report.recent[place[row.code], ago+1] = row.cases
    end
    return sort!(collect(values(reports)); by = r -> r.week)
end

"""
Examina el cálculo con todo lo que hay hasta ahora y guarda el pronóstico de las distancias y las
provincias que pasaron. Donde no le gana a la regla simple no se guarda, y la página lo dice.

Son dos exámenes. El largo usa los números ya corregidos, desde 2023. El de campo usa lo que decía cada
gaceta el día que salió, y también hay que pasarlo.
"""
function forecast!(connection)
    series = load_series(connection)
    made = last_week(series)
    reports = load_reports(connection, series.codes)
    share = missing_share(reports, made)
    field = judge(field_exam(series, reports); rival = "promedio")
    graded = exam(series)
    verdicts = judge(graded)
    by_province = judge_provinces(graded, verdicts)
    for table in ("exam", "exam_province", "forecast", "delay", "field_exam")
        DBInterface.execute(connection, "DELETE FROM $table WHERE made_year = ? AND made_week = ?", (made.year, made.week))
    end
    for v in verdicts
        DBInterface.execute(connection, "INSERT INTO exam VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (made.year, made.week, v.horizon, v.predictions, round(v.score; digits = 4), round(v.simple_score; digits = 4),
                v.simple_name, round(v.gain; digits = 4), round(v.gain_low; digits = 4), round(v.gain_high; digits = 4),
                round(v.inside50; digits = 3), round(v.inside90; digits = 3)))
    end
    for p in by_province
        DBInterface.execute(connection, "INSERT INTO exam_province VALUES (?, ?, ?, ?, ?)",
            (made.year, made.week, series.codes[p.province], p.predictions, round(p.gain; digits = 4)))
    end
    for (k, factor) in enumerate(share)
        DBInterface.execute(connection, "INSERT INTO delay VALUES (?, ?, ?, ?)", (made.year, made.week, k - 1, round(factor; digits = 4)))
    end
    for v in field
        DBInterface.execute(connection, "INSERT INTO field_exam VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (made.year, made.week, v.horizon, v.origins, v.predictions, round(v.score; digits = 4), round(v.simple_score; digits = 4),
                round(v.inside50; digits = 3), round(v.inside90; digits = 3)))
    end
    passed = Set(p.province for p in by_province if p.gain > 0)
    panel, origin = Panel(complete(series, share)), length(series)
    profile = seasonal_profile(panel.series)
    for v in approved(verdicts, field)
        rule = fit_rule(panel, profile, origin, v.horizon)
        target = made + v.horizon
        for (i, code) in enumerate(series.codes)
            i in passed || continue
            q = predict(rule, panel, profile, i, origin)
            at(l) = round(Int, q[findfirst(x -> x ≈ l, LEVELS)])
            DBInterface.execute(connection, "INSERT INTO forecast VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (made.year, made.week, code, target.year, target.week, at(0.05), at(0.25), at(0.5), at(0.75), at(0.95)))
        end
    end
    return verdicts
end
