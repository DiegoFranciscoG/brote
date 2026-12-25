# De los trazos a los casos. La gaceta trae las curvas semanales solo como dibujo: aquí cada punto
# vuelve a ser un número, con la escala que se deduce de las etiquetas del año en curso.

"Casos por semana de un año. La posición 1 es la semana epidemiológica 1."
const YearCurve = Vector{Int}

struct Chart
    title::String
    "Año y casos por semana. Una semana sin punto dentro del año es una semana sin casos notificados."
    years::Dict{Int,YearCurve}
    "Lo más lejos que quedó un punto de un número entero. Cerca de 0 significa que la escala es correcta."
    residual::Float64
    "Cuántas etiquetas impresas coinciden con su punto, y cuántas hay."
    labels_matched::Int
    labels_total::Int
end

struct ChartError <: Exception
    title::String
    message::String
end
Base.showerror(io::IO, e::ChartError) = print(io, "gráfica «", e.title, "»: ", e.message)

struct Region
    x0::Float64
    y0::Float64
    x1::Float64
    y1::Float64
end

inside(p::Point, r::Region) = r.x0 <= p.x <= r.x1 && r.y0 <= p.y <= r.y1
integer_word(w::Word) = occursin(r"^\d{1,3}(\.\d{3})*$", w.text)
number(w::Word) = parse(Int, replace(w.text, "." => ""))

"Junta en renglones las palabras que están a la misma altura, de izquierda a derecha."
function text_lines(words; tolerance = 2.5)
    lines = Vector{Vector{Word}}()
    for w in sort(collect(words); by = w -> (center(w).y, w.x0))
        placed = false
        for line in Iterators.reverse(lines)
            if abs(center(first(line)).y - center(w).y) <= tolerance
                push!(line, w)
                placed = true
                break
            end
            center(w).y - center(first(line)).y > 4tolerance && break
        end
        placed || push!(lines, [w])
    end
    foreach(l -> sort!(l; by = w -> w.x0), lines)
    return lines
end

"""
Títulos de las gráficas de la página y la zona que ocupa cada una: desde su título hasta el
siguiente que esté debajo. Dos gráficas pueden compartir renglón.
"""
function chart_regions(page::Page)
    titles = Tuple{String,Region}[]
    for line in text_lines(page.words)
        starts = [i for i in eachindex(line) if starts_title(line, i)]
        for (k, i) in enumerate(starts)
            stop = k < length(starts) ? starts[k+1] - 1 : length(line)
            words = line[i:stop]
            text = join((w.text for w in words), ' ')
            box = title_box(page, center(words[1]))
            box === nothing && continue
            push!(titles, (text, box))
        end
    end
    regions = Tuple{String,Region}[]
    for (text, box) in titles
        below = [o.y0 for (_, o) in titles if o.y0 > box.y1 - 1 && o.x0 < box.x1 - 5 && o.x1 > box.x0 + 5]
        bottom = isempty(below) ? page.height : minimum(below)
        push!(regions, (text, Region(box.x0 - 4, box.y1, box.x1 + 4, bottom)))
    end
    return regions
end

function starts_title(line, i)
    text(k) = i + k <= length(line) ? line[i+k].text : ""
    text(0) == "Casos" && text(1) == "de" && text(2) == "dengue" && text(3) == "en" && return true
    return text(0) == "Histórico" && text(1) == "de" && text(2) == "casos" && text(4) == "dengue"
end

"El recuadro de fondo claro en el que está escrito un título."
function title_box(page::Page, at::Point)
    best = nothing
    for m in page.marks
        m isa Shape && !m.curved || continue
        m.x0 <= at.x <= m.x1 && m.y0 <= at.y <= m.y1 || continue
        8 < m.y1 - m.y0 < 40 && m.x1 - m.x0 > 150 || continue
        all(>(0xf8), m.color) && continue
        if best === nothing || m.x1 - m.x0 < best.x1 - best.x0
            best = Region(m.x0, m.y0, m.x1, m.y1)
        end
    end
    return best
end

