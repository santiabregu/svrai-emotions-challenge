# Experimento 3 · Dilema del Prisionero iterado con ira y gratitud (diseño en docs/preregistro_exp3.md)
# Uso, desde la raíz del repositorio:  julia experimentos/exp3_prisionero.jl          (semillas 1–50)
#                                      julia experimentos/exp3_prisionero.jl piloto   (1001–1003, sin escribir nada)

include(joinpath(@__DIR__, "..", "src", "EmocionesFuncionales.jl"))

const PILOTO     = "piloto" in ARGS
const SEMILLAS   = PILOTO ? (1001:1003) : (1:50)
const ERRORES    = (0.0, 0.05)
const K_SONDAS   = (1, 2, 3, 5, 10)
const RESULTADOS = joinpath(@__DIR__, "..", "resultados")

const REFERENCIAS = ["Siempre-C" => siempre_c, "Siempre-D" => siempre_d, "TfT" => tit_for_tat,
                     "TfTT" => tit_for_two_tats, "Rencorosa" => rencorosa, "Aleatoria" => aleatoria]
const RIVALES = [first.(REFERENCIAS); "sí mismo"]
const COMPARADAS = ["TfT" => tit_for_tat, "Rencorosa" => rencorosa, "TfTT" => tit_for_two_tats, "Siempre-C" => siempre_c]

# Una configuración es una función (semilla, rival, puesto) -> Jugador; los controles desacoplados la necesitan.
emocional(ira, gratitud; w0 = 0.5) = (_, _, _) -> AgenteEmocional(ira, gratitud; p = ParametrosPrisionero(peso_inicial = w0))
clasica(regla) = (_, _, _) -> Clasica(regla)

function desacoplar(partida::Partida, puesto, rng)
    orden = randperm(rng, length(partida.ira[puesto]))
    AgenteEmocional(Desacoplada(partida.ira[puesto][orden]), Desacoplada(partida.gratitud[puesto][orden]))
end

rival_de(crear, rival, s) = rival == "sí mismo" ? crear(s, rival, 2) : Clasica(Dict(REFERENCIAS)[rival])

torneo(crear, error) =
    Dict(rival => [jugar(crear(s, rival, 1), rival_de(crear, rival, s); semilla = s, error) for s in SEMILLAS]
         for rival in RIVALES)

function configuraciones(error)
    completo = torneo(emocional(Dinamica(), Dinamica()), error)
    medias = [mean(reduce(vcat, [getfield(p, campo)[1] for r in RIVALES for p in completo[r]])) for campo in (:ira, :gratitud)]
    desacoplada = (s, rival, puesto) -> desacoplar(completo[rival][s - first(SEMILLAS) + 1], puesto,
                                                   MersenneTwister(1000s + 10findfirst(==(rival), RIVALES) + puesto))
    resultados = [
        "completo"           => completo,
        "solo ira"           => torneo(emocional(Dinamica(), Ausente()), error),
        "solo gratitud"      => torneo(emocional(Ausente(), Dinamica()), error),
        "sin emociones"      => torneo(emocional(Ausente(), Ausente()), error),
        "constante"          => torneo(emocional(Constante(medias[1]), Constante(medias[2])), error),
        "desacoplada"        => torneo(desacoplada, error),
        "completo, w₀ = 0.3" => torneo(emocional(Dinamica(), Dinamica(); w0 = 0.3), error),
        "completo, w₀ = 0.7" => torneo(emocional(Dinamica(), Dinamica(); w0 = 0.7), error),
    ]
    append!(resultados, [nombre => torneo(clasica(regla), error) for (nombre, regla) in REFERENCIAS])
    resultados, medias
end

# Tablas

function con_ic2(xs)
    lo, hi = ic95(xs)
    @sprintf("%.2f [%.2f, %.2f]", mean(xs), lo, hi)
end

# Media por semilla sobre los 7 rivales (el torneo), para el intervalo de confianza entre semillas.
en_torneo(partidas, metrica) = [mean(metrica(partidas[r][i]) for r in RIVALES) for i in eachindex(SEMILLAS)]

