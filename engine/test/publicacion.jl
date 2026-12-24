json(value) = sprint(Brote.write_json, value)

@testset "escribe JSON válido" begin
    @test json((a = 1, b = nothing, c = [1.5, NaN], d = "uno \"dos\"\n")) == "{\"a\":1,\"b\":null,\"c\":[1.5,null],\"d\":\"uno \\\"dos\\\"\\n\"}"
    @test json(Dict(2026 => [1], 2025 => Int[])) == "{\"2025\":[],\"2026\":[1]}"
    @test json(DateTime(2026, 12, 24, 10)) == "\"2026-12-24T10:00:00Z\""
    @test json("\x01") == "\"\\u0001\""
end

@testset "publica todo lo que usa la página" begin
    connection = Brote.open_store(Brote.Archive(mktempdir()))
    Brote.record!(connection, BULLETIN; url = "x", sha256 = "y")
    Brote.forecast!(connection)
    target = mktempdir()
    data = Brote.publish(connection, target; checked_at = DateTime(2026, 12, 24, 10))
    @test data.bulletin.week == 49 && data.bulletin.cases == sum(TRUTH.totals)
    @test length(data.provinces) == 24
    drawn = filter(p -> p.weekly !== nothing, data.provinces)
    @test Set(p.code for p in drawn) == Set(keys(TRUTH.drawn))
    # Santo Domingo cerró sin casos y aun así tiene sus 49 semanas.
    @test all(p -> length(p.weekly[2026]) == 49, drawn)
    @test all(p -> length(p.weekly[2021]) == 52, drawn)
    @test all(p -> p.now.state in ("alto", "normal", "bajo", "casi-nada"), drawn)
    count_rows(file) = Brote.first_value(connection, "SELECT count(*) FROM '$(joinpath(target, file))'")
    @test count_rows("dengue-ecuador-semanal.csv") == count_rows("dengue-ecuador-semanal.parquet") > 1000
end

@testset "no publica pronóstico de lo que no le gana a la regla simple" begin
    connection = Brote.open_store(Brote.Archive(mktempdir()))
    Brote.record!(connection, BULLETIN; url = "x", sha256 = "y")
    verdicts = Brote.forecast!(connection)
    published = Brote.first_value(connection, "SELECT count(DISTINCT (year, week)) FROM forecast")
    @test published == count(Brote.publishable, verdicts)
    # Una provincia que perdió el examen no puede tener pronóstico.
    @test Brote.first_value(connection, "SELECT count(*) FROM exam_province") == length(TRUTH.drawn)
    @test Brote.first_value(connection, "SELECT count(*) FROM forecast JOIN exam_province e USING (code) WHERE e.gain <= 0") == 0
end

@testset "el calendario respeta el formato" begin
    week = EpiWeek(2026, 52)
    p = (name = "Cañar", slug = "canar", forecast = [(year = 2026, week = 52, starts = first_day(week), low50 = 3, high50 = 9)])
    feed = Brote.calendar_feed(p, DateTime(2026, 12, 24, 10); site = "https://ejemplo.test/")
    @test startswith(feed, "BEGIN:VCALENDAR\r\n") && endswith(feed, "END:VCALENDAR\r\n")
    @test all(line -> ncodeunits(line) <= 75, split(feed, "\r\n"))
    @test occursin("DTSTART;VALUE=DATE:20270102", feed)
    unfolded = replace(feed, "\r\n " => "")
    @test occursin("Cañar\\, del 27 dic al 2 ene", unfolded)
    plain = Brote.calendar_feed((; p..., forecast = []), DateTime(2026, 12, 24, 10); site = "https://ejemplo.test/")
    @test occursin("DTSTART;VALUE=DATE:20261226", plain) && occursin("RRULE:FREQ=WEEKLY;BYDAY=SA", plain)
    @test count("BEGIN:VEVENT", plain) == 1
end