"Año de cada color según la leyenda: un cuadro con el año escrito a su derecha."
function read_legend(marks, words)
    squares = [m for m in marks if m isa Shape && !m.curved && any(<(0xf0), m.color) &&
               5 < m.x1 - m.x0 < 16 && 5 < m.y1 - m.y0 < 16]
    legend = Dict{Int,Color}()
    for w in words
        m = match(r"^(20\d{2})", w.text)
        m === nothing && continue
        near = [s for s in squares if abs(center(s).y - center(w).y) < 5 && 0 <= w.x0 - s.x1 < 12]
        isempty(near) && continue
        legend[parse(Int, m[1])] = argmin(s -> w.x0 - s.x1, near).color
    end
    return legend
end

"""
Marcas del eje cuya semana no se sabe con solo mirarlo. Con una etiqueta cada dos marcas, entre la 46 y
la 49 hay una sola marca, que puede ser la 47 o la 48. `options` son todas las posibilidades.
"""
struct Gap
    slots::UnitRange{Int}
    options::Vector{Vector{Int}}
end

"""
Eje de las semanas: marcas a la misma distancia, desde la posición `start`, y la semana de cada una. No
siempre van de una en una: la que no tuvo casos en ningún año no se dibuja, y del 48 se pasa al 50.
"""
struct WeekAxis
    start::Float64
    width::Float64
    "Semana de cada marca. Vale 0 en las que están en `gaps`."
    weeks::Vector{Int}
    gaps::Vector{Gap}
    "Altura a la que está escrito."
    y::Float64
end
WeekAxis(start, width, weeks, y) = WeekAxis(start, width, weeks, Gap[], y)
slot_of(axis::WeekAxis, x) = (x - axis.start) / axis.width + 1
x_of(axis::WeekAxis, slot) = axis.start + (slot - 1) * axis.width

"""
Eje sacado de los números que lo rotulan: el primer renglón de números crecientes, repartidos a la misma
distancia, que cruza toda la gráfica. Las rayitas dicen cuántas marcas hay antes y después.
"""
function read_week_axis(words, marks, title)
    # Primero con saltos cortos, para no tomar por semana un número de casos escrito a la misma altura.
    for longest in (3, 53), line in text_lines(filter(integer_word, words); tolerance = 3.5)
        axis = Word[]
        for w in line
            (isempty(axis) || 0 < number(w) - number(last(axis)) <= longest) && push!(axis, w)
        end
        length(axis) >= 15 && number(first(axis)) <= 6 && number(last(axis)) in 45:53 || continue
        xs, numbers = [center(w).x for w in axis], number.(axis)
        # Casi todas las semanas están, así que la distancia típica por semana es la de una marca a otra.
        typical = sort(diff(xs) ./ diff(numbers))[cld(end, 2)]
        slots = cumsum([1; round.(Int, diff(xs) ./ typical)])
        width, origin = fit_line(slots, xs)
        maximum(abs.(origin .+ width .* slots .- xs)) < 0.4width || continue
        all(diff(slots) .<= diff(numbers)) || continue
        y = center(first(axis)).y
        ticks = sort!([first(m.points).x for m in axis_ticks(marks, y)])
        return number_slots(slots, numbers, (ticks .- origin) ./ width, x -> origin + width * x, width, y)
    end
    throw(ChartError(title, "no encontré el eje de las semanas"))
end

"""
Semana de cada marca. Entre dos etiquetas, si hay tantas marcas como semanas, van seguidas; si hay menos,
faltan semanas y se guardan las posibilidades. `ticks` son las rayitas, contadas en marcas.
"""
function number_slots(slots, numbers, ticks, x_at, width, y)
    weeks, gaps = Int[], Gap[]
    function between!(count, candidates)
        count = min(count, length(candidates))
        if count == length(candidates)
            append!(weeks, candidates)
        elseif count > 0
            push!(gaps, Gap(length(weeks)+1:length(weeks)+count, choices(collect(candidates), count)))
            append!(weeks, zeros(Int, count))
        end
    end
    # Una rayita puede estar en el centro de la marca o en su borde, media marca más allá.
    before = isempty(ticks) ? first(numbers) - 1 : 1 - min(1, ceil(Int, first(ticks) - 0.3))
    after = isempty(ticks) ? 53 - last(numbers) : max(0, floor(Int, last(ticks) + 0.3) - last(slots))
    between!(before, 1:first(numbers)-1)
    skipped = length(weeks)
    push!(weeks, first(numbers))
    for i in 2:length(slots)
        between!(slots[i] - slots[i-1] - 1, numbers[i-1]+1:numbers[i]-1)
        push!(weeks, numbers[i])
    end
    between!(after, last(numbers)+1:53)
    return WeekAxis(x_at(1 - skipped), width, weeks, gaps, y)
