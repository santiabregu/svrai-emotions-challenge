# Mundo de varios robots (Experimento 2): cargador de una plaza con carga gradual, robots varados
# que pueden ser rescatados con una donación de batería y mensajes que llegan al tick siguiente.

const CARGA_TICK = 10
const DONACION   = 40
const ESPERA_MAX = 60

mutable struct Robot
    agente::AgenteSocial
    pos::Pos
    bateria::Int
    varado::Bool
    t_varado::Int
    muerto::Bool
    puntos::Int
    dono::Bool
end

Robot(agente, pos, bateria) = Robot(agente, pos, bateria, bateria <= 0, 0, false, 0, false)

activo(r::Robot) = !r.varado && !r.muerto

struct EpisodioGrupo
    vivos::Vector{Bool}
    puntos::Int
    donaciones::Int
    t_primera_donacion::Int        # 0 si no hubo donación
    autosacrificio::Bool           # algún robot que donó no sobrevive
    conflicto::Bool                # hubo algún request(cargador)
    cesiones::Int
    mensajes::Int
    empatia::Vector{Vector{Float64}}
end

function simular_grupo(mundo::Mundo, robots::Vector{Robot}; T::Int)
    buzon = Mensaje[]
    trazas = [Float64[] for _ in robots]
    donaciones = cesiones = mensajes = t_donacion = 0
    conflicto = false
    for t in 1:T
        avanzar!(mundo, t)
        enviados = Mensaje[]
        for (i, r) in enumerate(robots)
            if r.varado && !r.muerto
                plazo = ESPERA_MAX - (t - r.t_varado)
                plazo > 0 ? push!(enviados, Mensaje(i, :request, :ayuda, 0, r.pos, r.bateria, plazo)) :
                            (r.muerto = true)
            elseif activo(r)
                recibidos = filter(m -> m.para in (0, i), buzon)
                d = decidir_social!(r.agente, percibir(mundo, r.pos, r.bateria), recibidos,
                                    ocupa_cargador(robots, mundo.mapa, r))
                append!(enviados, d.mensajes)
                if d.donar_a != 0 && donar!(r, robots[d.donar_a])
                    donaciones += 1
                    t_donacion == 0 && (t_donacion = t)
                end
                mover!(r, d.mov, robots, mundo, t)
            end
            push!(trazas[i], r.agente.e)
        end
        mensajes += length(enviados)
        conflicto |= any(m -> m.performativa == :request && m.asunto == :cargador, enviados)
        cesiones += count(m -> m.performativa == :accept, enviados)
        buzon = enviados
    end
    EpisodioGrupo(activo.(robots), sum(r.puntos for r in robots), donaciones, t_donacion,
                  any(r -> r.dono && !activo(r), robots), conflicto, cesiones, mensajes, trazas)
end

ocupa_cargador(robots, mapa::Mapa, yo::Robot) = any(o -> o !== yo && o.pos == mapa.cargador, robots)

function donar!(donante::Robot, receptor::Robot)
    (receptor.varado && !receptor.muerto && donante.pos == receptor.pos && donante.bateria > DONACION) ||
        return false
    donante.bateria -= DONACION
    receptor.bateria += DONACION
    receptor.varado = false
    donante.dono = true
end

function mover!(r::Robot, mov::Pos, robots, mundo::Mundo, t::Int)
    mapa = mundo.mapa
    destino = r.pos + mov
    libre = mov in MOVS && !mapa.muros[destino] && !(destino == mapa.cargador && ocupa_cargador(robots, mapa, r))
    nueva = libre ? destino : r.pos
    r.bateria -= nueva == r.pos ? 1 : coste(mapa.fuego, nueva)
    r.pos = nueva
    if haskey(mundo.recursos, nueva)
        r.puntos += mundo.recursos[nueva].valor
        delete!(mundo.recursos, nueva)
    end
    nueva == mapa.cargador && (r.bateria = min(BATERIA_MAX, r.bateria + CARGA_TICK))
    if r.bateria <= 0
        r.bateria, r.varado, r.t_varado = 0, true, t
    end
end
