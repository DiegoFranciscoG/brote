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
                observed = s.cases[i, origin+h]
                q = predict(rule, panel, profile, i, origin)
                others = map(r -> relative_score(predict(r, panel, i, origin), observed), simple)
                push!(results[k], Graded(origin, h, i, observed, q[MEDIAN], relative_score(q, observed), others,
                    covers(q, observed, 0.5), covers(q, observed, 0.9)))
            end
        end
    end
    return reduce(vcat, results)
end

"Resultado del examen para una distancia en semanas."
struct Verdict
    horizon::Int
    predictions::Int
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
Compara contra la regla simple que mejor salió. El margen de la ventaja se calcula sorteando
trimestres enteros, porque las semanas seguidas se parecen y contarlas sueltas engañaría.
"""
function judge(graded::Vector{Graded}; block = 13, draws = 2000, rng = Xoshiro(2026))
    verdicts = Verdict[]
    for h in HORIZONS
        rows = filter(g -> g.horizon == h, graded)
        isempty(rows) && continue
        means = [mean(g.simple[k] for g in rows) for k in eachindex(SIMPLE_RULES)]
        rival = argmin(means)
        first_origin = minimum(g.origin for g in rows)
        blocks = Dict{Int,Tuple{Float64,Float64}}()
        for g in rows
            b = (g.origin - first_origin) ÷ block
            mine, theirs = get(blocks, b, (0.0, 0.0))
            blocks[b] = (mine + g.score, theirs + g.simple[rival])
        end
        sums = [blocks[b] for b in sort!(collect(keys(blocks)))]
        gains = map(1:draws) do _
            sample = rand(rng, sums, length(sums))
            1 - sum(first, sample) / sum(last, sample)
        end
        push!(verdicts, Verdict(h, length(rows), mean(g.score for g in rows), means[rival], SIMPLE_RULES[rival],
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
