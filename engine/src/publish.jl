# Lo que lee la página y lo que cualquiera se puede llevar: un JSON con todo, los datos en CSV y
# Parquet, y un calendario por provincia.

"Escribe JSON. Solo lo que hace falta aquí: números, textos, listas y objetos."
function write_json(io::IO, value)
    if value === nothing || value === missing
        print(io, "null")
    elseif value isa Bool || value isa Integer
        print(io, value)
    elseif value isa Real
        isfinite(value) ? print(io, round(value; digits = 4)) : print(io, "null")
    elseif value isa Union{Date,DateTime}
        print(io, '"', value, value isa DateTime ? "Z" : "", '"')
    elseif value isa AbstractString
        print(io, '"')
        for c in value
            c == '"' ? print(io, "\\\"") : c == '\\' ? print(io, "\\\\") : c == '\n' ? print(io, "\\n") :
            c < ' ' ? print(io, "\\u", string(UInt32(c); base = 16, pad = 4)) : print(io, c)
        end
        print(io, '"')
    elseif value isa Union{NamedTuple,AbstractDict}
        print(io, '{')
        for (k, (key, item)) in enumerate(value isa NamedTuple ? pairs(value) : sort!(collect(value); by = first))
            k > 1 && print(io, ',')
            write_json(io, string(key))
            print(io, ':')
            write_json(io, item)
        end
        print(io, '}')
    else
        print(io, '[')
        for (k, item) in enumerate(value)
            k > 1 && print(io, ',')
            write_json(io, item)
        end
        print(io, ']')
    end
end

slug(name) = lowercase(replace(plain(name), ' ' => '-'))

"""
Casos por año y semana de un código. La semana 53 que el Ministerio anota en un año de 52 son sus
primeros días de enero: queda en los datos abiertos, pero en una gráfica caería al final del año.
"""
function weekly_of(connection, code)
    years = Dict{Int,Vector{Int}}()
    for row in rows(connection, "SELECT year, week, cases FROM case_week WHERE code = ? ORDER BY year, week", (code,))
        row.week <= weeks_in_year(row.year) && push!(get!(years, row.year, Int[]), row.cases)
    end
    return years
end

"Lo normal de cada semana, por código y año: el de la última gaceta y el siguiente."
function normal_ranges(connection)
    result = Dict{String,Dict{Int,Any}}()
    for row in rows(connection, "SELECT code, year, low, middle, high FROM normal_range ORDER BY code, year, week")
        years = get!(() -> Dict{Int,Any}(), result, row.code)
        range = get!(() -> (low = Float64[], middle = Float64[], high = Float64[]), years, row.year)
        push!(range.low, row.low)
        push!(range.middle, row.middle)
        push!(range.high, row.high)
    end
    return result
end

"""
Cómo está una provincia frente a lo normal, con sus cuatro últimas semanas. `times` es cuántas veces
lo normal; no se calcula si en estas fechas casi nunca hay casos, porque dividir para casi cero infla.
"""
function situation(weekly, normal, w::EpiWeek)
    recent = [w - k for k in 0:3]
    cases = sum(weekly[r.year][r.week] for r in recent) / 4
    expected(part) = sum(getproperty(normal[r.year], part)[r.week] for r in recent) / 4
    middle, high, low = expected(:middle), expected(:high), expected(:low)
    state = cases < 1 ? "casi-nada" : cases > high ? "alto" : cases < low ? "bajo" : "normal"
    return (; cases, normal = middle, low, high, state, times = middle >= 1 ? cases / middle : nothing)
end

const FORECAST_COLUMNS = "year, week, low90, low50, central, high50, high90"

function forecast_of(connection, code, made::EpiWeek)
    query = "SELECT $FORECAST_COLUMNS FROM forecast WHERE code = ? AND made_year = ? AND made_week = ? ORDER BY year, week"
    return [(; row.year, row.week, starts = first_day(EpiWeek(row.year, row.week)), row.low90, row.low50, row.central, row.high50, row.high90)
            for row in rows(connection, query, (code, made.year, made.week))]
