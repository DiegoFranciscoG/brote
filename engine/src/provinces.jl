# Las 24 provincias: código del INEC, nombre para mostrar y cómo las escribe la gaceta.

struct Province
    code::String
    name::String
    region::String
end

const PROVINCES = [
    Province("01", "Azuay", "sierra"),
    Province("02", "Bolívar", "sierra"),
    Province("03", "Cañar", "sierra"),
    Province("04", "Carchi", "sierra"),
    Province("05", "Cotopaxi", "sierra"),
    Province("06", "Chimborazo", "sierra"),
    Province("07", "El Oro", "costa"),
    Province("08", "Esmeraldas", "costa"),
    Province("09", "Guayas", "costa"),
    Province("10", "Imbabura", "sierra"),
    Province("11", "Loja", "sierra"),
    Province("12", "Los Ríos", "costa"),
    Province("13", "Manabí", "costa"),
    Province("14", "Morona Santiago", "amazonia"),
    Province("15", "Napo", "amazonia"),
    Province("16", "Pastaza", "amazonia"),
    Province("17", "Pichincha", "sierra"),
    Province("18", "Tungurahua", "sierra"),
    Province("19", "Zamora Chinchipe", "amazonia"),
    Province("20", "Galápagos", "insular"),
    Province("21", "Sucumbíos", "amazonia"),
    Province("22", "Orellana", "amazonia"),
    Province("23", "Santo Domingo", "costa"),
    Province("24", "Santa Elena", "costa"),
]

"Sin tildes, sin signos y en mayúsculas, para comparar nombres escritos de maneras distintas."
function plain(text::AbstractString)
    folded = replace(uppercase(text), 'Á' => 'A', 'É' => 'E', 'Í' => 'I', 'Ó' => 'O', 'Ú' => 'U', 'Ü' => 'U', 'Ñ' => 'N')
    return strip(replace(folded, r"[^A-Z0-9]+" => " "))
end

"Provincia con la que empieza un texto, o `nothing`. «SANTO DOMINGO DE LOS TSACHILAS» también vale."
function find_province(text::AbstractString)
    target = plain(text)
    hits = [p for p in PROVINCES if target == plain(p.name) || startswith(target, plain(p.name) * " ")]
    return isempty(hits) ? nothing : argmax(p -> length(p.name), hits)
end

province(code::AbstractString) = PROVINCES[findfirst(p -> p.code == code, PROVINCES)]
