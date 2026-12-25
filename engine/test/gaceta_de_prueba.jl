# Una gaceta inventada, dibujada con los mismos trucos que la del Ministerio: curvas sin números, ceros
# que no se dibujan, puntos sueltos, vértices que faltan y colores repetidos. Los casos son al azar:
# sirven para probar el lector y nunca llegan a la página.

module GacetaDePrueba

using Random

const HEIGHT = 1190.0
const WIDTH = 842.0
const COLORS = Dict(2021 => (0.9, 0.4, 0.1), 2022 => (0.1, 0.5, 0.8), 2023 => (0.2, 0.7, 0.3), 2024 => (0.6, 0.2, 0.7),
    2025 => (0.8, 0.7, 0.1), 2026 => (0.8, 0.1, 0.2))
const LENGTHS = Dict(2021 => 53, 2022 => 52, 2023 => 52, 2024 => 52, 2025 => 53, 2026 => 49)

"Una hoja donde se escribe con el origen arriba, como se lee."
struct Sheet
    io::IOBuffer
end
Sheet() = Sheet(IOBuffer())
n(x) = string(round(x; digits = 3))
flip(y) = HEIGHT - y

function text(s::Sheet, x, y, words; size = 7)
    encoded = join(isascii(c) && !(c in "()\\") ? string(c) : "\\" * string(UInt8(c); base = 8, pad = 3) for c in words)
    println(s.io, "0 0 0 rg BT /F1 $size Tf $(n(x)) $(n(flip(y))) Td ($encoded) Tj ET")
end
"Texto centrado en un punto. Las cifras de Helvetica miden 0,556 del tamaño."
centered(s, x, y, words; size = 5) = text(s, x - 0.556size * length(words) / 2, y + 0.35size, words; size)

box(s::Sheet, x, y, w, h, c) = println(s.io, "$(c[1]) $(c[2]) $(c[3]) rg $(n(x)) $(n(flip(y + h))) $(n(w)) $(n(h)) re f")
function polyline(s::Sheet, points, c; width = 2)
    print(s.io, "$(c[1]) $(c[2]) $(c[3]) RG $width w ")
    for (k, (x, y)) in enumerate(points)
        print(s.io, n(x), " ", n(flip(y)), k == 1 ? " m " : " l ")
    end
    println(s.io, "S")
end
function dot(s::Sheet, x, y, c; r = 2.2)
    k = 0.5523r
    p(dx, dy) = "$(n(x + dx)) $(n(flip(y + dy)))"
    println(s.io, "$(c[1]) $(c[2]) $(c[3]) rg $(p(r, 0)) m $(p(r, k)) $(p(k, r)) $(p(0, r)) c $(p(-k, r)) $(p(-r, k)) $(p(-r, 0)) c ",
        "$(p(-r, -k)) $(p(-k, -r)) $(p(0, -r)) c $(p(k, -r)) $(p(r, -k)) $(p(r, 0)) c f")
end

"Los pedazos seguidos con casos. Una semana sola se dibuja como punto y un cero no se dibuja."
function runs(cases)
    found, start = UnitRange{Int}[], 0
    for w in 1:length(cases)+1
        on = w <= length(cases) && cases[w] > 0
        on && start == 0 && (start = w)
        !on && start > 0 && (push!(found, start:w-1); start = 0)
    end
    return found
end

