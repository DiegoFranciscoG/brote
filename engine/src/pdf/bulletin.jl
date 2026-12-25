# Una gaceta completa: qué semana cubre, la tabla por provincia, las curvas, y las cuentas que
# tienen que cuadrar para creerle a la lectura.

"Lo que dice la tabla de una provincia en lo que va del año."
struct ProvinceTotal
    code::String
    cases::Int
    "Dengue con signos de alarma y dengue grave: los casos que necesitan hospital."
    warning::Int
    severe::Int
    "Casos por cada 100 mil habitantes, como los publica el Ministerio."
    rate::Float64
end

struct Bulletin
    week::EpiWeek
    cutoff::Union{Date,Nothing}
    "Casos del año en curso por provincia, de la tabla."
    totals::Vector{ProvinceTotal}
    "Casos por año en todo el país, de la tabla histórica."
    yearly::Dict{Int,Int}
    "Muertes por dengue confirmadas en el año en curso."
    deaths::Union{Int,Nothing}
    national::Chart
    "Curvas por código de provincia. Las provincias casi sin casos no traen gráfica."
    provinces::Dict{String,Chart}
end

struct BulletinError <: Exception
    message::String
end
Base.showerror(io::IO, e::BulletinError) = print(io, "gaceta no válida: ", e.message)

decimal(text) = parse(Float64, replace(text, "." => "", "," => "."))
is_decimal(text) = occursin(r"^\d{1,3}(\.\d{3})*,\d+$", text)
is_integer(text) = occursin(r"^(\d{1,3}(\.\d{3})+|\d+)$", text)
whole(text) = parse(Int, replace(text, "." => ""))

line_text(line) = join((w.text for w in line), ' ')

"Semana y fecha de corte, del encabezado."
function read_heading(pages)
    for page in pages, line in text_lines(page.words)
        text = line_text(line)
        m = match(r"\(SE\)\s*(\d{1,2})", text)
        m === nothing && continue
        # El año y el corte están en el mismo renglón o en el siguiente.
        all_text = join(line_text.(text_lines(page.words)), '\n')
        year = match(r"Ecuador a[ñn]o\s+(20\d{2})", all_text)
        year === nothing && continue
        cut = match(r"corte\s+(\d{1,2})/(\d{1,2})/(20\d{2})", all_text)
        date = cut === nothing ? nothing : tryparse(Date, "$(cut[3])-$(lpad(cut[2],2,'0'))-$(lpad(cut[1],2,'0'))")
        return EpiWeek(parse(Int, year[1]), parse(Int, m[1])), date
    end
    throw(BulletinError("no encontré la semana epidemiológica en el encabezado"))
end

"""
Tabla por provincia. Cada número se busca por su columna y su renglón, porque las casillas vacías no
dejan rastro y a la derecha hay un mapa con más números a la misma altura.
"""
function read_totals(pages)
    for page in pages, header in text_lines(page.words)
        plain(first(header).text) == "PROVINCIA" || continue
        columns = [w for w in header if plain(w.text) in ("DCSA", "DG", "DSSA", "TOTAL")]
        counts = case_columns([plain(w.text) for w in columns])
        counts === nothing && continue
        totals = ProvinceTotal[]
        for (code, y) in table_rows(page, header)
            cell(column) = column_text(page, column, y)
            added(kind) = sum(whole(something(cell(columns[k]), "0")) for k in get(counts, kind, Int[]); init = 0)
            rate, cases = cell(columns[end-1]), cell(columns[end])
            (rate === nothing || cases === nothing) && continue
            push!(totals, ProvinceTotal(code, whole(cases), added("DCSA"), added("DG"), decimal(rate)))
        end
        length(totals) == length(PROVINCES) && return sort!(totals; by = t -> t.code)
    end
    throw(BulletinError("no encontré la tabla con las 24 provincias"))
end

