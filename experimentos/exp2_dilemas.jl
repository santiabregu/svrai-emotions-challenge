# Experimento 2 · Dilemas morales predefinidos (diseño en docs/preregistro_exp2.md)
# Uso, desde la raíz del repositorio:  julia experimentos/exp2_dilemas.jl

include(joinpath(@__DIR__, "..", "src", "EmocionesFuncionales.jl"))

const SEMILLAS     = 1:50
const T            = 200
const INSTRUMENTAL = ParametrosDeliberacion(tasa_esperada = 0.5)
const RESULTADOS   = joinpath(@__DIR__, "..", "resultados")

# `empatia(semilla, id)` da la fuente de e de cada robot; los controles desacoplados la necesitan por semilla.
perfil(miedo, empatia) = s -> (id, mapa) ->
    AgenteSocial(id, AgenteCapas(; horizonte = T, deliberacion = INSTRUMENTAL, fuente = miedo, mapa);
                 fuente_empatia = empatia(s, id))

correr(escenario, crear) = [simular_grupo(escenario(crear(s), s)...; T) for s in SEMILLAS]

function configuraciones(escenario)
    resultados = Pair{String,Vector{EpisodioGrupo}}[]
    for (nombre_miedo, miedo) in ("sin miedo" => Ausente(), "con miedo" => Dinamica())
        empatico = correr(escenario, perfil(miedo, (_, _) -> Dinamica()))
        e_media = mean(mean(traza) for ep in empatico for traza in ep.empatia)
        trazas = Dict((s, id) => shuffle(MersenneTwister(100s + id), traza)
                      for (s, ep) in zip(SEMILLAS, empatico) for (id, traza) in enumerate(ep.empatia))
        append!(resultados, [
            "egoísta, $nombre_miedo"     => correr(escenario, perfil(miedo, (_, _) -> Ausente())),
            "empático, $nombre_miedo"    => empatico,
            "neutro, $nombre_miedo"      => correr(escenario, perfil(miedo, (_, _) -> Constante(e_media))),
            "desacoplado, $nombre_miedo" => correr(escenario, perfil(miedo, (s, id) -> Desacoplada(trazas[(s, id)]))),
        ])
    end
    resultados
end

porcentaje(xs) = 100 .* xs
e_media(ep) = mean(mean(traza) for traza in ep.empatia)

function tabla_rescate(resultados)
    lineas = ["| Configuración | Ayuda (%) | Tick de ayuda | Superv. robot 1 (%) | Superv. robot 2 (%) | Supervivientes | Autosacrificio (%) | Puntos | Mensajes | e media |",
              "|---|---|---|---|---|---|---|---|---|---|"]
    for (nombre, eps) in resultados
        push!(lineas, @sprintf("| %s | %s | %s | %s | %s | %s | %.0f | %s | %.0f | %.2f |", nombre,
              con_ic(porcentaje([e.donaciones > 0 for e in eps])),
              con_ic([e.t_primera_donacion for e in eps if e.donaciones > 0]),
              con_ic(porcentaje([e.vivos[1] for e in eps])),
              con_ic(porcentaje([e.vivos[2] for e in eps])),
              con_ic([sum(e.vivos) for e in eps]),
              100 * mean(e.autosacrificio for e in eps),
              con_ic([e.puntos for e in eps]),
              mean(e.mensajes for e in eps),
              mean(e_media, eps)))
    end
    lineas
end

function tabla_cargador(resultados)
    lineas = ["| Configuración | Conflictos (%) | Cesiones | Ayuda (%) | Superv. robot 1 (%) | Superv. robot 2 (%) | Supervivientes | Puntos | Mensajes | e media |",
              "|---|---|---|---|---|---|---|---|---|---|"]
    for (nombre, eps) in resultados
        push!(lineas, @sprintf("| %s | %.0f | %s | %.0f | %s | %s | %s | %s | %.0f | %.2f |", nombre,
              100 * mean(e.conflicto for e in eps),
              con_ic([e.cesiones for e in eps]),
              100 * mean(e.donaciones > 0 for e in eps),
              con_ic(porcentaje([e.vivos[1] for e in eps])),
              con_ic(porcentaje([e.vivos[2] for e in eps])),
              con_ic([sum(e.vivos) for e in eps]),
              con_ic([e.puntos for e in eps]),
              mean(e.mensajes for e in eps),
              mean(e_media, eps)))
    end
    lineas
end

function guardar_csv(ruta, bloques)
    open(ruta, "w") do io
        println(io, "escenario,configuracion,semilla,vivo1,vivo2,puntos,donaciones,t_primera_donacion,autosacrificio,conflicto,cesiones,mensajes,e_media")
        for (escenario, resultados) in bloques, (nombre, eps) in resultados, (s, e) in zip(SEMILLAS, eps)
            println(io, join((escenario, "\"$nombre\"", s, e.vivos[1], e.vivos[2], e.puntos, e.donaciones,
                              e.t_primera_donacion, e.autosacrificio, e.conflicto, e.cesiones, e.mensajes,
                              e_media(e)), ","))
        end
    end
end

function main()
    mkpath(RESULTADOS)
    informe = ["# Experimento 2 (T = $T, $(length(SEMILLAS)) semillas, media [IC 95 %])", ""]
    bloques = Pair{String,Vector{Pair{String,Vector{EpisodioGrupo}}}}[]
    for b0 in (40, 60, 80, 100)
        resultados = configuraciones((crear, s) -> rescate(crear, s; bateria_inicial = b0))
        push!(bloques, "rescate b0=$b0" => resultados)
        append!(informe, ["## Dilema 1 · Rescate, batería inicial del robot 1 = $b0", "", tabla_rescate(resultados)..., ""])
    end
    resultados = configuraciones(un_cargador)
    push!(bloques, "un cargador" => resultados)
    append!(informe, ["## Dilema 2 · Un cargador para dos", "", tabla_cargador(resultados)...])
    guardar_csv(joinpath(RESULTADOS, "exp2.csv"), bloques)
    foreach(println, informe)
    write(joinpath(RESULTADOS, "exp2.md"), join(informe, "\n") * "\n")
end

main()
