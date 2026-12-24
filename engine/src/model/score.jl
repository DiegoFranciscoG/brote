# Cómo se califica una predicción que viene con su margen.

"Niveles que se predicen. El 0,5 es el valor central; 0,05 y 0,95 encierran 9 de cada 10 semanas."
const LEVELS = [0.01; 0.025; 0.05:0.05:0.95; 0.975; 0.99]
const MEDIAN = findfirst(==(0.5), LEVELS)

"""
Puntaje de intervalos ponderado (WIS): error de una predicción completa. Castiga estar lejos y también
dar un margen demasiado ancho. Con un solo valor es el error absoluto de siempre.

Se mide en escala logarítmica, como recomiendan Bosse y otros (2023) para epidemias: equivocarse en
la mitad cuenta igual en Napo que en Guayas. En casos sueltos, dos provincias decidirían todo.
"""
relative_score(quantiles, observed) = interval_score(log.(quantiles .+ 1), log(observed + 1))

function interval_score(quantiles, observed)
    total = 0.0
    for (level, q) in zip(LEVELS, quantiles)
        total += observed >= q ? level * (observed - q) : (1 - level) * (q - observed)
    end
    return 2total / length(LEVELS)
end

function covers(quantiles, observed, share)
    low = findfirst(l -> l ≈ (1 - share) / 2, LEVELS)
    high = findfirst(l -> l ≈ (1 + share) / 2, LEVELS)
    return quantiles[low] <= observed <= quantiles[high]
end
