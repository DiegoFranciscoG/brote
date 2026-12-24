# Semanas epidemiológicas: empiezan en domingo, y la 1 es la que tiene al menos cuatro días en enero.
# Es la regla de la OPS y la que usa el Ministerio.


"Domingo en que empieza la semana 1 de un año."
function first_epi_day(year::Integer)
    fourth = Date(year, 1, 4)
    return fourth - Day(dayofweek(fourth) % 7)
end

weeks_in_year(year::Integer) = Dates.value(first_epi_day(year + 1) - first_epi_day(year)) ÷ 7

"Un par año y semana epidemiológica. Se puede ordenar, sumar y restar."
struct EpiWeek
    year::Int
    week::Int
    function EpiWeek(year, week)
        1 <= week <= weeks_in_year(year) || throw(ArgumentError("$year no tiene semana $week"))
        return new(year, week)
    end
end

function EpiWeek(day::Date)
    year = Dates.year(day)
    day >= first_epi_day(year + 1) && (year += 1)
    day < first_epi_day(year) && (year -= 1)
    return EpiWeek(year, Dates.value(day - first_epi_day(year)) ÷ 7 + 1)
end

first_day(w::EpiWeek) = first_epi_day(w.year) + Week(w.week - 1)
last_day(w::EpiWeek) = first_day(w) + Day(6)

Base.isless(a::EpiWeek, b::EpiWeek) = isless((a.year, a.week), (b.year, b.week))
Base.:+(w::EpiWeek, n::Integer) = EpiWeek(first_day(w) + Week(n))
Base.:-(w::EpiWeek, n::Integer) = w + (-n)
Base.:-(a::EpiWeek, b::EpiWeek) = Dates.value(first_day(a) - first_day(b)) ÷ 7
Base.show(io::IO, w::EpiWeek) = print(io, w.year, "-S", lpad(w.week, 2, '0'))
