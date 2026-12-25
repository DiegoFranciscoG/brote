"""
Lee las gacetas de dengue del Ministerio de Salud Pública del Ecuador, las convierte en datos abiertos
y calcula qué viene en las próximas semanas en cada provincia.
"""
module Brote

using Dates, LinearAlgebra, Random, Statistics
using DuckDB, SHA

include("calendar.jl")
include("provinces.jl")
include("pdf/drawing.jl")
include("pdf/charts.jl")
include("pdf/bulletin.jl")
include("series.jl")
include("model/score.jl")
include("model/forecast.jl")
include("model/delay.jl")
include("model/exam.jl")
include("store.jl")
include("sources.jl")
include("publish.jl")
include("cli.jl")

end