end

"Todas las maneras de escoger `count` elementos sin cambiarles el orden."
function choices(items, count)
    count == 0 && return [Int[]]
    return [[items[i]; rest] for i in 1:length(items)-count+1 for rest in choices(items[i+1:end], count - 1)]
end

"""
Semanas del eje con los huecos resueltos. Para cada hueco se prueban las posibilidades y gana la que más
se parece a lo que ya se sabía de los años anteriores: `known(año, semana)`. Si empatan, no se adivina.
"""
function settle(axis::WeekAxis, cases, known, title)
    weeks = copy(axis.weeks)
    for gap in axis.gaps
        seen = Dict(year => [get(by_slot, slot, 0) for slot in gap.slots] for (year, by_slot) in cases)
        if all(iszero, Iterators.flatten(values(seen)))
            weeks[gap.slots] = first(gap.options)
            continue
        end
        candidates = sort!(unique(Iterators.flatten(gap.options)))
        distance(option) = sum(abs(something(known(year, week), 0) - (week in option ? found[findfirst(==(week), option)] : 0))
                               for (year, found) in seen for week in candidates if known(year, week) !== nothing; init = 0)
        distances = distance.(gap.options)
        best = argmin(distances)
        count(==(distances[best]), distances) == 1 ||
            throw(ChartError(title, "el eje se salta semanas entre la $(first(candidates) - 1) y la $(last(candidates) + 1) y no dice cuáles"))
        weeks[gap.slots] = gap.options[best]
    end
    return weeks
end

function fit_line(x, y)
    mx, my = sum(x) / length(x), sum(y) / length(y)
    slope = sum((x .- mx) .* (y .- my)) / sum(abs2, x .- mx)
    return slope, my - slope * mx
end

"""
Reparte las marcas entre los años. Cada año se dibuja completo antes de pasar al siguiente, así que
las marcas seguidas de un mismo color son un año. Hay colores repetidos (2026 y 2019, 2023 y 2016):
los años pedidos son el grupo seguido que respeta el orden de la leyenda, y el año en curso está
pegado a ese grupo, al final o al principio.
"""
function split_by_year(marks, legend, years)
    runs = Vector{Tuple{Color,Vector{Mark}}}()
    for m in marks
        isempty(runs) || last(runs)[1] != m.color ? push!(runs, (m.color, Mark[m])) : push!(last(runs)[2], m)
    end
    current = last(years)
    past = [y for y in years if y != current && haskey(legend, y)]
    best = Dict{Int,Int}()
    for start in eachindex(runs)
        matched, position = Dict{Int,Int}(), start
        for year in past
            position <= length(runs) || break
            if runs[position][1] == legend[year]
                matched[year] = position
                position += 1
            end
        end
        !isempty(matched) && length(matched) >= length(best) && (best = matched)
    end
    neighbours = isempty(best) ? [length(runs)] : [maximum(values(best)) + 1, minimum(values(best)) - 1]
    for position in neighbours
        if 1 <= position <= length(runs) && runs[position][1] == legend[current]
            best[current] = position
            break
        end
    end
    return Dict(year => runs[position][2] for (year, position) in best)
end

"""
Altura de un año en cada marca del eje: vértices de los trazos y centros de los puntos sueltos. Quien
generó el PDF borra el vértice del medio cuando tres semanas quedan en línea recta; esa semana está en
la recta, no en cero.
"""
function slot_heights(marks, axis::WeekAxis, title)
    heights = Dict{Int,Float64}()
    function place(slot, y)
        if haskey(heights, slot) && abs(heights[slot] - y) > 0.6
            throw(ChartError(title, "la marca $slot del eje tiene dos alturas"))
        end
        heights[slot] = y
    end
    function slot_at(x)
        exact = slot_of(axis, x)
        slot = round(Int, exact)
        abs(exact - slot) < 0.35 && 1 <= slot <= length(axis.weeks) ||
            throw(ChartError(title, "hay un punto que no cae en ninguna semana (marca $(round(exact; digits = 2)))"))
        return slot
    end
    for m in marks
        if m isa Shape
            place(slot_at(center(m).x), center(m).y)
            continue
        end
        for (a, b) in zip(m.points, Iterators.drop(m.points, 1))
            from, to = slot_at(a.x), slot_at(b.x)
            for slot in from:to
                share = from == to ? 0.0 : (slot - from) / (to - from)
                place(slot, a.y + share * (b.y - a.y))
            end
        end
    end
    return heights