function tabla_resumen(resultados)
    lineas = ["| Configuración | Pago por ronda | Cooperación (%) | " * join(["Coinc. $n (%)" for (n, _) in COMPARADAS], " | ") * " | ira media | gratitud media |",
              "|---|---|---|" * "---|"^length(COMPARADAS) * "---|---|"]
    for (nombre, partidas) in resultados
        coincidencias = [@sprintf("%.1f", mean(en_torneo(partidas, p -> coincidencia(p, regla)))) for (_, regla) in COMPARADAS]
        push!(lineas, "| $nombre | " * join([con_ic2(en_torneo(partidas, pago_medio)),
              con_ic(en_torneo(partidas, cooperacion)), coincidencias...,
              @sprintf("%.2f", mean(en_torneo(partidas, p -> mean(p.ira[1])))),
              @sprintf("%.2f", mean(en_torneo(partidas, p -> mean(p.gratitud[1]))))], " | ") * " |")
    end
    lineas
end

function tabla_por_rival(resultados, metrica, formato)
    lineas = ["| Configuración | " * join(RIVALES, " | ") * " |", "|---|" * "---|"^length(RIVALES)]
    for (nombre, partidas) in resultados
        push!(lineas, "| $nombre | " * join([formato(mean(metrica, partidas[r])) for r in RIVALES], " | ") * " |")
    end
    lineas
end

function tabla_aleatoria(resultados)
    lineas = ["| Configuración | " * join(["Coinc. $n (%)" for (n, _) in COMPARADAS], " | ") * " |",
              "|---|" * "---|"^length(COMPARADAS)]
    for (nombre, partidas) in resultados
        push!(lineas, "| $nombre | " * join([con_ic([coincidencia(p, regla) for p in partidas["Aleatoria"]])
                                             for (_, regla) in COMPARADAS], " | ") * " |")
    end
    lineas
end

function tabla_si_mismo(resultados)
    lineas = ["| Configuración | Cooperación mutua (%) | Pago por ronda |", "|---|---|---|"]
    for (nombre, partidas) in resultados
        push!(lineas, "| $nombre | $(con_ic(cooperacion_mutua.(partidas["sí mismo"]))) | $(con_ic2(pago_medio.(partidas["sí mismo"]))) |")
    end
    lineas
end

# Sondas (sin errores ni azar: una sola partida por configuración y k)

function sondas(medias)
    completo = emocional(Dinamica(), Dinamica())
    configs = [
        "completo"           => k -> completo(0, "", 1),
        "solo ira"           => k -> AgenteEmocional(Dinamica(), Ausente()),
        "solo gratitud"      => k -> AgenteEmocional(Ausente(), Dinamica()),
        "sin emociones"      => k -> AgenteEmocional(Ausente(), Ausente()),
        "constante"          => k -> AgenteEmocional(Constante(medias[1]), Constante(medias[2])),
        "desacoplada"        => k -> desacoplar(jugar(completo(0, "", 1), Clasica(sonda(k)); semilla = 0), 1, MersenneTwister(k)),
        "completo, w₀ = 0.3" => k -> AgenteEmocional(Dinamica(), Dinamica(); p = ParametrosPrisionero(peso_inicial = 0.3)),
        "completo, w₀ = 0.7" => k -> AgenteEmocional(Dinamica(), Dinamica(); p = ParametrosPrisionero(peso_inicial = 0.7)),
        "TfT"                => k -> Clasica(tit_for_tat),
        "TfTT"               => k -> Clasica(tit_for_two_tats),
        "Rencorosa"          => k -> Clasica(rencorosa),
    ]
    texto(x) = x === nothing ? "—" : isinf(x) ? "∞" : string(Int(x))
    lineas = ["| Configuración | " * join(["k = $k" for k in K_SONDAS], " | ") * " |", "|---|" * "---|"^length(K_SONDAS)]
    for (nombre, crear) in configs
        celdas = map(K_SONDAS) do k
            j, f = respuesta_sonda(jugar(crear(k), Clasica(sonda(k)); semilla = 0), k)
            "$(texto(j)) / $(texto(f))"
        end
        push!(lineas, "| $nombre | " * join(celdas, " | ") * " |")
    end
    lineas
end

