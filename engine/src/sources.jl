# De dónde salen las gacetas. El Ministerio tiene una página por año con la lista, y cada enlace dice
# de qué semana es. El nombre del archivo no sirve: cambia de forma casi cada mes.

const LIST_PAGE = "https://www.salud.gob.ec/gacetas-vectoriales-"
const OFFICIAL_HOST = "www.salud.gob.ec"
const AGENT = "brote/1.0 (lector semanal de gacetas de dengue)"
const MAX_BYTES = 30_000_000

struct Listing
    week::EpiWeek
    url::String
end

struct SourceError <: Exception
    message::String
end
Base.showerror(io::IO, e::SourceError) = print(io, e.message)

const ENTITIES = ("&#8211;" => "–", "&#8212;" => "—", "&ndash;" => "–", "&nbsp;" => " ", "&#160;" => " ", "&amp;" => "&", "&#038;" => "&")

"Enlaces a gacetas de una página: «Gaceta Vectoriales SE – 49 – 2026» y su PDF."
function parse_listing(html::AbstractString)
    found = Dict{EpiWeek,String}()
    for m in eachmatch(r"<a\b[^>]*?href\s*=\s*[\"']([^\"']+?\.pdf)[\"'][^>]*>(.*?)</a>"is, html)
        text = replace(replace(m[2], r"<[^>]*>" => " "), ENTITIES...)
        label = match(r"SE\s*[–—-]?\s*(\d{1,2})\s*[–—-]\s*(20\d{2})"i, text)
        label === nothing && continue
        year, week = parse(Int, label[2]), parse(Int, label[1])
        1 <= week <= weeks_in_year(year) || continue
        url = official_url(replace(m[1], ENTITIES...))
        url === nothing || get!(found, EpiWeek(year, week), url)
    end
    return sort!([Listing(w, u) for (w, u) in found]; by = l -> l.week)
end

"Dirección completa y segura, o `nothing` si el enlace sale del sitio del Ministerio."
function official_url(href)
    startswith(href, "//") && (href = "https:" * href)
    startswith(href, "/") && (href = "https://$OFFICIAL_HOST" * href)
    m = match(r"^https?://(www\.)?salud\.gob\.ec(/[^\s?#]*\.pdf)$"i, href)
    return m === nothing ? nothing : "https://$OFFICIAL_HOST" * m[2]
end

"Lo que contestó el sitio. `status` es 0 si no hubo respuesta, y entonces `problem` dice por qué."
struct Reply
    status::Int
    url::String
    body::Vector{UInt8}
    problem::String
end

"""
Pide una dirección con el curl del sistema, que recibe los arreglos de seguridad del sistema. El que trae
Julia solo cambia cuando sale otra versión de Julia.
"""
function curl(url)
    mktempdir() do dir
        file = joinpath(dir, "cuerpo")
        out, err = IOBuffer(), IOBuffer()
        command = `curl --silent --show-error --location --proto =https --max-redirs 5 --max-time 90
            --max-filesize $MAX_BYTES --user-agent $AGENT --output $file --write-out "%{http_code} %{url_effective}" $url`
        process = try
            run(pipeline(ignorestatus(command); stdout = out, stderr = err))
        catch e
            e isa Base.IOError || rethrow()
            throw(SourceError("falta curl"))
        end
        success(process) || return Reply(0, url, UInt8[], strip(String(take!(err))))
        status, final = split(String(take!(out)), ' '; limit = 2)
        return Reply(parse(Int, status), final, isfile(file) ? read(file) : UInt8[], "")
    end
end

"Descarga con reintentos. Si el sitio dice que no, no se insiste ni se busca otra puerta."
function download_bytes(url; ask = curl, attempts = 3, pause = 8.0)
    for attempt in 1:attempts
        reply = ask(url)
        if reply.status == 200
            startswith(reply.url, "https://$OFFICIAL_HOST/") || throw(SourceError("$url lleva a otro sitio"))
            return reply.body
        end
        # Una negativa es una respuesta: no se insiste.
        reply.status in (401, 403, 404, 410) && throw(SourceError("$url respondió $(reply.status)"))
        problem = reply.status == 0 ? reply.problem : "respondió $(reply.status)"
        attempt == attempts && throw(SourceError("$url: $problem"))
        sleep(pause * attempt)
    end
end

"Gacetas publicadas en los años pedidos. Un año sin página todavía no es un error si hay otro que sí."
function list_bulletins(years; fetch = download_bytes)
    listings, problems = Listing[], String[]
    for year in years
        try
            append!(listings, parse_listing(String(copy(fetch("$LIST_PAGE$year/")))))
        catch e
            e isa SourceError || rethrow()
            push!(problems, e.message)
        end
    end
    isempty(listings) && throw(SourceError(isempty(problems) ? "la lista del Ministerio no trae gacetas" : join(problems, "; ")))
    return sort!(listings; by = l -> l.week)
end

is_pdf(bytes) = length(bytes) > 1000 && bytes[1:5] == b"%PDF-"

"Qué pasó con una gaceta en esta corrida."
struct Attempt
    week::EpiWeek
    ok::Bool
    message::String
end

"""
Busca gacetas nuevas y guarda las que cuadran. Lee primero la más reciente: si algo falla después, lo
importante ya está. `backfill` es cuántas gacetas anteriores que falten se leen además, para saber
cuánto cambian los números con el tiempo.
"""
function update!(connection; today = Dates.today(), fetch = download_bytes, backfill = 0)
    current = EpiWeek(today).year
    listings = list_bulletins(current-1:current; fetch)
    newest = latest_bulletin(connection)
    pending = filter(l -> !has_bulletin(connection, l.week), listings)
    fresh = filter(l -> newest === nothing || l.week > newest, pending)
    older = filter(l -> newest !== nothing && l.week < newest, pending)
    queue = [reverse(fresh); first(reverse(older), backfill)]
    attempts = Attempt[]
    for listing in queue
        try
            bytes = fetch(listing.url)
            is_pdf(bytes) || throw(SourceError("$(listing.url) no es un PDF"))
            checks = record_file!(connection, bytes; url = listing.url, expected = listing.week)
            push!(attempts, Attempt(listing.week, true, "$(length(checks)) cuentas cuadran"))
        catch e
            e isa Union{SourceError,PdfError,BulletinError,ChartError,UnverifiedBulletin} || rethrow()
            push!(attempts, Attempt(listing.week, false, sprint(showerror, e)))
        end
    end
    return attempts
end

"Lee un PDF ya descargado y lo guarda."
function record_file!(connection, bytes; url, expected = nothing)
    bulletin = mktempdir() do dir
        file = joinpath(dir, "gaceta.pdf")
        write(file, bytes)
        read_bulletin(file)
    end
    if expected !== nothing && bulletin.week != expected
        throw(BulletinError("el enlace dice $expected y el PDF es de $(bulletin.week)"))
    end
    return record!(connection, bulletin; url, sha256 = bytes2hex(sha256(bytes)))
end