end

"Todo lo que necesita la página, listo para escribir."
function snapshot(connection; checked_at, problem = nothing)
    made = latest_bulletin(connection)
    made === nothing && throw(ArgumentError("todavía no hay ninguna gaceta leída"))
    bulletin = only(collect(rows(connection, "SELECT * FROM bulletin WHERE year = ? AND week = ?", (made.year, made.week))))
    normals = normal_ranges(connection)
    gains = Dict(row.code => row.gain for row in
                 rows(connection, "SELECT code, gain FROM exam_province WHERE made_year = ? AND made_week = ?", (made.year, made.week)))
    normal_country = normals[COUNTRY]
    weekly_country = weekly_of(connection, COUNTRY)
    provinces = map(collect(rows(connection, """
            SELECT p.code, p.name, p.region, t.cases, t.warning, t.severe, t.rate::DOUBLE AS rate
            FROM province p JOIN province_total t USING (code)
            WHERE t.year = ? AND t.week = ? ORDER BY p.code""", (made.year, made.week)))) do row
        weekly = weekly_of(connection, row.code)
        base = (; row.code, row.name, slug = slug(row.name), row.region, row.cases, row.warning, row.severe, row.rate)
        # Carchi y Tungurahua no traen curva en la gaceta: solo se conoce su total del año.
        isempty(weekly) && return (; base..., weekly = nothing, normal = nothing, now = nothing, gain = nothing, forecast = [])
        normal = normals[row.code]
        return (; base..., weekly, normal, now = situation(weekly, normal, made), gain = get(gains, row.code, nothing),
            forecast = forecast_of(connection, row.code, made))
    end
    return (
        checkedAt = checked_at,
        problem = problem,
        bulletin = (; bulletin.year, bulletin.week, starts = first_day(made), ends = last_day(made), bulletin.cutoff,
            bulletin.cases, bulletin.deaths, checks = bulletin.checks_passed, bulletin.url),
        country = (weekly = weekly_country, normal = normal_country, now = situation(weekly_country, normal_country, made),
            history = [(row.starts, row.cases) for row in
                       rows(connection, "SELECT starts, cases FROM national_history WHERE starts < DATE '2021-01-03' ORDER BY starts")]),
        provinces = provinces,
        exam = [NamedTuple(row) for row in rows(connection, """
            SELECT horizon, predictions, score, simple_score AS simpleScore, simple_name AS simpleName, gain,
                   gain_low AS gainLow, gain_high AS gainHigh, inside50, inside90
            FROM exam WHERE made_year = ? AND made_week = ? ORDER BY horizon""", (made.year, made.week))],
        field = [NamedTuple(row) for row in rows(connection, """
            SELECT horizon, bulletins, predictions, 1 - score / simple_score AS gain, inside50, inside90
            FROM field_exam WHERE made_year = ? AND made_week = ? ORDER BY horizon""", (made.year, made.week))],
        delay = [row.factor for row in rows(connection, """
            SELECT factor FROM delay WHERE made_year = ? AND made_week = ? ORDER BY weeks_ago""", (made.year, made.week))],
        contrast = NamedTuple(only(collect(rows(connection, """
            SELECT coalesce(sum(compared), 0)::INTEGER AS compared, coalesce(sum(equal), 0)::INTEGER AS equal FROM reading_check""")))),
        late = [NamedTuple(row) for row in rows(connection, "SELECT year, week, said, now FROM late_reports")],
    )
end

const MONTHS = ("ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic")
spanish_day(d::Date) = "$(day(d)) $(MONTHS[month(d)])"

