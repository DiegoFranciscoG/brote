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
    # `ticks` son las rayitas: una en el centro de cada marca y otra en cada borde.
    axis(weeks, slots = eachindex(weeks); ticks = Float64[]) =
        Brote.read_week_axis([Word(string(w), 8.0s, 100.0, 8.0s + 4, 105.0) for (w, s) in zip(weeks, slots)],
            Mark[Stroke((0x80, 0x80, 0x80), 0.75, false, [Point(8.0t + 2, 95), Point(8.0t + 2, 92)]) for t in ticks], "prueba")
    @test axis(1:53).weeks == 1:53
    @test axis([1:48; 50:52]).weeks[48:51] == [48, 50, 51, 52]
    # Con una etiqueta cada dos semanas, las del medio se deducen.
    @test axis(2:2:52, 2:2:52).weeks == 1:53
    # Una etiqueta que no se pudo leer deja su hueco: no es una semana que falte.
    @test axis([1:9; 11:52], [1:9; 11:52]).weeks[10] == 10
    # Sin la 1 ni la 2, el eje empieza en la 3: las rayitas dicen que antes no hay nada.
    @test axis(3:53, 1:51; ticks = 0.5:51.5).weeks == 3:53
    # Última etiqueta 52, y una marca más: es la 53. Sin esa marca, el eje termina ahí.
    @test last(axis(2:2:52, 2:2:52; ticks = 0.5:53.5).weeks) == 53
    @test last(axis(2:2:52, 2:2:52; ticks = 0.5:52.5).weeks) == 52
    # Los números más separados que las semanas no son un eje.
    @test_throws ChartError axis([1:9; 11:52], [1:9; 14:55])
end

@testset "si el eje no dice qué semana falta, lo decide lo que ya se sabía" begin
    # Entre la 46 y la 49 hay una sola marca, como en Chimborazo en la gaceta 46 de 2026.
    axis = Brote.number_slots(1:2:49, [2:2:46; 49; 51], -0.5:49.5, x -> 8.0x, 8.0, 100.0)
    @test only(axis.gaps[1:1]).options == [[47], [48]] && axis.weeks[46:48] == [46, 0, 49]
    cases = Dict(2024 => Dict(46 => 3, 48 => 2), 2025 => Dict(47 => 1, 48 => 4))
    past = Dict((2024, 47) => 0, (2024, 48) => 0, (2025, 47) => 0, (2025, 48) => 1)
    known(year, week) = get(past, (year, week), nothing)
    @test Brote.settle(axis, cases, known, "prueba")[47] == 48
    @test_throws ChartError Brote.settle(axis, cases, (_, _) -> nothing, "prueba")
    # Si ningún punto cae ahí, da lo mismo cuál sea.
    @test Brote.settle(axis, Dict(2024 => Dict(46 => 3)), (_, _) -> nothing, "prueba")[46] == 46
end

@testset "un eje con números salteados y semanas que faltan se lee completo" begin
    file = joinpath(WORK, "salteado.pdf")
    truth = write_pdf(file; seed = 12, empty_weeks = [21], every = 2)
    @test_throws Brote.BulletinError Brote.read_bulletin(file)
    known(code, year, week) = code == "23" && year < 2026 && week <= length(truth.drawn["23"][year]) ? truth.drawn["23"][year][week] : nothing
    read = Brote.read_bulletin(file; known)
    for (year, cases) in truth.drawn["23"]
        seen = read.provinces["23"].years[year]
        @test seen == cases[1:length(seen)] && !any(>(0), cases[length(seen)+1:end])
    end
    @test all(c -> c.ok, Brote.verify(read))
end

@testset "la tabla se entiende aunque falte una clase de dengue" begin
    d, g, s, t = "DCSA", "DG", "DSSA", "TOTAL"
    @test Brote.case_columns([d, g, s, d, g, s, d, g, s, d, g, s, t, t]) == Dict(d => [4, 10], g => [5, 11], s => [6, 12])
    # Gacetas 44 y 47 de 2026: nadie tuvo dengue grave en la última semana.
    @test Brote.case_columns([d, g, s, d, g, s, d, s, d, s, t, t]) == Dict(d => [4, 9], g => [5], s => [6, 10])
    # La primera semana del año no hay semanas anteriores.
    @test Brote.case_columns([d, s, d, s, t, t]) == Dict(d => [3], s => [4])
    @test Brote.case_columns([d, g, d, g, t, t]) === nothing
    @test Brote.case_columns([t, t]) === nothing
    file = joinpath(WORK, "sin-graves.pdf")
    truth = write_pdf(file; seed = 3, severe_week = false)
    read = Brote.read_bulletin(file)
    @test [x.cases for x in read.totals] == truth.totals
    @test [x.warning for x in read.totals] == [i % 3 for i in 1:24] && all(x -> x.severe == 0, read.totals)
end

@testset "la escala no se desvía aunque las etiquetas sean de números chicos" begin
    exact(cases) = 1265.92 - 0.9011cases
    heights = exact.([1:15; 40; 92; 147])
    slope, intercept = Brote.sharpen(-1.1112, 1406.7, heights, 30)
    @test maximum(abs.(slope .* heights .+ intercept .- [1:15; 40; 92; 147])) < 1e-6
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
    axis = WeekAxis(10.0, 10.0, collect(1:53), 200.0)
    line = Mark[Stroke((0x01, 0x02, 0x03), 2.0, false, [Point(10, 100), Point(40, 70)])]
    heights = Brote.slot_heights(line, axis, "prueba")
    @test sort(collect(keys(heights))) == [1, 2, 3, 4]
    @test heights[2] ≈ 90
    crossed = [line; Mark[Shape((0x01, 0x02, 0x03), 18.0, 48.0, 22.0, 52.0, true)]]
    @test_throws ChartError Brote.slot_heights(crossed, axis, "prueba")
    @test_throws ChartError Brote.slot_heights(Mark[Stroke((0x01, 0x02, 0x03), 2.0, false, [Point(14.5, 1), Point(20, 1)])], axis, "prueba")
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
