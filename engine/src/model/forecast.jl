# El cálculo. Una regresión lineal en escala logarítmica, que corrige el nivel reciente de cada
# provincia con lo que viene pasando en ella, en sus vecinas y en esta época de otros años.

"Semanas hacia adelante que se predicen."
const HORIZONS = 1:6
"Semanas de historia que hacen falta para la primera fila de entrenamiento."
const WARMUP = 13
"A los dos años, una semana vieja enseña la mitad que una reciente."
const HALF_LIFE = 104
"Con este nivel de casos por semana, un crecimiento ya vale la mitad de lo que valdría con miles."
const TRUSTED_LEVEL = 8

region_index(code) = findfirst(==(province(code).region), ("sierra", "costa", "amazonia", "insular"))

"Promedio de las tres últimas semanas: el nivel del que parte todo."
level(cases, i, t) = (cases[i, t] + cases[i, max(1, t - 1)] + cases[i, max(1, t - 2)]) / 3

"""
Perfil de la época del año por región: cuánto más alta o más baja que el promedio suele ser cada
semana. Solo usa años completos, y se suaviza con las semanas de alrededor.
"""
function seasonal_profile(s::CaseSeries)
    profile = zeros(4, 53)
    first_year = s.start.year
    complete = [y for y in first_year:last_week(s).year if index_of(s, EpiWeek(y, weeks_in_year(y))) <= length(s)]
    isempty(complete) && return profile
    regions = region_index.(s.codes)
    weights = (1, 2, 3, 4, 3, 2, 1) ./ 16
    for r in unique(regions)
        rows = findall(==(r), regions)
        raw = zeros(52)
        for y in complete
            yearly = [log(1 + sum(s.cases[rows, index_of(s, EpiWeek(y, w))])) for w in 1:52]
            raw .+= yearly .- mean(yearly)
        end
        raw ./= length(complete)
        for w in 1:52
            profile[r, w] = sum(weights[d+4] * raw[mod1(w + d, 52)] for d in -3:3)
        end
        profile[r, 53] = profile[r, 52]
    end
    return profile
end

const FEATURE_NAMES = [
    "última semana frente al nivel",
    "última semana frente al nivel, con muchos casos",
    "crecimiento de tres semanas",
    "crecimiento de tres semanas, con muchos casos",
    "crecimiento anterior, con muchos casos",
    "crecimiento del país",
    "crecimiento de su región",
    "nivel frente a su último año",
    "época del año",
    "tamaño del nivel",
]

"""
Señales de una provincia vistas en la semana `t`, para predecir `h` semanas después. Pasar de 2 casos
a 4 es casi siempre azar y pasar de 200 a 400 no: por eso el crecimiento entra dos veces, una tal cual
y otra pesada por cuántos casos lo respaldan.
"""
function features!(row, s::CaseSeries, levels, regions, profile, i, t, h)
    lg(x) = log(x + 0.5)
    own = levels[i, t]
    national_now = national_before = regional_now = regional_before = 0.0
    for j in axes(levels, 1)
        j == i && continue
        national_now += levels[j, t]
        national_before += levels[j, t-3]
        if regions[j] == regions[i]
            regional_now += levels[j, t]
            regional_before += levels[j, t-3]
        end
    end
    national = lg(national_now) - lg(national_before)
    alone = count(==(regions[i]), regions) == 1
    year_mean = mean(@view s.cases[i, max(1, t - 51):t])
    now, target = week_at(s, t).week, week_at(s, t + h).week
    trust = own / (own + TRUSTED_LEVEL)
    jump = lg(s.cases[i, t]) - lg(own)
    growth = lg(own) - lg(levels[i, t-3])
    row[1] = jump
    row[2] = jump * trust
    row[3] = growth
    row[4] = growth * trust
    row[5] = (lg(levels[i, t-3]) - lg(levels[i, t-6])) * trust
    row[6] = national
    row[7] = alone ? national : lg(regional_now) - lg(regional_before)
    row[8] = lg(own) - lg(year_mean)
    row[9] = profile[regions[i], target] - profile[regions[i], now]
    row[10] = lg(own)
    return row
end

"""
Regla para pasar de una señal a un pronóstico con margen. Hay una por cada semana hacia adelante.
`spread_*` dicen cuánto varía el error: con pocos casos, el azar pesa más.
"""
struct Rule
    horizon::Int
    intercept::Float64
    weights::Vector{Float64}
    center::Vector{Float64}
    scale::Vector{Float64}
    spread_floor::Float64
    spread_small::Float64
    "Errores típicos ya vistos, en unidades de `spread`, para cada nivel de `LEVELS`."
    errors::Vector{Float64}
end

spread(floor, small, own) = sqrt(floor + small / (own + 1))