"Texto de calendario: líneas de 75 bytes como mucho y signos escapados, como pide el RFC 5545."
function ics_line(name, text)
    clean = replace(text, "\\" => "\\\\", ";" => "\\;", "," => "\\,", "\n" => "\\n")
    out, width = IOBuffer(), 0
    for c in "$name:$clean"
        if width + ncodeunits(c) > 73
            print(out, "\r\n ")
            width = 1
        end
        print(out, c)
        width += ncodeunits(c)
    end
    return String(take!(out)) * "\r\n"
end

"""
Calendario de una provincia para suscribirse: un aviso cada sábado para la ronda de la casa, con lo que
se espera esa semana donde hay pronóstico. El teléfono lo vuelve a leer solo, así que cada gaceta nueva cambia los avisos.
"""
function calendar_feed(p, stamp::DateTime; site)
    io = IOBuffer()
    println_crlf(text) = print(io, text, "\r\n")
    foreach(println_crlf, ("BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//brote//dengue por provincia//ES", "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH", "REFRESH-INTERVAL;VALUE=DURATION:P1D", "X-PUBLISHED-TTL:P1D"))
    print(io, ics_line("X-WR-CALNAME", "Dengue en $(p.name)"))
    list = "La lista de tu casa: $(site)#/ronda"
    function event(id, saturday, description; repeats = false)
        println_crlf("BEGIN:VEVENT")
        println_crlf("UID:$(p.slug)-$id@brote")
        println_crlf("DTSTAMP:$(Dates.format(stamp, "yyyymmddTHHMMSS"))Z")
        println_crlf("DTSTART;VALUE=DATE:$(Dates.format(saturday, "yyyymmdd"))")
        println_crlf("DTEND;VALUE=DATE:$(Dates.format(saturday + Day(1), "yyyymmdd"))")
        repeats && println_crlf("RRULE:FREQ=WEEKLY;BYDAY=SA")
        println_crlf("TRANSP:TRANSPARENT")
        print(io, ics_line("SUMMARY", "Ronda de la casa: vaciar lo que guarda agua"))
        print(io, ics_line("DESCRIPTION", description))
        println_crlf("END:VEVENT")
    end
    for f in p.forecast
        saturday = f.starts + Day(6)
        event("$(f.year)-$(f.week)", saturday, "En $(p.name), del $(spanish_day(f.starts)) al $(spanish_day(saturday)), " *
            "brote calcula entre $(f.low50) y $(f.high50) casos de dengue. Es un cálculo, no un conteo del Ministerio.\n$list")
    end
    # Sin pronóstico queda lo que sirve igual: el aviso de cada sábado.
    isempty(p.forecast) && event("ronda", tonext(d -> dayofweek(d) == Saturday, Date(stamp); same = true), list; repeats = true)
    println_crlf("END:VCALENDAR")
    return String(take!(io))
end

"Escribe en `target` todo lo que se publica."
function publish(connection, target; checked_at = now(UTC), problem = nothing, site = "https://diegofranciscog.github.io/brote/")
    mkpath(joinpath(target, "calendario"))
    data = snapshot(connection; checked_at = trunc(checked_at, Second), problem)
    open(io -> write_json(io, data), joinpath(target, "brote.json"), "w")
    open_data = """
        SELECT w.code AS codigo, coalesce(p.name, 'Ecuador') AS provincia, w.year AS anio, w.week AS semana, w.cases AS casos, w.source AS fuente
        FROM ordered_case w LEFT JOIN province p USING (code) ORDER BY codigo, anio, semana"""
    file(name) = escape(joinpath(target, name))
    DBInterface.execute(connection, "COPY ($open_data) TO '$(file("dengue-ecuador-semanal.csv"))' (HEADER)")
    DBInterface.execute(connection, "COPY ($open_data) TO '$(file("dengue-ecuador-semanal.parquet"))' (FORMAT PARQUET, COMPRESSION ZSTD)")
    for p in data.provinces
        write(joinpath(target, "calendario", "$(p.slug).ics"), calendar_feed(p, trunc(checked_at, Second); site))
    end
    return data
end
