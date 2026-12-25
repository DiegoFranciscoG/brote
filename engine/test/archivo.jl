using Brote: Archive

fresh_archive() = Archive(mktempdir())
scalar(connection, query) = Brote.first_value(connection, query)

@testset "la base de vigilancia corrige 2021 y comprueba los demás años" begin
    connection = Brote.open_store(fresh_archive())
    Brote.record!(connection, BULLETIN; url = "x", sha256 = "y")
    file = joinpath(mktempdir(), "base.csv")
    open(file, "w") do io
        println(io, "Año,Semana,Cod_Provincia,Total_casos")
        println(io, "2021,10,'13,700\n2021,10,'13,77\n2021,11,'90,5")
        foreach(((w, n),) -> println(io, "2023,", w, ",'13,", n), enumerate(TRUTH.drawn["13"][2023]))
    end
    checked = Brote.import_registry!(connection, file)
    @test scalar(connection, "SELECT cases FROM case_week WHERE code = '13' AND year = 2021 AND week = 10") == 777
    # En el país cuenta también lo que no tiene provincia.
    @test scalar(connection, "SELECT cases FROM case_week WHERE code = '00' AND year = 2021 AND week = 11") == 5
    # Lo leído de la gaceta se conserva tal cual, y los demás años no se tocan.
    @test scalar(connection, "SELECT cases FROM weekly_case WHERE code = '13' AND year = 2021 AND week = 10") == TRUTH.drawn["13"][2021][10]
    @test scalar(connection, "SELECT count(*) FROM case_week WHERE year <> 2021 AND source = 'base'") == 0
    @test only(checked).year == 2023 && 52 <= only(checked).equal <= only(checked).compared
end

@testset "lo que se guarda se vuelve a leer igual" begin
    archive = fresh_archive()
    connection = Brote.open_store(archive)
    @test Brote.latest_bulletin(connection) === nothing
    Brote.record!(connection, BULLETIN; url = "https://ejemplo.test/a.pdf", sha256 = "abc")
    Brote.save_store(connection, archive)
    again = Brote.open_store(archive)
    @test Brote.latest_bulletin(again) == EpiWeek(2026, 49)
    @test Brote.has_bulletin(again, EpiWeek(2026, 49)) && !Brote.has_bulletin(again, EpiWeek(2026, 48))
    @test scalar(again, "SELECT sum(cases)::INTEGER FROM weekly_case WHERE code = '13' AND year = 2024") == sum(TRUTH.drawn["13"][2024])
    before = read(joinpath(archive.dir, "weekly_case.csv"))
    Brote.save_store(again, archive)
    @test read(joinpath(archive.dir, "weekly_case.csv")) == before
end

@testset "una gaceta que no cuadra no toca nada" begin
    connection = Brote.open_store(fresh_archive())
    error = try
        Brote.record!(connection, Brote.read_bulletin(joinpath(WORK, "alterada.pdf")); url = "x", sha256 = "y")
    catch e
        e
    end
    @test error isa Brote.UnverifiedBulletin
    @test occursin("no cuadra", sprint(showerror, error))
    @test scalar(connection, "SELECT count(*) FROM weekly_case") == 0
end

@testset "guarda cuánto cambió cada semana, y una gaceta vieja no pisa a la nueva" begin
    connection = Brote.open_store(fresh_archive())
    Brote.record!(connection, BULLETIN; url = "x", sha256 = "nueva")
    older = joinpath(WORK, "anterior.pdf")
    write_pdf(older; seed = 3, week = 45)
    Brote.record!(connection, Brote.read_bulletin(older); url = "x", sha256 = "vieja")
    @test Brote.latest_bulletin(connection) == EpiWeek(2026, 49)
    @test scalar(connection, "SELECT cases FROM weekly_case WHERE code = '13' AND year = 2026 AND week = 20") == TRUTH.drawn["13"][2026][20]
    @test scalar(connection, "SELECT count(*) FROM revision WHERE bulletin_week = 45 AND year < 2026") == 0
    @test scalar(connection, "SELECT count(*) FROM revision WHERE bulletin_week = 45") > 0
end

@testset "guarda siempre las últimas semanas de cada gaceta, para medir el atraso" begin
    connection = Brote.open_store(fresh_archive())
    Brote.record!(connection, BULLETIN; url = "x", sha256 = "nueva")
    # La misma gaceta otra vez: nada cambió, y aun así sus últimas semanas quedan.
    DBInterface.execute(connection, "DELETE FROM revision")
    Brote.record!(connection, BULLETIN; url = "x", sha256 = "nueva")
    codes = sort!(collect(keys(TRUTH.drawn)))
    report = only(Brote.load_reports(connection, codes))
    @test report.week == EpiWeek(2026, 49) && all(i -> Brote.drawn(report, i), eachindex(codes))
    @test report.recent[1, :] == reverse(TRUTH.drawn[codes[1]][2026][end-Brote.DELAYS:end])
    # Una gaceta de enero trae semanas de dos años, y falta la curva de una provincia.
    DBInterface.execute(connection, "DELETE FROM revision")
    for ago in 0:Brote.DELAYS
        w = EpiWeek(2027, 2) - ago
        DBInterface.execute(connection, "INSERT INTO revision VALUES (2027, 2, ?, ?, ?, ?)", (codes[1], w.year, w.week, 100 + ago))
    end
    january = only(Brote.load_reports(connection, codes))
    @test january.recent[1, :] == 100:100+Brote.DELAYS
    @test Brote.drawn(january, 1) && !Brote.drawn(january, 2)
end
