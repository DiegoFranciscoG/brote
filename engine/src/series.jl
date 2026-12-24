# Casos por provincia y semana, en una matriz: una fila por provincia, una columna por semana.

struct CaseSeries
    codes::Vector{String}
    start::EpiWeek
    cases::Matrix{Int}
end

week_at(s::CaseSeries, t::Integer) = s.start + (t - 1)
index_of(s::CaseSeries, w::EpiWeek) = w - s.start + 1
Base.length(s::CaseSeries) = size(s.cases, 2)
last_week(s::CaseSeries) = week_at(s, length(s))

"""
Arma la matriz desde las curvas de una gaceta. Las semanas 53 que el Ministerio anota en años de 52
son los primeros días de enero, que pertenecen a la última semana del año anterior: se dejan fuera.
"""
function CaseSeries(curves::Dict{String,Dict{Int,Vector{Int}}})
    codes = sort!(collect(keys(curves)))
    years = sort!(unique(y for c in values(curves) for y in keys(c)))
    first_week = EpiWeek(first(years), 1)
    latest = maximum(length(curves[c][last(years)]) for c in codes)
    final = EpiWeek(last(years), latest)
    cases = zeros(Int, length(codes), final - first_week + 1)
    for (i, code) in enumerate(codes), (year, weeks) in curves[code], (w, n) in enumerate(weeks)
        w <= weeks_in_year(year) || continue
        cases[i, EpiWeek(year, w)-first_week+1] = n
    end
    return CaseSeries(codes, first_week, cases)
end

CaseSeries(b::Bulletin) = CaseSeries(Dict(code => chart.years for (code, chart) in b.provinces))

"La misma serie, como se habría visto en la semana `t`."
until(s::CaseSeries, t::Integer) = CaseSeries(s.codes, s.start, s.cases[:, 1:t])