"""
Dónde están los casos de cada clase, o `nothing` si no es la tabla de casos. Hay dos bloques, lo que va del
año y la última semana, y cada uno trae las tasas y después los casos. Una clase sin casos no tiene columna:
la semana que nadie tuvo dengue grave, su bloque no trae DG.
"""
function case_columns(names)
    length(names) >= 4 && names[end-1:end] == ["TOTAL", "TOTAL"] || return nothing
    kinds = names[1:end-2]
    found = Dict{String,Vector{Int}}[]
    for first_size in 1:3, week_size in 0:3
        2first_size + 2week_size == length(kinds) || continue
        year, week = kinds[1:first_size], kinds[2first_size+1:2first_size+week_size]
        # Los nombres van siempre en este orden, que es también el alfabético. Sin DSSA es la tabla de muertes.
        kinds == [year; year; week; week] && "DSSA" in year && allunique(year) && allunique(week) &&
            issorted(year) && issorted(week) || continue
        at = Dict(name => [first_size + k] for (k, name) in enumerate(year))
        foreach(((k, name),) -> push!(get!(at, name, Int[]), 2first_size + week_size + k), enumerate(week))
        push!(found, at)
    end
    return length(found) == 1 ? only(found) : nothing
end

"Código de cada provincia escrita bajo el encabezado, con la altura de su renglón."
function table_rows(page, header)
    left, top = first(header).x0, center(first(header)).y
    column = filter(w -> left - 6 <= w.x0 <= left + 60 && 0 < center(w).y - top < 600, page.words)
    rows = Tuple{String,Float64}[]
    for line in text_lines(column)
        found = find_province(line_text(line))
        found === nothing || any(r -> r[1] == found.code, rows) || push!(rows, (found.code, center(first(line)).y))
    end
    return rows
end

"Número que está debajo de un encabezado, en el renglón `y`."
function column_text(page, column, y)
    cells = [w for w in page.words if abs(center(w).y - y) < 5 && abs(center(w).x - center(column).x) < 14 &&
             (is_integer(w.text) || is_decimal(w.text))]
    return isempty(cells) ? nothing : argmin(w -> abs(center(w).x - center(column).x), cells).text
end

"Casos por año de la tabla histórica: un renglón de años y, debajo, el del dengue."
function read_yearly(pages)
    for page in pages, line in text_lines(page.words)
        years = [w for w in line if occursin(r"^20\d{2}$", w.text)]
        length(years) >= 5 && length(years) == length(line) || continue
        top = center(first(years)).y
        label = [w for w in page.words if plain(w.text) == "DENGUE" && 0 < center(w).y - top < 30 && w.x1 < first(years).x0]
        isempty(label) && continue
        row = center(argmin(w -> w.y0, label)).y
        yearly = Dict{Int,Int}()
        for year in years
            cells = [w for w in page.words if is_integer(w.text) && abs(center(w).x - center(year).x) < 20 && abs(center(w).y - row) < 5]
            isempty(cells) || (yearly[parse(Int, year.text)] = whole(first(cells).text))
        end
        length(yearly) == length(years) && return yearly
    end
    throw(BulletinError("no encontré la tabla histórica"))
end

"Muertes del año: el renglón de los recuadros, con casos, tasa, muertes, mortalidad y letalidad."
function read_deaths(pages, cases)
    for page in pages, line in text_lines(page.words; tolerance = 6)
        texts = [w.text for w in line]
        i = findfirst(t -> is_integer(t) && whole(t) == cases, texts)
        (i === nothing || i + 3 > length(texts)) && continue
        is_decimal(texts[i+1]) && is_integer(texts[i+2]) && is_decimal(texts[i+3]) && return whole(texts[i+2])
    end
    return nothing
end

"""
Completa con ceros las últimas semanas del año en curso. Una provincia sin casos en ellas no tiene ahí
ningún dibujo; que no falte nada lo prueba después la suma contra la tabla.
"""
function pad(chart::Chart, week::EpiWeek)
    curve = get!(chart.years, week.year, Int[])
    append!(curve, zeros(Int, max(0, week.week - length(curve))))
    return chart
end