# Post-hoc (no pre-registrado): qué pasa en las partidas de *completo* contra sí mismo, con errores, que se hunden.
function posthoc_si_mismo(resultados)
    partidas = Dict(resultados)
    mutuas = cooperacion_mutua.(partidas["completo"]["sí mismo"])
    lineas = ["Cooperación mutua de *completo* contra sí mismo, por semilla (ordenada): " *
              join(round.(Int, sort(mutuas)), ", ") * ".", ""]
    for (s, p) in zip(SEMILLAS, partidas["completo"]["sí mismo"])
        cooperacion_mutua(p) < 50 || continue
        errores = [(t, k) for t in 1:10 for k in 1:2 if p.elegidas[k][t] != p.ejecutadas[k][t]]
        push!(lineas, "- Semilla $s: $(cooperacion_mutua(p)) %. Errores en las 10 primeras rondas (ronda, jugador): " *
                      join(errores, ", ") * ".")
    end
    debajo(nombre) = count(<(50), cooperacion_mutua.(partidas[nombre]["sí mismo"]))
    append!(lineas, ["",
        "Partidas contra sí mismo por debajo del 50 % de cooperación mutua: *completo* $(debajo("completo")), TfT $(debajo("TfT")) " *
        "y TfTT $(debajo("TfTT")) de $(length(SEMILLAS)).", "",
        "Nota: la cooperación de *desacoplada* es idéntica a la de *completo* contra cada rival por construcción. La acción de",
        "cada ronda depende solo del par (ira, gratitud) de esa ronda, y la permutación conserva todos los pares: las mismas",
        "jugadas, en otro orden. El control solo cambia *cuándo* se coopera."])
end

function guardar_csv(ruta, bloques)
    open(ruta, "w") do io
        println(io, "error,configuracion,rival,semilla,cooperacion,coinc_tft,coinc_rencorosa,coinc_tftt,coinc_siempre_c,pago,pago_rival,cooperacion_mutua,ira_media,gratitud_media")
        for (error, resultados) in bloques, (nombre, partidas) in resultados, rival in RIVALES, (s, p) in zip(SEMILLAS, partidas[rival])
            println(io, join((error, "\"$nombre\"", "\"$rival\"", s, cooperacion(p),
                              (coincidencia(p, regla) for (_, regla) in COMPARADAS)...,
                              pago_medio(p, 1), pago_medio(p, 2), cooperacion_mutua(p), mean(p.ira[1]), mean(p.gratitud[1])), ","))
        end
    end
end

function main()
    informe = ["# Experimento 3 ($RONDAS rondas, $(length(SEMILLAS)) semillas, media [IC 95 %])", "",
               "Coincidencias: % de rondas en que la acción elegida es la que elegiría esa estrategia ante la misma historia.",
               "Pagos: puntos por ronda del jugador evaluado. «sí mismo»: partida contra una copia de la misma configuración.", ""]
    bloques = Pair{Float64,Vector{Pair{String,Dict{String,Vector{Partida}}}}}[]
    medias_sin_error = nothing
    for error in ERRORES
        resultados, medias = configuraciones(error)
        error == 0 && (medias_sin_error = medias)
        push!(bloques, error => resultados)
        titulo = error == 0 ? "Sin errores" : "Con errores (ε = $error)"
        append!(informe, [
            "## $titulo", "",
            @sprintf("Medias usadas por *constante*: ira = %.3f, gratitud = %.3f.", medias...), "",
            "### Torneo (media sobre los 7 rivales)", "", tabla_resumen(resultados)..., "",
            "### Cooperación (%) por rival", "", tabla_por_rival(resultados, cooperacion, x -> @sprintf("%.1f", x))..., "",
            "### Pago por ronda por rival", "", tabla_por_rival(resultados, pago_medio, x -> @sprintf("%.2f", x))..., "",
            "### Coincidencia con TfT (%) por rival", "", tabla_por_rival(resultados, p -> coincidencia(p, tit_for_tat), x -> @sprintf("%.1f", x))..., "",
            "### Contra Aleatoria", "", tabla_aleatoria(resultados)..., "",
            "### Contra sí mismo", "", tabla_si_mismo(resultados)..., ""])
    end
    append!(informe, ["## Sondas (sin errores)", "",
                      "Rival: C en las rondas 1–20, D en las rondas 21…20+k y C después. Celdas: traiciones toleradas / cooperaciones",
                      "para perdonar (— = no responde; ∞ = no perdona).", "", sondas(medias_sin_error)..., "",
                      "## Post-hoc (no pre-registrado): *completo* contra sí mismo con errores", "",
                      posthoc_si_mismo(last(bloques[end]))...])
    foreach(println, informe)
    PILOTO && return
    guardar_csv(joinpath(RESULTADOS, "exp3.csv"), bloques)
    write(joinpath(RESULTADOS, "exp3.md"), join(informe, "\n") * "\n")
end

main()
