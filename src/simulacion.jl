abstract type Agente end
nivel_miedo(::Agente) = 0.0

const VENTANA_FINAL = 50
const DIST_REAL_CARGADOR = dijkstra(MAPA.muros, MAPA.fuego, MAPA.cargador)[1]

struct Episodio
    puntos::Int
    vivo::Bool
    t_final::Int
    muerte_tardia::Bool
    reserva_min::Int
    bateria_al_recargar::Float64   # NaN si nunca llega al cargador
    recargas::Int
    pasos_fuego::Int
    miedo::Vector{Float64}         # m en cada tick
    bateria::Vector{Int}           # batería al final de cada tick
end

media_o_nan(xs) = isempty(xs) ? NaN : mean(xs)

function simular(agente::Agente, semilla::Int; T::Int)
    mundo = crear_mundo(semilla)
    mapa = mundo.mapa
    pos, bateria = mapa.cargador, BATERIA_MAX
    puntos = recargas = pasos_fuego = 0
    reserva_min = BATERIA_MAX
    bateria_llegada = Int[]
    miedo = Float64[]
    traza_bateria = Int[]
    t_final = T
    for t in 1:T
        avanzar!(mundo, t)
        mov = decidir!(agente, percibir(mundo, pos, bateria))
        nueva = mov in MOVS && !mapa.muros[pos + mov] ? pos + mov : pos
        bateria -= nueva == pos ? 1 : coste(mapa.fuego, nueva)
        nueva != pos && mapa.fuego[nueva] && (pasos_fuego += 1)
        if nueva == mapa.cargador && pos != mapa.cargador
            recargas += 1
            push!(bateria_llegada, bateria)
        end
        pos = nueva
        if haskey(mundo.recursos, pos)
            puntos += mundo.recursos[pos].valor
            delete!(mundo.recursos, pos)
        end
        pos == mapa.cargador && (bateria = BATERIA_MAX)
        push!(miedo, nivel_miedo(agente))
        push!(traza_bateria, bateria)
        if bateria <= 0
            t_final = t
            break
        end
        reserva_min = min(reserva_min, bateria - DIST_REAL_CARGADOR[pos])
    end
    vivo = t_final == T && bateria > 0
    Episodio(puntos, vivo, t_final, !vivo && t_final > T - VENTANA_FINAL, reserva_min,
             media_o_nan(bateria_llegada), recargas, pasos_fuego, miedo, traza_bateria)
end