end

"Lo que separa a un conjunto de valores de los números enteros: 0 si lo son, 0,25 si es azar."
wholeness(values) = sum(abs(v - round(v)) for v in values) / length(values)

"""
Recta que lleva de la altura a los casos. Cada etiqueta impresa está cerca de su punto, pero no se
sabe de cuál es. Se prueban muchas rectas y gana la que explica más etiquetas y a la vez deja todos
los puntos de todos los años en números enteros. `points` son los del año con etiquetas y `heights`,
las alturas de toda la gráfica.
"""
function read_scale(points, labels, heights, zero_lines, title)
    pairs = [(value = Float64(number(w)), y = p.y, label = i) for (i, w) in enumerate(labels) for p in points if
             abs(center(w).x - p.x) < 24 && abs(center(w).y - p.y) < 24]
    isempty(pairs) && throw(ChartError(title, "no hay etiquetas para deducir la escala"))
    lowest = maximum(heights)
    best = (score = -Inf, slope = 0.0, intercept = 0.0, matched = 0)

    function consider(slope, intercept; refine = true)
        # Más arriba son más casos, y el punto más bajo vale al menos uno: los ceros no se dibujan.
        slope < 0 && slope * lowest + intercept > 0.6 || return
        agree = filter(q -> abs(slope * q.y + intercept - q.value) < max(0.4, 0.006q.value), pairs)
        matched = length(unique(q.label for q in agree))
        if refine && matched >= 4 && maximum(q -> q.value, agree) > minimum(q -> q.value, agree)
            return consider(fit_line([q.y for q in agree], [q.value for q in agree])...; refine = false)
        end
        score = matched * (1 - 4wholeness(slope * y + intercept for y in heights))
        score > best.score && (best = (; score, slope, intercept, matched))
        return
    end

    for q in pairs, zero_y in zero_lines
        zero_y - q.y > 0.2 && consider(-q.value / (zero_y - q.y), q.value * zero_y / (zero_y - q.y))
    end
    spread = sort(pairs; by = q -> q.value)
    for a in first(spread, 12), b in last(spread, 12)
        a.value < b.value && b.y < a.y || continue
        slope = (b.value - a.value) / (b.y - a.y)
        consider(slope, a.value - slope * a.y)
    end
    best.matched == 0 && throw(ChartError(title, "ninguna escala explica las etiquetas"))
    slope, intercept = sharpen(best.slope, best.intercept, heights, 2maximum(number, labels))
    return (y -> slope * y + intercept), best.matched
end

"""
Afina la escala. Las etiquetas son del año en curso, que puede tener 15 casos en una gráfica que llega a
147: un error de nada en las etiquetas crece diez veces arriba. Se ajusta con todos los puntos, que valen
números enteros, de los más bajos a los más altos.
"""
function sharpen(slope, intercept, heights, limit)
    highest = slope * minimum(heights) + intercept
    while true
        near = filter(y -> slope * y + intercept <= limit, heights)
        cases = round.(slope .* near .+ intercept)
        length(unique(cases)) >= 2 && ((slope, intercept) = fit_line(near, cases))
        limit >= highest && return slope, intercept
        limit *= 2
    end
end

marks_in(page::Page, region::Region) =
    filter(m -> inside(m isa Stroke ? first(m.points) : center(m), region), page.marks)
words_in(page::Page, region::Region) = filter(w -> inside(center(w), region), page.words)

