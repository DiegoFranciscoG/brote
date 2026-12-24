using Brote: CaseSeries, LEVELS, MEDIAN, Panel

const SERIES = CaseSeries(BULLETIN)

@testset "la matriz pone cada caso en su semana" begin
    @test Brote.last_week(SERIES) == EpiWeek(2026, 49)
    row = findfirst(==("13"), SERIES.codes)
    @test SERIES.cases[row, Brote.index_of(SERIES, EpiWeek(2024, 10))] == TRUTH.drawn["13"][2024][10]
    # La semana 53 que el Ministerio anota en 2021 no existe en el calendario.
    @test weeks_in_year(2021) == 52
end

@testset "el puntaje premia acertar y castiga el margen exagerado" begin
    exact, wide = fill(10.0, length(LEVELS)), collect(range(0, 100; length = length(LEVELS)))
    @test Brote.relative_score(exact, 10) == 0
    @test Brote.relative_score(wide, 10) > 0
    @test Brote.relative_score(exact, 20) > Brote.relative_score(exact, 12)
    @test Brote.covers(wide, 50, 0.5) && !Brote.covers(wide, 99, 0.5)
end

@testset "una predicción no cambia si se altera el futuro" begin
    origin, h = length(SERIES) - 30, 3
    changed = copy(SERIES.cases)
    changed[:, origin+1:end] .*= 50
    other = CaseSeries(SERIES.codes, SERIES.start, changed)
    predicted = map((SERIES, other)) do s
        profile = Brote.seasonal_profile(Brote.until(s, origin))
        panel = Panel(s)
        Brote.predict(Brote.fit_rule(panel, profile, origin, h), panel, profile, 1, origin)
    end
    @test predicted[1] == predicted[2]
end

@testset "los márgenes van en orden y nunca son negativos" begin
    panel, origin = Panel(SERIES), length(SERIES)
    profile = Brote.seasonal_profile(SERIES)
    for h in Brote.HORIZONS, i in eachindex(SERIES.codes)
        q = Brote.predict(Brote.fit_rule(panel, profile, origin, h), panel, profile, i, origin)
        @test issorted(q) && all(>=(0), q) && all(isfinite, q)
        simple = Brote.predict(Brote.fit_simple("promedio", panel, origin, h), panel, i, origin)
        @test issorted(simple) && simple[MEDIAN] < 10_000
    end
end

@testset "solo se publica una ventaja demostrada" begin
    graded = Brote.exam(SERIES; from = EpiWeek(2025, 1), every = 4)
    verdicts = Brote.judge(graded; draws = 200)
    @test length(verdicts) == length(Brote.HORIZONS)
    @test all(v -> v.gain_low <= v.gain <= v.gain_high, verdicts)
    verdict(low) = Brote.Verdict(1, 10, 0.2, 0.21, "promedio", 0.05, low, 0.1, 0.5, 0.9)
    @test Brote.publishable(verdict(0.01)) && !Brote.publishable(verdict(-0.01))
    provinces = Brote.judge_provinces(graded, verdicts)
    @test [p.province for p in provinces] == eachindex(SERIES.codes)
    @test sum(p.predictions for p in provinces) == length(graded)
    # Copiar a la regla simple no es ganarle.
    tied = [Brote.Graded(g.origin, g.horizon, g.province, g.observed, g.central, g.simple[2], (g.simple[2], g.simple[2]), g.inside50, g.inside90) for g in graded]
    ties = Brote.judge(tied; draws = 200)
    @test !any(Brote.publishable, ties)
    @test all(p -> p.gain <= 1e-9, Brote.judge_provinces(tied, ties))
end