"""
Lee una gaceta. No comprueba nada: para eso está [`verify`](@ref). `known(código, año, semana)` son los casos
que ya se sabían, para los ejes que no dicen qué semana se saltan.
"""
function read_bulletin(path::AbstractString; known = (_, _, _) -> nothing)
    pages = read_pages(path)
    week, cutoff = read_heading(pages)
    totals = read_totals(pages)
    yearly = read_yearly(pages)
    charts, failures = read_charts(pages; known)
    national = nothing
    provinces = Dict{String,Chart}()
    for chart in charts
        code = chart_code(chart.title)
        if code == COUNTRY
            national === nothing && (national = chart)
        else
            provinces[code] = pad(chart, week)
        end
    end
    isempty(failures) || throw(BulletinError(join(("$(f.title): $(f.reason)" for f in failures), "; ")))
    national === nothing && throw(BulletinError("no encontré la curva del país"))
    deaths = read_deaths(pages, get(yearly, week.year, -1))
    return Bulletin(week, cutoff, totals, yearly, deaths, national, provinces)
end

"Una cuenta que tiene que cuadrar, con lo que se esperaba y lo que salió."
struct Check
    name::String
    ok::Bool
    detail::String
end

"""
Las cuentas que prueban la lectura. La gaceta dice lo mismo de varias maneras —tabla histórica, tabla
por provincia, curva del país y curvas provinciales— y todas tienen que dar igual, caso por caso.
"""
function verify(b::Bulletin)
    checks = Check[]
    add(name, ok, detail) = push!(checks, Check(name, ok, detail))
    current = b.week.year
    totals = Dict(t.code => t for t in b.totals)

    add("la curva del país llega a la semana de la gaceta", length(b.national.years[current]) == b.week.week,
        "curva hasta la semana $(length(b.national.years[current])), gaceta $(b.week.week)")

    for (year, curve) in sort(collect(b.national.years))
        expected = get(b.yearly, year, nothing)
        expected === nothing && continue
        add("país $year: la curva suma lo que dice la tabla", sum(curve) == expected, "$(sum(curve)) y $expected")
    end

    table_sum = sum(t.cases for t in b.totals)
    add("la tabla por provincia suma el total del país", table_sum == get(b.yearly, current, -1),
        "$table_sum y $(get(b.yearly, current, -1))")

    for (code, chart) in sort(collect(b.provinces); by = first)
        drawn = sum(chart.years[current])
        add("$(province(code).name): la curva suma lo que dice la tabla", drawn == totals[code].cases,
            "$drawn y $(totals[code].cases)")
    end

    missing_codes = [p.code for p in PROVINCES if !haskey(b.provinces, p.code)]
    without_chart = sum(totals[c].cases for c in missing_codes; init = 0)
    rest = remainder(b)
    for (year, curve) in sort(collect(rest))
        add("$year: ninguna semana de las provincias pasa del país", all(>=(0), curve), "mínimo $(minimum(curve))")
    end
    names = join((province(c).name for c in missing_codes), " y ")
    add("lo que falta es lo de las provincias sin gráfica ($names)", sum(rest[current]) == without_chart,
        "$(sum(rest[current])) y $without_chart")

    worst = maximum(c.residual for c in values(b.provinces))
    add("todos los puntos caen en números enteros", max(worst, b.national.residual) < 0.2,
        "el más lejano está a $(round(max(worst, b.national.residual); digits = 3))")
    matched = sum(c.labels_matched for c in values(b.provinces))
    printed = sum(c.labels_total for c in values(b.provinces))
    add("las etiquetas impresas coinciden con su punto", matched >= 0.97printed, "$matched de $printed")
    return checks
end

"Casos del país que no están en ninguna curva provincial, por año y semana."
function remainder(b::Bulletin)
    rest = Dict{Int,YearCurve}()
    for (year, curve) in b.national.years
        left = copy(curve)
        for chart in values(b.provinces)
            weeks = get(chart.years, year, Int[])
            for w in eachindex(weeks)
                # Una curva provincial no puede tener semanas que la del país no tiene.
                w <= length(left) ? (left[w] -= weeks[w]) : weeks[w] == 0 || push!(left, -weeks[w])
            end
        end
        rest[year] = left
    end
    return rest
end
