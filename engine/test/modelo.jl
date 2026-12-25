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
    verdict(low; horizon = 1, gain = 0.05) = Brote.Verdict(horizon, 10, 5, 0.2, 0.21, "promedio", gain, low, 0.1, 0.5, 0.9)
    @test Brote.publishable(verdict(0.01)) && !Brote.publishable(verdict(-0.01))
    # Con los números de cada semana también hay que ganar. Si aún no hay con qué medirlo, decide el examen largo.
    long = [verdict(0.01), verdict(0.01; horizon = 2), verdict(-0.01; horizon = 3)]
    @test [v.horizon for v in Brote.approved(long, Brote.Verdict[])] == [1, 2]
    @test [v.horizon for v in Brote.approved(long, [verdict(-0.1), verdict(-0.2; horizon = 2, gain = -0.02)])] == [1]
    provinces = Brote.judge_provinces(graded, verdicts)
    @test [p.province for p in provinces] == eachindex(SERIES.codes)
    @test sum(p.predictions for p in provinces) == length(graded)
    # Copiar a la regla simple no es ganarle.
    tied = [Brote.Graded(g.origin, g.horizon, g.province, g.observed, g.central, g.simple[2], (g.simple[2], g.simple[2]), g.inside50, g.inside90) for g in graded]
    ties = Brote.judge(tied; draws = 200)
    @test !any(Brote.publishable, ties)
    @test all(p -> p.gain <= 1e-9, Brote.judge_provinces(tied, ties))
end

# Un país donde cada semana se publica incompleta y se termina de contar en tres: 80 %, 90 %, 95 % y todo.
const COUNTED = (0.8, 0.9, 0.95)
const LARGE = CaseSeries(SERIES.codes, SERIES.start, 1000 .+ 100 .* SERIES.cases)
function published(w::EpiWeek; blank = 0)
    at = Brote.index_of(LARGE, w)
    recent = [round(Int, LARGE.cases[i, at-k] * get(COUNTED, k + 1, 1.0)) for i in eachindex(LARGE.codes), k in 0:Brote.DELAYS]
    blank > 0 && (recent[blank, :] .= -1)
    return Brote.Report(w, recent)
end
const REPORTS = [published(EpiWeek(2026, 49) - k) for k in 20:-1:0]

@testset "el atraso se mide comparando gacetas seguidas" begin
    share = Brote.missing_share(REPORTS, EpiWeek(2026, 49))
    @test share[1:3] ≈ [1 / 0.8, 1 / 0.9, 1 / 0.95] rtol = 1e-3
    @test all(≈(1), share[4:end])
    # Con pocas gacetas no se corrige nada, y las que vinieron después no cuentan.
    @test all(==(1), Brote.missing_share(REPORTS[1:4], EpiWeek(2026, 49)))
    altered = [r.week > EpiWeek(2026, 40) ? Brote.Report(r.week, 9 .* r.recent) : r for r in REPORTS]
    @test Brote.missing_share(altered, EpiWeek(2026, 40)) == Brote.missing_share(REPORTS, EpiWeek(2026, 40))
    # Una provincia sin curva en una gaceta no se cuenta como cero.
    blank = [k == 10 ? published(r.week; blank = 1) : r for (k, r) in enumerate(REPORTS)]
    @test Brote.missing_share(blank, EpiWeek(2026, 49)) ≈ share rtol = 1e-3
    # Pasar de año no corta la cuenta.
    january = [published(EpiWeek(2026, 3) - k) for k in 6:-1:0]
    @test Brote.missing_share(january, EpiWeek(2026, 3))[1] ≈ 1 / 0.8 rtol = 1e-3
end

@testset "completar devuelve lo que se iba a contar y no toca lo viejo" begin
    last_report = REPORTS[end]
    seen = Brote.as_reported(LARGE, last_report)
    @test seen.cases[:, end] == last_report.recent[:, 1] != LARGE.cases[:, end]
    fixed = Brote.complete(seen, Brote.missing_share(REPORTS, last_report.week))
    @test fixed.cases ≈ LARGE.cases rtol = 1e-3
    @test fixed.cases[:, 1:end-Brote.DELAYS] == LARGE.cases[:, 1:end-Brote.DELAYS]
    @test length(Brote.as_reported(LARGE, REPORTS[1])) == length(LARGE) - 20
end

@testset "el examen de campo no ve lo que se supo después" begin
    graded = Brote.field_exam(LARGE, REPORTS)
    # Las cuatro primeras gacetas solo sirven para medir, y las cuatro últimas semanas aún están creciendo.
    @test minimum(g.origin for g in graded) == length(LARGE) - 20 + Brote.ENOUGH_PAIRS
    @test maximum(g.origin + g.horizon for g in graded) == length(LARGE) - Brote.SETTLED
    origin = minimum(g.origin for g in graded)
    later = copy(LARGE.cases)
    later[:, origin+1:end] .*= 3
    other = Brote.field_exam(CaseSeries(LARGE.codes, LARGE.start, later), REPORTS)
    central(all) = [g.central for g in all if g.origin == origin]
    @test central(graded) == central(other)
    @test isempty(Brote.field_exam(LARGE, REPORTS[1:3]))
    @test isempty(Brote.judge(Brote.Graded[]; rival = "promedio"))
end