"""
Lee una gráfica completa. `shared_legend` es la leyenda de las demás gráficas del documento: la usan
las que se imprimieron sin una propia, como Santo Domingo y Galápagos. `known(año, semana)` son los casos
que ya se sabían, o `nothing`.
"""
function read_chart(page::Page, title::AbstractString, region::Region; shared_legend = Dict{Int,Color}(), known = (_, _) -> nothing)
    range = match(r"(20\d{2}).*?(20\d{2})", title)
    marks = marks_in(page, region)
    words = words_in(page, region)
    legend = read_legend(marks, words)
    isempty(legend) && (legend = shared_legend)
    isempty(legend) && throw(ChartError(title, "no encontré la leyenda"))
    current = maximum(keys(legend))
    years = (range === nothing ? minimum(keys(legend)) : parse(Int, range[1])):current

    axis = read_week_axis(words, marks, title)
    curves = filter(marks) do m
        m isa Stroke ? m.width > 1.5 && !m.dashed && m.color in values(legend) && first(m.points).y < axis.y :
        m.curved && 3 < m.x1 - m.x0 < 6 && m.color in values(legend) && center(m).y < axis.y
    end
    by_year = split_by_year(curves, legend, years)
    haskey(by_year, current) || throw(ChartError(title, "no encontré la curva de $current"))
    heights = Dict(year => slot_heights(ms, axis, title) for (year, ms) in by_year)

    zero_lines = [first(m.points).y for m in marks if m isa Stroke && m.dashed && first(m.points).y < axis.y &&
                  abs(first(m.points).x - last(m.points).x) > 100]
    push!(zero_lines, axis_top(marks, axis.y))
    labels = filter(w -> integer_word(w) && center(w).y < axis.y - 4 && !in(number(w), years), words)
    points = [Point(x_of(axis, slot), y) for (slot, y) in heights[current]]
    every_height = [y for by_slot in values(heights) for y in values(by_slot)]
    value_of, matched = read_scale(points, labels, every_height, zero_lines, title)

    residual = maximum(y -> abs(value_of(y) - round(value_of(y))), every_height)
    by_slot = Dict(year => Dict(slot => round(Int, value_of(y)) for (slot, y) in found) for (year, found) in heights)
    weeks = settle(axis, by_slot, known, title)
    result = Dict{Int,YearCurve}()
    for (year, found) in by_slot
        latest = weeks[maximum(keys(found))]
        # El Ministerio anota en la semana 53 los primeros días de un año que empezó a media semana.
        cases = zeros(Int, year == current ? latest : max(latest, weeks_in_year(year)))
        foreach(((slot, n),) -> cases[weeks[slot]] = n, found)
        result[year] = cases
    end
    # Un año sin ningún punto es un año sin casos: la gaceta no dibuja los ceros.
    for year in years
        year < current && haskey(legend, year) && get!(result, year, zeros(Int, weeks_in_year(year)))
    end
    return Chart(title, result, residual, matched, length(labels))
end

"Rayitas verticales que hay justo encima de los números del eje."
axis_ticks(marks, axis_y) =
    [m for m in marks if m isa Stroke && m.width < 1.5 && length(m.points) == 2 &&
                         abs(m.points[1].x - m.points[2].x) < 0.01 && 0 < axis_y - m.points[1].y < 20]

"Borde de abajo del recuadro, donde nacen las rayitas del eje."
function axis_top(marks, axis_y)
    ticks = axis_ticks(marks, axis_y)
    return isempty(ticks) ? axis_y - 6 : maximum(m -> minimum(p.y for p in m.points), ticks)
end

struct ChartFailure
    title::String
    reason::String
end

"Código de la provincia de una gráfica, según su título. Sin provincia, es la del país."
function chart_code(title)
    m = match(r"Casos de dengue en (.*?)\s*,", title)
    m === nothing && return COUNTRY
    found = find_province(m[1])
    found === nothing && throw(ChartError(title, "no conozco la provincia «$(m[1])»"))
    return found.code
end

"""
Todas las gráficas de dengue de un documento, y las que no se dejaron leer con su motivo.
`known(código, año, semana)` son los casos que ya se sabían, o `nothing`.
"""
function read_charts(pages; known = (_, _, _) -> nothing)
    found = [(page, title, region) for page in pages for (title, region) in chart_regions(page)]
    shared = Dict{Int,Color}()
    for (page, _, region) in found
        for (year, color) in read_legend(marks_in(page, region), words_in(page, region))
            get!(shared, year, color)
        end
    end
    charts, failures = Chart[], ChartFailure[]
    for (page, title, region) in found
        try
            code = chart_code(title)
            push!(charts, read_chart(page, title, region; shared_legend = shared, known = (year, week) -> known(code, year, week)))
        catch e
            e isa ChartError || rethrow()
            push!(failures, ChartFailure(title, e.message))
        end
    end
    return charts, failures
end