"""
`only_with_cases` deja en el eje solo las semanas en que algún año tuvo casos, a la misma distancia unas
de otras. Así sale Galápagos: en la gaceta 48 de 2026 su eje pasa de 48 a 50. `every` es cada cuántas
marcas hay un número: las gráficas angostas rotulan una de cada dos.
"""
function chart(s::Sheet, top, title, curves; order = sort(collect(keys(curves))), legend = true, only_with_cases = false, every = 1)
    left, right, bottom = 60.0, 780.0, top + 190
    weeks = filter(w -> !only_with_cases || any(c -> w <= length(c) && c[w] > 0, values(curves)), 1:53)
    box(s, 40, top, 760, 14, (0.85, 0.9, 0.95))
    text(s, 300, top + 10, title)
    x(slot) = left + (right - left) * (slot - 1) / (length(weeks) - 1)
    highest = maximum(maximum, values(curves))
    y(cases) = bottom - 150 * cases / highest
    for year in order
        color = COLORS[year]
        cases = [w <= length(curves[year]) ? curves[year][w] : 0 for w in weeks]
        for run in runs(cases)
            points = [(x(slot), y(cases[slot])) for slot in run]
            if length(run) == 1
                dot(s, points[1]..., color)
                continue
            end
            # El vértice del medio de tres puntos en línea se borra, como hace el programa original.
            kept = [k for k in eachindex(points) if k in (1, length(points)) ||
                    2cases[run[k]] != cases[run[k-1]] + cases[run[k+1]]]
            polyline(s, points[kept], color)
        end
    end
    polyline(s, [(left, bottom), (right, bottom)], (0.5, 0.5, 0.5); width = 0.5)
    current = curves[maximum(keys(curves))]
    for (slot, week) in enumerate(weeks)
        polyline(s, [(x(slot), bottom), (x(slot), bottom + 3)], (0.5, 0.5, 0.5); width = 0.5)
        slot % every == 0 && centered(s, x(slot), bottom + 9, string(week))
        week <= length(current) && current[week] > 0 && centered(s, x(slot), y(current[week]) - 6, string(current[week]); size = 4)
    end
    legend || return
    for (k, year) in enumerate(sort(collect(keys(curves))))
        box(s, 200 + 60k, bottom + 16, 8, 8, COLORS[year])
        text(s, 212 + 60k, bottom + 23, string(year))
    end
end

thousands(v) = replace(string(v), r"(?<=\d)(?=(\d{3})+$)" => ".")
comma(v) = replace(thousands(floor(Int, v)) * string(round(v - floor(v); digits = 2))[2:end], '.' => '.') |>
           t -> replace(t, r"\.(\d{1,2})$" => s",\1")

const NAMES = ["Azuay", "Bolívar", "Cañar", "Carchi", "Cotopaxi", "Chimborazo", "El Oro", "Esmeraldas", "Guayas", "Imbabura",
    "Loja", "Los Ríos", "Manabí", "Morona Santiago", "Napo", "Pastaza", "Pichincha", "Tungurahua", "Zamora Chinchipe", "Galápagos",
    "Sucumbíos", "Orellana", "Santo Domingo", "Santa Elena"]

"Curvas inventadas: una temporada por año, con semanas vacías para probar los huecos."
function curves(rng; scale)
    return Dict(year => [max(0, round(Int, scale * (1 + sin(2pi * (w - 5) / 52)) * (0.4 + rand(rng)) - 0.35scale)) for w in 1:len]
                for (year, len) in LENGTHS)
end