"Varianza del error en función del nivel: `floor + small / (nivel + 1)`, sin dejarse llevar por rarezas."
function fit_spread(residuals, own)
    u = 1 ./ (own .+ 1)
    floor, small = 0.05, 0.5
    for _ in 1:8
        v = floor .+ small .* u
        w = 1 ./ v .^ 2
        squared = min.(residuals .^ 2, 9 .* v)
        A = [sum(w) sum(w .* u); sum(w .* u) sum(w .* u .^ 2)]
        solution = A \ [sum(w .* squared), sum(w .* u .* squared)]
        floor, small = max(solution[1], 0.002), max(solution[2], 0.05)
    end
    return floor, small
end

"Niveles y regiones ya calculados, que se comparten entre semanas de examen."
struct Panel
    series::CaseSeries
    levels::Matrix{Float64}
    regions::Vector{Int}
end
Panel(s::CaseSeries) =
    Panel(s, [level(s.cases, i, t) for i in axes(s.cases, 1), t in 1:length(s)], region_index.(s.codes))

"""
Aprende la regla para `h` semanas con lo que se sabía en la semana `origin`. El futuro no entra: la
última fila de entrenamiento tiene su respuesta en `origin`. `penalty` encoge los pesos hacia cero,
que es la regla simple.
"""
function fit_rule(panel::Panel, profile, origin, h; penalty = 20.0)
    s, levels = panel.series, panel.levels
    weeks = WARMUP:origin-h
    provinces = axes(levels, 1)
    n = length(weeks) * length(provinces)
    X = Matrix{Float64}(undef, length(FEATURE_NAMES), n)
    change, own, memory = (Vector{Float64}(undef, n) for _ in 1:3)
    k = 0
    for t in weeks, i in provinces
        k += 1
        features!(view(X, :, k), s, levels, panel.regions, profile, i, t, h)
        own[k] = levels[i, t]
        change[k] = log(s.cases[i, t+h] + 0.5) - log(own[k] + 0.5)
        memory[k] = 0.5^((origin - h - t) / HALF_LIFE)
    end
    center = vec(mean(X; dims = 2))
    scale = max.(vec(std(X; dims = 2)), 1e-6)
    Z = (X .- center) ./ scale
    floor, small = fit_spread(change, own)
    intercept, weights = 0.0, zeros(length(FEATURE_NAMES))
    for _ in 1:3
        w = memory ./ (floor .+ small ./ (own .+ 1))
        A = [sum(w) (Z*w)'; Z*w Z*(w.*Z')+penalty*I]
        solution = Symmetric(A) \ [dot(w, change); Z * (w .* change)]
        intercept, weights = solution[1], solution[2:end]
        floor, small = fit_spread(change .- intercept .- vec(weights' * Z), own)
    end
    residuals = (change .- intercept .- vec(weights' * Z)) ./ spread.(floor, small, own)
    return Rule(h, intercept, weights, center, scale, floor, small, quantile(residuals, LEVELS))
end

"Valores predichos para cada nivel de `LEVELS`, en casos."
function predict(rule::Rule, panel::Panel, profile, i, origin)
    row = features!(zeros(length(FEATURE_NAMES)), panel.series, panel.levels, panel.regions, profile, i, origin, rule.horizon)
    own = panel.levels[i, origin]
    central = log(own + 0.5) + rule.intercept + dot(rule.weights, (row .- rule.center) ./ rule.scale)
    return from_log(central, spread(rule.spread_floor, rule.spread_small, own), rule.errors)
end

from_log(central, deviation, errors) = max.(exp.(central .+ deviation .* errors) .- 0.5, 0.0)

"""
Reglas que cualquiera puede aplicar sin computadora, con el mismo tipo de margen: repetir la última
semana, o repetir el promedio de las tres últimas. El cálculo tiene que ganarles a las dos.
"""
struct SimpleRule
    name::String
    horizon::Int
    spread_floor::Float64
    spread_small::Float64
    errors::Vector{Float64}
end

simple_base(name, panel, i, t) = name == "ultima" ? Float64(panel.series.cases[i, t]) : panel.levels[i, t]

function fit_simple(name, panel::Panel, origin, h)
    cases, levels = panel.series.cases, panel.levels
    pairs = [(i, t) for t in WARMUP:origin-h for i in axes(levels, 1)]
    own = [levels[i, t] for (i, t) in pairs]
    errors = [log(cases[i, t+h] + 0.5) - log(simple_base(name, panel, i, t) + 0.5) for (i, t) in pairs]
    floor, small = fit_spread(errors, own)
    return SimpleRule(name, h, floor, small, quantile(errors ./ spread.(floor, small, own), LEVELS))
end

function predict(rule::SimpleRule, panel::Panel, i, origin)
    own = panel.levels[i, origin]
    base = simple_base(rule.name, panel, i, origin)
    return from_log(log(base + 0.5), spread(rule.spread_floor, rule.spread_small, own), rule.errors)
end
