using Brote: Chart, ChartError, Color, Mark, PdfError, Point, Shape, Stroke, WeekAxis, Word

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

@testset "una semana sin casos en ningún año no aparece en el eje, y las demás no se corren" begin
    for (seed, empty_weeks) in ((7, [44]), (8, [20, 31, 32]), (9, [2]))
        file = joinpath(WORK, "eje-con-saltos-$seed.pdf")
        truth = write_pdf(file; seed, empty_weeks)
        read = Brote.read_bulletin(file)
        for (year, cases) in truth.drawn["23"]
            seen = read.provinces["23"].years[year]
            @test seen == cases[1:length(seen)] && !any(>(0), cases[length(seen)+1:end])
        end
        @test all(c -> c.ok, Brote.verify(read))
    end
end

@testset "el eje dice qué semana es cada marca" begin
    axis(weeks, slots = eachindex(weeks)) =
        Brote.read_week_axis([Word(string(w), 8.0s, 100.0, 8.0s + 4, 105.0) for (w, s) in zip(weeks, slots)], "prueba")
    @test axis(1:53).weeks == 1:53
    @test axis([1:48; 50:52]).weeks[48:51] == [48, 50, 51, 52]
    # Con una etiqueta cada dos semanas, las del medio se deducen.
    @test axis(2:2:52, 2:2:52).weeks == 1:53
    # Una etiqueta que no se pudo leer deja su hueco: no es una semana que falte.
    @test axis([1:9; 11:52], [1:9; 11:52]).weeks[10] == 10
    # Falta la 49 o la 50, y con etiquetas salteadas no se puede saber cuál.
    @test_throws ChartError axis([2:2:48; 51; 53], 2:2:52)
    @test_throws ChartError axis([1:9; 11:52], [1:9; 14:55])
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
    axis = WeekAxis(10.0, 10.0, 1:53, 200.0)
    line = Mark[Stroke((0x01, 0x02, 0x03), 2.0, false, [Point(10, 100), Point(40, 70)])]
    heights = Brote.week_heights(line, axis, "prueba")
    @test sort(collect(keys(heights))) == [1, 2, 3, 4]
    @test heights[2] ≈ 90
    crossed = [line; Mark[Shape((0x01, 0x02, 0x03), 18.0, 48.0, 22.0, 52.0, true)]]
    # Si el eje se salta la semana 3, la recta pasa por 1, 2, 4 y 5, y la 3 queda sin casos.
    jumping = Brote.week_heights(line, WeekAxis(10.0, 10.0, [1, 2, 4, 5], 200.0), "prueba")
    @test sort(collect(keys(jumping))) == [1, 2, 4, 5] && jumping[4] ≈ 80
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
