using Brote: SourceError

const LIST = """
<ul><li><a href="https://www.salud.gob.ec/wp-content/uploads/2026/12/ETV_Gaceta_49.pdf">Gaceta Vectoriales SE &#8211; 49 &#8211; 2026</a></li>
<li><a class="x" href='//www.salud.gob.ec/wp-content/uploads/2026/12/otro-nombre.pdf' target="_blank"><strong>Gaceta Vectoriales</strong> SE – 48 – 2026</a></li>
<li><a href="/wp-content/uploads/2026/01/G1.pdf">Gaceta Vectoriales SE - 1 - 2026</a></li>
<li><a href="https://ejemplo.test/trampa.pdf">Gaceta Vectoriales SE – 50 – 2026</a></li>
<li><a href="https://www.salud.gob.ec.ejemplo.test/trampa.pdf">Gaceta Vectoriales SE – 51 – 2026</a></li>
<li><a href="https://www.salud.gob.ec/otra-cosa.pdf">Gaceta de inmunoprevenibles</a></li></ul>"""

"Un sitio del Ministerio de mentira: entrega lo que tenga y responde 404 a lo demás."
site(pages) = url -> haskey(pages, url) ? Vector{UInt8}(pages[url]) : throw(SourceError("$url respondió 404"))
const YEAR_PAGE = "https://www.salud.gob.ec/gacetas-vectoriales-2026/"
const PDF_49 = "https://www.salud.gob.ec/wp-content/uploads/2026/12/ETV_Gaceta_49.pdf"

@testset "encuentra las gacetas por lo que dice el enlace y solo en el sitio del Ministerio" begin
    found = Brote.parse_listing(LIST)
    @test [l.week for l in found] == [EpiWeek(2026, 1), EpiWeek(2026, 48), EpiWeek(2026, 49)]
    @test last(found).url == PDF_49
    @test found[2].url == "https://www.salud.gob.ec/wp-content/uploads/2026/12/otro-nombre.pdf"
    @test all(l -> startswith(l.url, "https://www.salud.gob.ec/"), found)
end

@testset "insiste si el sitio falla, no si dice que no" begin
    asked = Ref(0)
    answers(replies...) = url -> (asked[] += 1; replies[min(asked[], length(replies))])
    reply(status; url = PDF_49, body = "%PDF-") = Brote.Reply(status, url, Vector{UInt8}(body), status == 0 ? "sin conexión" : "")
    download(replies...) = (asked[] = 0; Brote.download_bytes(PDF_49; ask = answers(replies...), pause = 0))
    @test download(reply(503), reply(0), reply(200)) == b"%PDF-" && asked[] == 3
    @test_throws SourceError download(reply(403), reply(200))
    @test asked[] == 1
    @test_throws SourceError("$PDF_49: sin conexión") download(reply(0))
    @test asked[] == 3
    @test_throws SourceError download(reply(200; url = "https://ejemplo.test/ETV_Gaceta_49.pdf"))
    # Sin red y con el curl de verdad: el puerto está cerrado.
    closed = Brote.curl("https://127.0.0.1:9/")
    @test closed.status == 0 && !isempty(closed.problem)
end

@testset "lee la gaceta nueva y sigue si otra falla" begin
    connection = Brote.open_store(Brote.Archive(mktempdir()))
    attempts = Brote.update!(connection; today = Date(2026, 12, 24), fetch = site(Dict(YEAR_PAGE => LIST, PDF_49 => read(FILE))))
    @test [(a.week.week, a.ok) for a in attempts] == [(49, true), (48, false), (1, false)]
    @test Brote.latest_bulletin(connection) == EpiWeek(2026, 49)
    again = Brote.update!(connection; today = Date(2026, 12, 24), fetch = site(Dict(YEAR_PAGE => LIST)))
    @test isempty(again)
end

@testset "un enlace que promete una semana y entrega otra se rechaza" begin
    wrong = replace(LIST, "49 &#8211;" => "47 &#8211;")
    connection = Brote.open_store(Brote.Archive(mktempdir()))
    attempts = Brote.update!(connection; today = Date(2026, 12, 24), fetch = site(Dict(YEAR_PAGE => wrong, PDF_49 => read(FILE))))
    @test !any(a -> a.ok, attempts)
    @test any(a -> occursin("el PDF es de 2026-S49", a.message), attempts)
end

@testset "si el Ministerio no responde, la orden lo dice y los datos quedan" begin
    dir = mktempdir()
    out = IOBuffer()
    withenv("BROTE_DATA" => dir) do
        @test Brote.main(["leer", FILE, "--url", PDF_49]; io = out) == 0
        before = read(joinpath(dir, "weekly_case.csv"))
        @test Brote.main(["actualizar"]; io = out, fetch = site(Dict())) == 1
        @test read(joinpath(dir, "weekly_case.csv")) == before
        checked, problem = Brote.read_status(Brote.Archive(dir))
        @test problem.week === nothing && occursin("404", problem.message)
        target = mktempdir()
        @test Brote.main(["publicar", target]; io = out) == 0
        @test occursin("respondió 404", read(joinpath(target, "brote.json"), String))
        @test Brote.main(["comprobar", joinpath(WORK, "alterada.pdf")]; io = out) == 1
        @test Brote.main(["leer", joinpath(WORK, "roto.pdf")]; io = out) == 1
        @test Brote.main(String[]; io = out) == 2
        @test Brote.main(["ayuda"]; io = out) == 0
        @test Brote.main(["bailar"]; io = out) == 2
    end
    @test occursin("FALLÓ", String(take!(out)))
end
