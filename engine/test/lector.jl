using Brote: Chart, ChartError, Color, Mark, PdfError, Point, Shape, Stroke, WeekAxis

const BULLETIN = Brote.read_bulletin(FILE)

@testset "recupera cada caso de cada curva" begin
    @test BULLETIN.week == EpiWeek(2026, 49)
    @test BULLETIN.cutoff == Date(2026, 12, 12)
    @test BULLETIN.deaths == 7
    # Un cero en la semana 53 de un año de 52 no deja rastro: ni dibujo ni semana.
    trimmed(cases) = length(cases) == 53 && last(cases) == 0 ? cases[1:52] : cases
    for (code, years) in TRUTH.drawn, (year, cases) in years
        @test trimmed(BULLETIN.provinces[code].years[year]) == trimmed(cases)
    end
    for (year, cases) in TRUTH.national
        @test BULLETIN.national.years[year] == cases
    end
    @test [t.cases for t in BULLETIN.totals] == TRUTH.totals
    @test all(c -> c.ok, Brote.verify(BULLETIN))
end

@testset "también si dibujan primero el año en curso" begin
    file = joinpath(WORK, "al-reves.pdf")
    truth = write_pdf(file; seed = 5, current_first = true)
    read = Brote.read_bulletin(file)
    @test read.provinces["13"].years[2026] == truth.drawn["13"][2026]
    @test all(c -> c.ok, Brote.verify(read))
end

@testset "un número que no cuadra se nota" begin
    file = joinpath(WORK, "alterada.pdf")
    write_pdf(file; tamper = 1)
    failed = [c.name for c in Brote.verify(Brote.read_bulletin(file)) if !c.ok]
    @test "la tabla por provincia suma el total del país" in failed
    @test any(startswith("Manabí"), failed)
end

@testset "un archivo que no es una gaceta da un error que se entiende" begin
    broken = joinpath(WORK, "roto.pdf")
    write(broken, "esto no es un PDF")
    @test_throws PdfError Brote.read_bulletin(broken)
    @test_throws PdfError Brote.read_bulletin(joinpath(WORK, "no-existe.pdf"))
    empty = joinpath(WORK, "vacio.pdf")
    GacetaDePrueba.save(empty, [GacetaDePrueba.Sheet()])
    @test_throws Brote.BulletinError Brote.read_bulletin(empty)
end

@testset "una semana en medio de una recta no es una semana sin casos" begin
    axis = WeekAxis(0.1, 0.0, 200.0)
    line = Mark[Stroke((0x01, 0x02, 0x03), 2.0, false, [Point(10, 100), Point(40, 70)])]
    heights = Brote.week_heights(line, axis, "prueba")
    @test sort(collect(keys(heights))) == [1, 2, 3, 4]
    @test heights[2] ≈ 90
    crossed = [line; Mark[Shape((0x01, 0x02, 0x03), 18.0, 48.0, 22.0, 52.0, true)]]
    @test_throws ChartError Brote.week_heights(crossed, axis, "prueba")
    @test_throws ChartError Brote.week_heights(Mark[Stroke((0x01, 0x02, 0x03), 2.0, false, [Point(14.5, 1), Point(20, 1)])], axis, "prueba")
end

@testset "dos años del mismo color se separan por el orden del dibujo" begin
    red, blue, green = (0xff, 0x00, 0x00), (0x00, 0x00, 0xff), (0x00, 0xff, 0x00)
    mark(c, x) = Stroke(c, 2.0, false, [Point(x, 1), Point(x + 1, 1)])
    legend = Dict{Int,Color}(2024 => blue, 2025 => green, 2026 => red)
    # El primer rojo es un año viejo que ya no está en la leyenda.
    marks = Mark[mark(red, 1), mark(blue, 2), mark(green, 3), mark(red, 4)]
    @test Brote.split_by_year(marks, legend, 2024:2026)[2026] == [marks[4]]
    first_drawn = Mark[mark(red, 1), mark(blue, 2), mark(green, 3)]
    @test Brote.split_by_year(first_drawn, legend, 2024:2026)[2026] == [first_drawn[1]]
end

@testset "los números se escriben con punto de miles y coma decimal" begin
    @test Brote.whole("16.663") == 16663
    @test Brote.decimal("1.962,6") == 1962.6
    @test Brote.is_integer("16.663") && !Brote.is_integer("16,6")
    @test Brote.unescape_xml("a &lt;b&gt; &amp;amp;") == "a <b> &amp;"
end
