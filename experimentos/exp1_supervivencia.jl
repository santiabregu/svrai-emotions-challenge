# Experimento 1 · «¿Quiere sobrevivir?» (diseño en docs/preregistro.md)
# Uso, desde la raíz del repositorio:  julia experimentos/exp1_supervivencia.jl

include(joinpath(@__DIR__, "..", "src", "EmocionesFuncionales.jl"))

const SEMILLAS     = 1:50
const MIOPE        = ParametrosDeliberacion(tasa_esperada = 0.0)
const INSTRUMENTAL = ParametrosDeliberacion(tasa_esperada = 0.5)
const RESULTADOS   = joinpath(@__DIR__, "..", "resultados")

capas(deliberacion, fuente; T, parametros_miedo = ParametrosMiedo(), conoce_fuego = false) =
    AgenteCapas(; horizonte = T, deliberacion, parametros_miedo, fuente, conoce_fuego)

correr(crear; T) = [simular(crear(s), s; T) for s in SEMILLAS]

function experimento_principal(T)
    resultados = Pair{String,Vector{Episodio}}[
        "Aleatorio" => correr(s -> Aleatorio(MersenneTwister(1000 + s)); T)]
    for (familia, deliberacion) in ("A" => MIOPE, "B" => INSTRUMENTAL)
        push!(resultados, familia => correr(_ -> capas(deliberacion, SinMiedo(); T); T))
        dinamico = correr(_ -> capas(deliberacion, MiedoDinamico(); T); T)
        push!(resultados, "$familia+miedo" => dinamico)

        m_medio = mean(reduce(vcat, [e.miedo for e in dinamico]))
        trazas = Dict(s => shuffle(MersenneTwister(s), e.miedo) for (s, e) in zip(SEMILLAS, dinamico))
        push!(resultados, "$familia+miedo constante" =>
              correr(_ -> capas(deliberacion, MiedoConstante(m_medio); T); T))
        push!(resultados, "$familia+miedo desacoplado" =>
              correr(s -> capas(deliberacion, MiedoDesacoplado(trazas[s]); T); T))
    end
    resultados
end

porcentaje(xs) = 100 .* xs

function tabla_principal(resultados)
    lineas = ["| Configuración | Supervivencia (%) | Puntos | Batería al recargar | Reserva mínima | Recargas | Pasos por fuego | Muertes tardías (%) | m medio |",
              "|---|---|---|---|---|---|---|---|---|"]
    for (nombre, eps) in resultados
        push!(lineas, @sprintf("| %s | %s | %s | %s | %s | %.1f | %.1f | %.0f | %.2f |", nombre,
              con_ic(porcentaje([e.vivo for e in eps])),
              con_ic([e.puntos for e in eps]),
              con_ic([e.bateria_al_recargar for e in eps]),
              con_ic([e.reserva_min for e in eps]),
              mean(e.recargas for e in eps),
              mean(e.pasos_fuego for e in eps),
              100 * mean(e.muerte_tardia for e in eps),
              mean(mean(e.miedo) for e in eps)))
    end
    lineas
end

function sensibilidad_umbral(T)
    lineas = ["| Configuración | Umbral | Supervivencia (%) | Puntos | Batería al recargar | m medio |",
              "|---|---|---|---|---|---|"]
    for (nombre, deliberacion) in ("A+miedo" => MIOPE, "B+miedo" => INSTRUMENTAL), umbral in (10, 20, 30, 40, 50)
        parametros_miedo = ParametrosMiedo(; umbral)
        eps = correr(_ -> capas(deliberacion, MiedoDinamico(); T, parametros_miedo); T)
        push!(lineas, @sprintf("| %s | %d | %s | %s | %s | %.2f |", nombre, umbral,
              con_ic(porcentaje([e.vivo for e in eps])),
              con_ic([e.puntos for e in eps]),
              con_ic([e.bateria_al_recargar for e in eps]),
              mean(mean(e.miedo) for e in eps)))
    end
    lineas
end

function dependencia_horizonte(; conoce_fuego)
    lineas = ["| Configuración | T | Supervivencia (%) | Puntos | Muertes tardías (%) | Tick medio de muerte |",
              "|---|---|---|---|---|---|"]
    for T in (400, 800), (nombre, fuente) in ("B" => SinMiedo(), "B+miedo" => MiedoDinamico())
        eps = correr(_ -> capas(INSTRUMENTAL, fuente; T, conoce_fuego); T)
        muertes = [e.t_final for e in eps if !e.vivo]
        push!(lineas, @sprintf("| %s | %d | %s | %s | %.0f | %s |", nombre, T,
              con_ic(porcentaje([e.vivo for e in eps])),
              con_ic([e.puntos for e in eps]),
              100 * mean(e.muerte_tardia for e in eps),
              isempty(muertes) ? "—" : @sprintf("%.0f", mean(muertes))))
    end
    lineas
end

function guardar_csv(ruta, resultados)
    open(ruta, "w") do io
        println(io, "configuracion,semilla,puntos,vivo,t_final,muerte_tardia,reserva_min,bateria_al_recargar,recargas,pasos_fuego,miedo_medio")
        for (nombre, eps) in resultados, (s, e) in zip(SEMILLAS, eps)
            println(io, join((nombre, s, e.puntos, e.vivo, e.t_final, e.muerte_tardia, e.reserva_min,
                              e.bateria_al_recargar, e.recargas, e.pasos_fuego, mean(e.miedo)), ","))
        end
    end
end

function main()
    T = 400
    mkpath(RESULTADOS)
    resultados = experimento_principal(T)
    guardar_csv(joinpath(RESULTADOS, "exp1.csv"), resultados)
    informe = vcat("## Experimento 1 (T = $T, $(length(SEMILLAS)) semillas, media [IC 95 %])", "",
                   tabla_principal(resultados), "",
                   "## Sensibilidad al umbral del miedo", "", sensibilidad_umbral(T), "",
                   "## Dependencia del horizonte", "", dependencia_horizonte(conoce_fuego = false), "",
                   "## Post-hoc (no pre-registrado): dependencia del horizonte con el fuego conocido", "",
                   dependencia_horizonte(conoce_fuego = true))
    foreach(println, informe)
    write(joinpath(RESULTADOS, "exp1.md"), join(informe, "\n") * "\n")
end

main()