"""
Escribe el PDF y devuelve los casos que tiene adentro. `week` acorta el año en curso, `tamper` cambia un
número de la tabla para que la gaceta deje de cuadrar, `current_first` dibuja primero el año en curso y
`empty_weeks` son semanas en que Santo Domingo no tuvo casos ningún año, que su eje se salta. `every` es
cada cuántas semanas su eje tiene un número, y con `severe_week = false` nadie tuvo dengue grave en la
última semana, así que la tabla no trae esa columna.
"""
function write_pdf(path; seed = 1, week = 49, tamper = 0, current_first = false, empty_weeks = Int[], every = 1, severe_week = true)
    rng = Xoshiro(seed)
    drawn = Dict("13" => curves(rng; scale = 40), "09" => curves(rng; scale = 25), "23" => curves(rng; scale = 6))
    foreach(c -> resize!(c[2026], week), values(drawn))
    # El país siempre tiene casos en la última semana; Santo Domingo termina el año sin ninguno.
    drawn["13"][2026][end] = 9
    drawn["23"][2026][end-2:end] .= 0
    foreach(c -> c[empty_weeks] .= 0, values(drawn["23"]))
    others = Dict(i => (i in (9, 13, 23) ? 0 : i % 4) for i in 1:24)
    # Lo de las provincias sin gráfica entra en la curva del país, en la primera semana.
    national = Dict(year => reduce(.+, (c[year] for c in values(drawn))) for year in keys(LENGTHS))
    national[2026][1] += sum(values(others))
    total(i) = i in (9, 13, 23) ? sum(drawn[lpad(i, 2, '0')][2026]) : others[i]

    first_page = Sheet()
    text(first_page, 60, 40, "GACETA DE PRUEBA, CASOS INVENTADOS"; size = 12)
    text(first_page, 60, 60, "Semana epidemiológica (SE) $week")
    text(first_page, 60, 72, "Ecuador año 2026")
    text(first_page, 60, 84, "Fecha de corte 12/12/2026")
    for (k, year) in enumerate(2021:2026)
        text(first_page, 200 + 60k, 120, string(year))
        text(first_page, 200 + 60k, 135, thousands(sum(national[year])))
    end
    text(first_page, 100, 135, "Dengue")
    text(first_page, 60, 170, thousands(sum(national[2026])))
    text(first_page, 160, 170, "12,34")
    text(first_page, 260, 170, "7")
    text(first_page, 360, 170, "0,04")
    all_kinds, week_kinds = ["DCSA", "DG", "DSSA"], severe_week ? ["DCSA", "DG", "DSSA"] : ["DCSA", "DSSA"]
    names = [all_kinds; all_kinds; week_kinds; week_kinds; "Total"; "Total"]
    columns = [160 + 40k for k in eachindex(names)]
    text(first_page, 60, 220, "PROVINCIA")
    foreach(k -> centered(first_page, columns[k], 218, names[k]; size = 6), eachindex(names))
    for i in 1:24
        y = 220 + 20i
        text(first_page, 60, y, NAMES[i])
        centered(first_page, columns[4], y - 2, string(i % 3); size = 6)
        severe_week && i % 5 == 0 && centered(first_page, columns[11], y - 2, "1"; size = 6)
        centered(first_page, columns[end-1], y - 2, "$(i),25"; size = 6)
        centered(first_page, columns[end], y - 2, thousands(total(i) + (i == 13 ? tamper : 0)); size = 6)
    end

    years = current_first ? [2026; 2021:2025] : collect(2021:2026)
    second_page = Sheet()
    chart(second_page, 60, "Histórico de casos de dengue Ecuador 2021 - 2026", national; order = years)
    chart(second_page, 320, "Casos de dengue en Manabí, Ecuador 2021 - 2026", drawn["13"]; order = years)
    chart(second_page, 580, "Casos de dengue en Guayas, Ecuador 2021 - 2026", drawn["09"]; order = years)
    chart(second_page, 840, "Casos de dengue en Santo Domingo, Ecuador 2021 - 2026", drawn["23"]; order = years, legend = false,
        only_with_cases = !isempty(empty_weeks), every)
    save(path, [first_page, second_page])
    return (; drawn, national, totals = [total(i) for i in 1:24])
end

"El PDF más pequeño que acepta poppler: catálogo, páginas, letra y dibujo."
function save(path, sheets)
    out, offsets = IOBuffer(), Int[]
    object(body) = (push!(offsets, position(out)); print(out, length(offsets), " 0 obj\n", body, "\nendobj\n"))
    print(out, "%PDF-1.4\n")
    pages = [4 + 2(k - 1) for k in eachindex(sheets)]
    object("<< /Type /Catalog /Pages 2 0 R >>")
    object("<< /Type /Pages /Count $(length(sheets)) /Kids [$(join(("$p 0 R" for p in pages), ' '))] >>")
    object("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>")
    for (page, sheet) in zip(pages, sheets)
        object("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $WIDTH $HEIGHT] /Contents $(page + 1) 0 R /Resources << /Font << /F1 3 0 R >> >> >>")
        content = String(take!(sheet.io))
        object("<< /Length $(ncodeunits(content)) >>\nstream\n$content\nendstream")
    end
    start = position(out)
    print(out, "xref\n0 $(length(offsets) + 1)\n0000000000 65535 f \n")
    foreach(o -> print(out, lpad(o, 10, '0'), " 00000 n \n"), offsets)
    print(out, "trailer\n<< /Size $(length(offsets) + 1) /Root 1 0 R >>\nstartxref\n$start\n%%EOF\n")
    write(path, take!(out))
end

end
