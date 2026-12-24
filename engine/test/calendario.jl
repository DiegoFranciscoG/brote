@testset "las semanas empiezan en domingo y la 1 tiene cuatro días de enero" begin
    @test first_day(EpiWeek(2026, 49)) == Date(2026, 12, 6)
    @test last_day(EpiWeek(2026, 49)) == Date(2026, 12, 12)
    @test EpiWeek(Date(2021, 1, 2)) == EpiWeek(2020, 53)
    @test [y for y in 2020:2030 if weeks_in_year(y) == 53] == [2020, 2025]
    for day in Date(2014):Day(1):Date(2032)
        w = EpiWeek(day)
        @test first_day(w) <= day <= last_day(w)
    end
end

@testset "se suman y se restan pasando de año" begin
    @test EpiWeek(2025, 53) + 1 == EpiWeek(2026, 1)
    @test EpiWeek(2026, 1) - EpiWeek(2025, 50) == 4
    @test EpiWeek(2026, 2) - 3 == EpiWeek(2025, 52)
    @test_throws ArgumentError EpiWeek(2026, 53)
    @test string(EpiWeek(2026, 3)) == "2026-S03"
end

@testset "las provincias se reconocen como las escribe el Ministerio" begin
    @test Brote.find_province("MANABÍ").code == "13"
    @test Brote.find_province("Santo Domingo de los Tsáchilas").code == "23"
    @test Brote.find_province("Total") === nothing
    @test length(unique(p.code for p in Brote.PROVINCES)) == 24
end
