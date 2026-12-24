# Lo que hay dibujado en una página del PDF: trazos, puntos, cuadros y palabras, con su lugar exacto.
# Poppler abre el PDF (pdftocairo y pdftotext); aquí solo se interpreta lo que devuelve.

"Color de 8 bits por canal. Sirve de nombre para una serie dentro de una gráfica."
const Color = NTuple{3,UInt8}

struct Point
    x::Float64
    y::Float64
end

"Un trazo abierto: la curva de un año, o el pedazo de curva entre dos semanas sin casos."
struct Stroke
    color::Color
    width::Float64
    dashed::Bool
    points::Vector{Point}
end

"Una figura rellena, resumida en su rectángulo. Un círculo es una semana suelta; un cuadro, la leyenda."
struct Shape
    color::Color
    x0::Float64
    y0::Float64
    x1::Float64
    y1::Float64
    curved::Bool
end

struct Word
    text::String
    x0::Float64
    y0::Float64
    x1::Float64
    y1::Float64
end

const Mark = Union{Stroke,Shape}

"Una página: las marcas van en el orden en que se dibujaron, que es lo que separa dos años del mismo color."
struct Page
    number::Int
    width::Float64
    height::Float64
    marks::Vector{Mark}
    words::Vector{Word}
end

center(s::Shape) = Point((s.x0 + s.x1) / 2, (s.y0 + s.y1) / 2)
center(w::Word) = Point((w.x0 + w.x1) / 2, (w.y0 + w.y1) / 2)

const PATH_TAG = r"<path ([^>]*)/>"
const ATTRIBUTE = r"([a-z-]+)=\"([^\"]*)\""
const PATH_STEP = r"([MLCZ])((?:\s+-?[0-9.]+(?:e-?[0-9]+)?)*)"

function parse_color(text)
    m = match(r"rgb\(([0-9.]+)%, ([0-9.]+)%, ([0-9.]+)%\)", text)
    m === nothing && return nothing
    channel(i) = round(UInt8, clamp(parse(Float64, m[i]) * 2.55, 0, 255))
    return (channel(1), channel(2), channel(3))::Color
end

function parse_transform(text)
    m = match(r"matrix\(([^)]*)\)", text)
    m === nothing && return (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    return Tuple(parse.(Float64, split(m[1], ','; limit = 6)))
end

"Puntos de un trazo, ya en coordenadas de la página, y si tenía curvas."
function parse_path(d, transform)
    a, b, c, e, tx, ty = transform
    points = Point[]
    curved = false
    for step in eachmatch(PATH_STEP, d)
        numbers = parse.(Float64, split(step[2]))
        isempty(numbers) && continue
        curved |= step[1] == "C"
        for i in 1:2:length(numbers)-1
            x, y = numbers[i], numbers[i+1]
            push!(points, Point(a * x + c * y + tx, b * x + e * y + ty))
        end
    end
    return points, curved
end

"Lee el SVG de una página. Lo que está en `<defs>` son las letras, y no cuenta."
function parse_marks(svg::AbstractString)
    last_defs = findlast("</defs>", svg)
    body = last_defs === nothing ? svg : SubString(svg, last(last_defs) + 1)
    marks = Mark[]
    for tag in eachmatch(PATH_TAG, body)
        attributes = Dict(m[1] => m[2] for m in eachmatch(ATTRIBUTE, tag[1]))
        transform = parse_transform(get(attributes, "transform", ""))
        points, curved = parse_path(get(attributes, "d", ""), transform)
        isempty(points) && continue
        if haskey(attributes, "stroke")
            color = parse_color(attributes["stroke"])
            color === nothing && continue
            scale = sqrt(abs(transform[1] * transform[4] - transform[2] * transform[3]))
            width = parse(Float64, get(attributes, "stroke-width", "1")) * scale
            push!(marks, Stroke(color, width, haskey(attributes, "stroke-dasharray"), points))
        else
            color = parse_color(get(attributes, "fill", ""))
            color === nothing && continue
            xs, ys = getfield.(points, :x), getfield.(points, :y)
            push!(marks, Shape(color, minimum(xs), minimum(ys), maximum(xs), maximum(ys), curved))
        end
    end
    return marks
end

const WORD_TAG =
    r"<word xMin=\"([^\"]+)\" yMin=\"([^\"]+)\" xMax=\"([^\"]+)\" yMax=\"([^\"]+)\">([^<]*)</word>"

unescape_xml(s) =
    replace(s, "&lt;" => "<", "&gt;" => ">", "&quot;" => "\"", "&#39;" => "'", "&amp;" => "&")

parse_words(html::AbstractString) =
    [Word(unescape_xml(m[5]), parse.(Float64, (m[1], m[2], m[3], m[4]))...) for m in eachmatch(WORD_TAG, html)]

struct PdfError <: Exception
    message::String
end
Base.showerror(io::IO, e::PdfError) = print(io, "no se pudo leer el PDF: ", e.message)

"Ejecuta una herramienta de poppler y devuelve lo que escribe."
function poppler(command::Cmd)
    out, err = IOBuffer(), IOBuffer()
    process = try
        run(pipeline(ignorestatus(command); stdout = out, stderr = err))
    catch e
        e isa Base.IOError || rethrow()
        throw(PdfError("falta poppler ($(first(command.exec))); se instala con el paquete poppler-utils"))
    end
    success(process) || throw(PdfError(strip(String(take!(err)))))
    return String(take!(out))
end

"Cuántas páginas tiene y de qué tamaño es cada una."
function page_sizes(path::AbstractString)
    info = poppler(`pdfinfo -l 200 $path`)
    sizes = [(parse(Float64, m[2]), parse(Float64, m[3])) for
             m in eachmatch(r"Page\s+(\d+) size:\s+([0-9.]+) x ([0-9.]+) pts", info)]
    isempty(sizes) && throw(PdfError("el archivo no tiene páginas"))
    return sizes
end

function read_page(path::AbstractString, number::Integer, size)
    svg = mktempdir() do dir
        target = joinpath(dir, "page.svg")
        poppler(`pdftocairo -svg -f $number -l $number $path $target`)
        read(target, String)
    end
    words = parse_words(poppler(`pdftotext -bbox -f $number -l $number $path -`))
    return Page(number, size[1], size[2], parse_marks(svg), words)
end

"Todas las páginas de un PDF. Se leen a la vez porque cada una es un proceso aparte."
function read_pages(path::AbstractString)
    isfile(path) || throw(PdfError("no existe $path"))
    sizes = page_sizes(path)
    pages = Vector{Page}(undef, length(sizes))
    @sync for i in eachindex(sizes)
        @async pages[i] = read_page(path, i, sizes[i])
    end
    return pages
end
