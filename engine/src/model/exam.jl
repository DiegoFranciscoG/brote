# El examen: en cada semana del pasado, predecir con lo que se sabía entonces y comparar con lo que pasó.

"Una predicción calificada."
struct Graded
    origin::Int
    horizon::Int
    province::Int
    observed::Int
    central::Float64
    score::Float64
    "Puntajes de las reglas simples, en el orden de `SIMPLE_RULES`."
    simple::NTuple{2,Float64}
    inside50::Bool
    inside90::Bool
end

const SIMPLE_RULES = ("ultima", "promedio")

"Compara una predicción, y las de las reglas simples, con lo que pasó `h` semanas después."
function grade(s::CaseSeries, h, i, origin, q, simple)
    observed = s.cases[i, origin+h]
    return Graded(origin, h, i, observed, q[MEDIAN], relative_score(q, observed), map(o -> relative_score(o, observed), simple),
        covers(q, observed, 0.5), covers(q, observed, 0.9))
end

"""
Predice cada semana desde `from` como si fuera la actual. Las reglas se vuelven a aprender en cada
una, así que ninguna predicción vio su respuesta.
"""
function exam(s::CaseSeries; from::EpiWeek = EpiWeek(s.start.year + 2, 1), every = 1)
    origins = index_of(s, from):every:length(s)-1
    panel = Panel(s)
    results = [Graded[] for _ in origins]
    Threads.@threads for k in eachindex(origins)
        origin = origins[k]
        profile = seasonal_profile(until(s, origin))
        for h in HORIZONS
            origin + h <= length(s) || continue
            rule = fit_rule(panel, profile, origin, h)
            simple = map(name -> fit_simple(name, panel, origin, h), SIMPLE_RULES)
            for i in axes(s.cases, 1)
                push!(results[k], grade(s, h, i, origin, predict(rule, panel, profile, i, origin),
                    map(r -> predict(r, panel, i, origin), simple)))
            end
        end
    end
    return reduce(vcat, results)
end

"""
El mismo examen con los números que había en ese momento. Para cada gaceta guardada se arma la serie como
se veía entonces, se completa el atraso solo con las gacetas anteriores y se predice. La regla simple
repite lo que decía esa gaceta, que es lo que haría cualquiera.
"""
function field_exam(s::CaseSeries, reports::Vector{Report})
    graded = Graded[]
    for r in reports
        share = missing_share(reports, r.week)
        all(==(1), share) && continue
        seen = as_reported(s, r)
        origin = length(seen)
        raw, panel = Panel(seen), Panel(complete(seen, share))
        profile = seasonal_profile(panel.series)
        for h in HORIZONS
            origin + h <= length(s) - SETTLED || continue
            rule = fit_rule(panel, profile, origin, h)
            simple = map(name -> fit_simple(name, raw, origin, h), SIMPLE_RULES)
            for i in axes(s.cases, 1)
                drawn(r, i) || continue
                push!(graded, grade(s, h, i, origin, predict(rule, panel, profile, i, origin),
                    map(rule -> predict(rule, raw, i, origin), simple)))
            end
        end
    end
    return graded
end

"Resultado del examen para una distancia en semanas."
struct Verdict
    horizon::Int
    predictions::Int
    "Cuántas semanas distintas se usaron como punto de partida."
    origins::Int
    "Error del cálculo y de la mejor regla simple. 0,25 es equivocarse más o menos en una cuarta parte."
    score::Float64
    simple_score::Float64
    simple_name::String
    "Cuánto menos se equivoca el cálculo, y entre qué valores está con 95 % de confianza."
    gain::Float64
    gain_low::Float64
    gain_high::Float64
    inside50::Float64
    inside90::Float64
end

"¿Se publica? Solo si la ventaja es de verdad: el peor caso razonable también es una ventaja."
publishable(v::Verdict) = v.gain_low > 0

"""
Distancias que se publican: las que pasan el examen largo y no pierden en el de campo. Al de campo no se
le pide un margen porque son pocas gacetas; basta con que la regla simple no haya acertado más.
"""
function approved(verdicts::Vector{Verdict}, field::Vector{Verdict})
    lost = Set(v.horizon for v in field if v.gain <= 0)
    return filter(v -> publishable(v) && !(v.horizon in lost), verdicts)
end

"""
Compara contra la regla simple que mejor salió, o contra `rival` si se pide una. El margen de la ventaja se calcula sorteando
trimestres enteros, porque las semanas seguidas se parecen y contarlas sueltas engañaría.
"""
function judge(graded::Vector{Graded}; rival = nothing, block = 13, draws = 2000, rng = Xoshiro(2026))
    verdicts = Verdict[]
    for h in HORIZONS
        rows = filter(g -> g.horizon == h, graded)
        isempty(rows) && continue
        means = [mean(g.simple[k] for g in rows) for k in eachindex(SIMPLE_RULES)]
        chosen = rival === nothing ? argmin(means) : findfirst(==(rival), SIMPLE_RULES)
        first_origin = minimum(g.origin for g in rows)
        blocks = Dict{Int,Tuple{Float64,Float64}}()
        for g in rows
            b = (g.origin - first_origin) ÷ block
            mine, theirs = get(blocks, b, (0.0, 0.0))
            blocks[b] = (mine + g.score, theirs + g.simple[chosen])
        end
        sums = [blocks[b] for b in sort!(collect(keys(blocks)))]
        gains = map(1:draws) do _
            sample = rand(rng, sums, length(sums))
            1 - sum(first, sample) / sum(last, sample)
        end
        push!(verdicts, Verdict(h, length(rows), length(unique(g.origin for g in rows)), mean(g.score for g in rows), means[chosen], SIMPLE_RULES[chosen],
            1 - sum(first, sums) / sum(last, sums), quantile(gains, 0.025), quantile(gains, 0.975),
            mean(g.inside50 for g in rows), mean(g.inside90 for g in rows)))
    end
    return verdicts
end

"""
Ventaja en cada provincia contra la misma regla simple, sumando todas las distancias. El promedio del
país esconde que en unas acierta mucho más que la regla y en otras menos.
"""
function judge_provinces(graded::Vector{Graded}, verdicts::Vector{Verdict})
    rival = Dict(v.horizon => findfirst(==(v.simple_name), SIMPLE_RULES) for v in verdicts)
    return map(sort!(unique(g.province for g in graded))) do i
        rows = filter(g -> g.province == i, graded)
        mine, theirs = sum(g.score for g in rows), sum(g.simple[rival[g.horizon]] for g in rows)
        # Una provincia que siempre estuvo en cero no tiene error que mejorar.
        (; province = i, predictions = length(rows), gain = theirs > 0 ? 1 - mine / theirs : 0.0)
    end
end
