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
Eje de las semanas: marcas a la misma distancia, desde la posición `start`, y la semana de cada una. No
siempre van de una en una: la que no tuvo casos en ningún año no se dibuja, y del 48 se pasa al 50.
"""
struct WeekAxis
    start::Float64
    width::Float64
    weeks::Vector{Int}
    "Altura a la que está escrito."
    y::Float64
end
slot_of(axis::WeekAxis, x) = (x - axis.start) / axis.width + 1
x_of(axis::WeekAxis, week) = axis.start + (findfirst(==(week), axis.weeks) - 1) * axis.width

"""
Eje sacado de los números que lo rotulan: el primer renglón de números crecientes, repartidos a la
misma distancia, que cruza toda la gráfica.
"""
function read_week_axis(words, title)
    # Primero con saltos cortos, para no tomar por semana un número de casos escrito a la misma altura.
    for longest in (3, 53), line in text_lines(filter(integer_word, words); tolerance = 3.5)
        axis = Word[]
        for w in line
            (isempty(axis) || 0 < number(w) - number(last(axis)) <= longest) && push!(axis, w)
        end
        length(axis) >= 15 && number(first(axis)) <= 2 && number(last(axis)) in 48:53 || continue
        xs, numbers = [center(w).x for w in axis], number.(axis)
        # Casi todas las semanas están, así que la distancia típica por semana es la de una marca a otra.
        typical = sort(diff(xs) ./ diff(numbers))[cld(end, 2)]
        slots = cumsum([1; round.(Int, diff(xs) ./ typical)])
        width, origin = fit_line(slots, xs)
        maximum(abs.(origin .+ width .* slots .- xs)) < 0.4width || continue
        all(diff(slots) .<= diff(numbers)) || continue
        weeks = label_slots(slots, numbers, title)
        before = first(numbers) - 1
        return WeekAxis(origin + width * (1 - before), width, [1:before; weeks; last(weeks)+1:53], center(first(axis)).y)
    end
    throw(ChartError(title, "no encontré el eje de las semanas"))
end

"Semana de cada marca, entre la primera etiqueta y la última."
function label_slots(slots, numbers, title)
    weeks = [first(numbers)]
    for i in 2:length(slots)
        marks, passed = slots[i] - slots[i-1], numbers[i] - numbers[i-1]
        marks == passed || marks == 1 ||
            throw(ChartError(title, "el eje se salta una semana entre la $(numbers[i-1]) y la $(numbers[i]) y no dice cuál"))
        append!(weeks, marks == passed ? (numbers[i-1]+1:numbers[i]) : numbers[i])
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
Altura de cada semana de un año: vértices de los trazos y centros de los puntos sueltos. Quien generó
el PDF borra el vértice del medio cuando tres semanas quedan en línea recta; esa semana está en la
recta, no en cero.
"""
function week_heights(marks, axis::WeekAxis, title)
    heights = Dict{Int,Float64}()
    function place(week, y)
        if haskey(heights, week) && abs(heights[week] - y) > 0.6
            throw(ChartError(title, "la semana $week tiene dos alturas"))
        end
        heights[week] = y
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
            place(axis.weeks[slot_at(center(m).x)], center(m).y)
            continue
        end
        for (a, b) in zip(m.points, Iterators.drop(m.points, 1))
            from, to = slot_at(a.x), slot_at(b.x)
            for slot in from:to
                share = from == to ? 0.0 : (slot - from) / (to - from)
                place(axis.weeks[slot], a.y + share * (b.y - a.y))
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
    return (y -> best.slope * y + best.intercept), best.matched
end

marks_in(page::Page, region::Region) =
    filter(m -> inside(m isa Stroke ? first(m.points) : center(m), region), page.marks)
words_in(page::Page, region::Region) = filter(w -> inside(center(w), region), page.words)

"""
Lee una gráfica completa. `shared_legend` es la leyenda de las demás gráficas del documento: la usan
las que se imprimieron sin una propia, como Santo Domingo y Galápagos.
"""
function read_chart(page::Page, title::AbstractString, region::Region; shared_legend = Dict{Int,Color}())
    range = match(r"(20\d{2}).*?(20\d{2})", title)
    marks = marks_in(page, region)
    words = words_in(page, region)
    legend = read_legend(marks, words)
    isempty(legend) && (legend = shared_legend)
    isempty(legend) && throw(ChartError(title, "no encontré la leyenda"))
    current = maximum(keys(legend))
    years = (range === nothing ? minimum(keys(legend)) : parse(Int, range[1])):current

    axis = read_week_axis(words, title)
    curves = filter(marks) do m
        m isa Stroke ? m.width > 1.5 && !m.dashed && m.color in values(legend) && first(m.points).y < axis.y :
        m.curved && 3 < m.x1 - m.x0 < 6 && m.color in values(legend) && center(m).y < axis.y
    end
    by_year = split_by_year(curves, legend, years)
    haskey(by_year, current) || throw(ChartError(title, "no encontré la curva de $current"))
    heights = Dict(year => week_heights(ms, axis, title) for (year, ms) in by_year)

    zero_lines = [first(m.points).y for m in marks if m isa Stroke && m.dashed && first(m.points).y < axis.y &&
                  abs(first(m.points).x - last(m.points).x) > 100]
    push!(zero_lines, axis_top(marks, axis.y))
    labels = filter(w -> integer_word(w) && center(w).y < axis.y - 4 && !in(number(w), years), words)
    points = [Point(x_of(axis, week), y) for (week, y) in heights[current]]
    every_height = [y for weeks in values(heights) for y in values(weeks)]
    value_of, matched = read_scale(points, labels, every_height, zero_lines, title)

    residual = 0.0
    result = Dict{Int,YearCurve}()
    for (year, weeks) in heights
        latest = maximum(keys(weeks))
        # El Ministerio anota en la semana 53 los primeros días de un año que empezó a media semana.
        cases = zeros(Int, year == current ? latest : max(latest, weeks_in_year(year)))
        for (week, y) in weeks
            exact = value_of(y)
            residual = max(residual, abs(exact - round(exact)))
            cases[week] = round(Int, exact)
        end
        result[year] = cases
    end
    # Un año sin ningún punto es un año sin casos: la gaceta no dibuja los ceros.
    for year in years
        year < current && haskey(legend, year) && get!(result, year, zeros(Int, weeks_in_year(year)))
    end
    return Chart(title, result, residual, matched, length(labels))
end

"Borde de abajo del recuadro, donde nacen las marcas del eje."
function axis_top(marks, axis_y)
    ticks = [minimum(p.y for p in m.points) for m in marks if
             m isa Stroke && m.width < 1.5 && length(m.points) == 2 && abs(m.points[1].x - m.points[2].x) < 0.01 &&
             0 < axis_y - m.points[1].y < 20]
    return isempty(ticks) ? axis_y - 6 : maximum(ticks)
end

struct ChartFailure
    title::String
    reason::String
end

"Todas las gráficas de dengue de un documento, y las que no se dejaron leer con su motivo."
function read_charts(pages)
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
            push!(charts, read_chart(page, title, region; shared_legend = shared))
        catch e
            e isa ChartError || rethrow()
            push!(failures, ChartFailure(title, e.message))
        end
    end
    return charts, failures
end
