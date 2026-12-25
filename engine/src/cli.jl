const HELP = """
brote: lee las gacetas de dengue del Ministerio de Salud y calcula lo que viene.

  actualizar [--anteriores N]   busca gacetas nuevas, las comprueba, las guarda y rehace el pronóstico
  leer ARCHIVO.pdf [--url URL]  lee una gaceta descargada a mano
  comprobar ARCHIVO.pdf         muestra las cuentas de una gaceta sin guardar nada
  calcular                      repite el examen y el pronóstico con los datos guardados
  base ARCHIVO.csv              guarda la base de vigilancia que publicó OBSALUD y la compara con las gacetas
  publicar CARPETA              escribe lo que usa la página: JSON, CSV, Parquet y calendarios

Los datos se leen y se guardan en la carpeta que diga BROTE_DATA, o en data/.
"""

const STATUS_FILE = "last_check.csv"

"Resultado de la última búsqueda, para que la página diga si una semana no se pudo leer."
function write_status(a::Archive, attempts, problem)
    open(path(a, STATUS_FILE), "w") do io
        println(io, "checked_at,problem_week,problem")
        failed = findfirst(t -> !t.ok, attempts)
        week = failed === nothing ? "" : string(attempts[failed].week)
        text = failed === nothing ? something(problem, "") : attempts[failed].message
        println(io, trunc(now(UTC), Second), ',', week, ",\"", replace(first(replace(text, '\n' => ' '), 400), '"' => "'"), '"')
    end
end

function read_status(a::Archive)
    file = path(a, STATUS_FILE)
    isfile(file) || return now(UTC), nothing
    line = readlines(file)[2]
    checked, week, text = split(line, ','; limit = 3)
    text = strip(text, '"')
    return DateTime(checked), isempty(text) ? nothing : (week = isempty(week) ? nothing : String(week), message = String(text))
end

function option(args, name, default)
    i = findfirst(==(name), args)
    return i === nothing || i == length(args) ? default : args[i+1]
end

function show_verdicts(io, verdicts)
    names = Dict("ultima" => "repetir la última semana", "promedio" => "repetir el promedio de tres semanas")
    percent(x) = replace(string(round(100x; digits = 1)), '.' => ',')
    for v in verdicts
        println(io, "  a $(v.horizon) semana$(v.horizon == 1 ? "" : "s"): se equivoca $(percent(v.gain)) % menos que $(names[v.simple_name])",
            " (entre $(percent(v.gain_low)) y $(percent(v.gain_high))); ", publishable(v) ? "se publica" : "no se publica")
    end
end

"Punto de entrada. Devuelve 0 si todo salió bien, 1 si algo no se pudo leer y 2 si la orden está mal."
function main(args; io = stdout, fetch = download_bytes, today = Dates.today())
    isempty(args) && (print(io, HELP); return 2)
    first(args) in ("ayuda", "--help", "-h") && (print(io, HELP); return 0)
    chosen = get(ENV, "BROTE_DATA", "")
    archive = Archive(isempty(chosen) ? joinpath(@__DIR__, "..", "..", "data") : chosen)
    command = first(args)
    if command == "actualizar"
        connection = open_store(archive)
        attempts, listings, problem = update!(connection; today, fetch, backfill = parse(Int, option(args, "--anteriores", "0")))
        isempty(listings) || println(io, "La lista del Ministerio tiene ", length(listings), " gacetas; la última es ", last(listings).week, ".")
        foreach(t -> println(io, t.ok ? "leída  " : "FALLÓ  ", t.week, ": ", t.message), attempts)
        problem === nothing || println(io, "FALLÓ  la lista del Ministerio: ", problem)
        isempty(attempts) && problem === nothing && println(io, "No hay gacetas nuevas.")
        any(t -> t.ok, attempts) && show_verdicts(io, forecast!(connection))
        save_store(connection, archive)
        # Una gaceta vieja que no se dejó leer no cambia lo que muestra la página.
        newest = latest_bulletin(connection)
        write_status(archive, filter(t -> newest === nothing || t.week > newest, attempts), problem)
        return problem === nothing && all(t -> t.ok, attempts) ? 0 : 1
    elseif command in ("leer", "comprobar") && length(args) >= 2
        checks = try
            if command == "comprobar"
                verify(read_bulletin(args[2]; known = known_cases(open_store(archive))))
            else
                connection = open_store(archive)
                checks = record_file!(connection, read(args[2]); url = option(args, "--url", "archivo local"))
                show_verdicts(io, forecast!(connection))
                save_store(connection, archive)
                write_status(archive, Attempt[], nothing)
                checks
            end
        catch e
            e isa Union{PdfError,BulletinError,ChartError,UnverifiedBulletin} || rethrow()
            println(io, sprint(showerror, e))
            return 1
        end
        foreach(c -> println(io, c.ok ? "  sí  " : "  NO  ", c.name, ": ", c.detail), checks)
        return all(c -> c.ok, checks) ? 0 : 1
    elseif command == "calcular"
        connection = open_store(archive)
        show_verdicts(io, forecast!(connection))
        save_store(connection, archive)
        return 0
    elseif command == "base" && length(args) >= 2
        connection = open_store(archive)
        for row in import_registry!(connection, args[2])
            println(io, "  ", row.year, ": ", row.equal, " de ", row.compared, " semanas de provincia idénticas a la gaceta")
        end
        save_store(connection, archive)
        return 0
    elseif command == "publicar" && length(args) >= 2
        checked_at, problem = read_status(archive)
        data = publish(open_store(archive), args[2]; checked_at, problem)
        println(io, "Publicado hasta la semana $(data.bulletin.week) de $(data.bulletin.year) en $(args[2])")
        return 0
    end
    print(io, HELP)
    return 2
end
