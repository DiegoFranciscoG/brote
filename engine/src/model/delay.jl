# El atraso. Una semana recién publicada no está completa: los hospitales siguen reportando, y cada
# gaceta la muestra más alta que la anterior. Al comparar gacetas seguidas se mide cuánto le falta.

"Semanas que todavía se corrigen. A las doce, lo que falta es menos de uno de cada cien casos."
const DELAYS = 12
"Pares de gacetas seguidas que hacen falta para creerle a la medida."
const ENOUGH_PAIRS = 4
"Solo cuentan las gacetas de los últimos seis meses, por si el Ministerio cambia su forma de reportar."
const RECENT_REPORTS = 26
"Semanas que hay que esperar para calificar: antes, el número con que se compara también está incompleto."
const SETTLED = 4

"""
Lo que dijo una gaceta de sus últimas semanas. Una fila por provincia, y la columna `k` es la semana que
terminó `k - 1` semanas antes. Un -1 dice que esa gaceta no trajo la curva de la provincia.
"""
struct Report
    week::EpiWeek
    recent::Matrix{Int}
end

drawn(r::Report, i) = all(>=(0), @view r.recent[i, :])

"""
Por cuánto hay que multiplicar cada una de las últimas semanas para llegar a lo que tendrá al final. La
primera es la recién publicada. Solo usa gacetas de `upto` o anteriores; si son pocas, no corrige nada.
"""
function missing_share(reports::Vector{Report}, upto::EpiWeek)
    known = Dict(r.week => r.recent for r in reports if upto - RECENT_REPORTS < r.week <= upto)
    pairs = [(known[w], known[w+1]) for w in sort!(collect(keys(known))) if haskey(known, w + 1)]
    length(pairs) < ENOUGH_PAIRS && return ones(DELAYS)
    growth = map(1:DELAYS) do k
        before = after = 0
        for (old, new) in pairs, i in axes(old, 1)
            (old[i, k] < 0 || new[i, k+1] < 0) && continue
            before += old[i, k]
            after += new[i, k+1]
        end
        before > 0 ? after / before : 1.0
    end
    return reverse!(cumprod(reverse!(growth)))
end

"La serie con sus últimas semanas como quedarían cuando terminen de contarse."
function complete(s::CaseSeries, share)
    cases = copy(s.cases)
    for (k, factor) in enumerate(share), i in axes(cases, 1)
        cases[i, end-k+1] = round(Int, cases[i, end-k+1] * factor)
    end
    return CaseSeries(s.codes, s.start, cases)
end

"La serie como la mostraba una gaceta, antes de las correcciones que vinieron después."
function as_reported(s::CaseSeries, r::Report)
    seen = until(s, index_of(s, r.week))
    for i in axes(seen.cases, 1)
        drawn(r, i) && (seen.cases[i, end-DELAYS:end] = reverse(r.recent[i, :]))
    end
    return seen
end
