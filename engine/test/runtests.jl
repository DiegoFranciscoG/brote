# Todas las gacetas de estas pruebas son inventadas; ver `gaceta_de_prueba.jl`.
#   julia --project=engine -t auto -e 'using Pkg; Pkg.test()'

using Test, Brote, Dates, DuckDB
using Brote: EpiWeek, first_day, last_day, weeks_in_year

include("gaceta_de_prueba.jl")
using .GacetaDePrueba: write_pdf

const WORK = mktempdir()
const FILE = joinpath(WORK, "gaceta.pdf")
const TRUTH = write_pdf(FILE)

@testset "brote" begin
    @testset "$group" for group in ("calendario", "lector", "modelo", "archivo", "fuentes", "publicacion")
        include("$group.jl")
    end
end
