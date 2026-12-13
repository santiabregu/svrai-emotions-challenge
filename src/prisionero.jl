# Experimento 3: Dilema del Prisionero iterado (pagos y estrategias de la Práctica 5) y agente con ira y gratitud.

const RONDAS = 100
const PAGOS = Dict((:C, :C) => 3, (:C, :D) => 0, (:D, :C) => 5, (:D, :D) => 1)

pago(propia::Symbol, rival::Symbol) = PAGOS[(propia, rival)]
contraria(accion::Symbol) = accion == :C ? :D : :C

abstract type Jugador end

# Estrategia de referencia: una función (historial propio, historial del rival, rng) -> acción.
struct Clasica <: Jugador
    regla::Function
end

siempre_c(_, _, _) = :C
siempre_d(_, _, _) = :D
tit_for_tat(_, rival, _) = isempty(rival) ? :C : last(rival)
tit_for_two_tats(_, rival, _) = length(rival) >= 2 && rival[end] == rival[end-1] == :D ? :D : :C
rencorosa(_, rival, _) = :D in rival ? :D : :C
aleatoria(_, _, rng) = rand(rng, (:C, :D))

# Sonda: coopera, deserta en las rondas 21…20+k y vuelve a cooperar.
sonda(k) = (mio, _, _) -> length(mio) + 1 in 21:20+k ? :D : :C

Base.@kwdef struct ParametrosPrisionero
    peso_inicial::Float64     = 0.5                 # w₀: peso de los puntos del rival sin historia
    k_gratitud::Float64       = 1.0
    k_ira::Float64            = 1.0
    emocion::ParametrosMiedo  = ParametrosMiedo()   # misma ganancia (0.2) y decaimiento (0.1) que m y e
end

mutable struct AgenteEmocional <: Jugador
    fuente_ira::FuenteEmocion
    fuente_gratitud::FuenteEmocion
    p::ParametrosPrisionero
    ira::Float64
    gratitud::Float64
end

AgenteEmocional(fuente_ira, fuente_gratitud; p = ParametrosPrisionero()) =
    AgenteEmocional(fuente_ira, fuente_gratitud, p, 0.0, 0.0)

nivel_ira(::Jugador) = 0.0
nivel_ira(a::AgenteEmocional) = a.ira
nivel_gratitud(::Jugador) = 0.0
nivel_gratitud(a::AgenteEmocional) = a.gratitud

# Puntos esperados propios más w por los del rival, suponiendo que el rival coopera con probabilidad 1/2.
valor_accion(accion, w) = mean(pago(accion, r) + w * pago(r, accion) for r in (:C, :D))

peso_del_rival(a::AgenteEmocional) = a.p.peso_inicial + a.p.k_gratitud * a.gratitud - a.p.k_ira * a.ira

elegir!(j::Clasica, mio, rival, _, rng) = j.regla(mio, rival, rng)

function elegir!(a::AgenteEmocional, _, rival, t, _)
    anterior = isempty(rival) ? nothing : last(rival)
    q = a.p.emocion
    a.ira = valor_emocion(a.fuente_ira, a.ira, Float64(anterior == :D), q, t)
    a.gratitud = valor_emocion(a.fuente_gratitud, a.gratitud, Float64(anterior == :C), q, t)
    w = peso_del_rival(a)
    valor_accion(:C, w) >= valor_accion(:D, w) ? :C : :D
end

struct Partida
    elegidas::NTuple{2,Vector{Symbol}}
    ejecutadas::NTuple{2,Vector{Symbol}}
    ira::NTuple{2,Vector{Float64}}
    gratitud::NTuple{2,Vector{Float64}}
end

# Cada puesto tiene sus propios generadores de errores y de azar, fijados por la semilla; el error se sortea en
# todas las rondas para que todas las configuraciones sufran los mismos errores.
function jugar(j1::Jugador, j2::Jugador; semilla, error = 0.0, rondas = RONDAS)
    jugadores = (j1, j2)
    rng_error = (MersenneTwister(semilla), MersenneTwister(10_000 + semilla))
    rng_azar = (MersenneTwister(20_000 + semilla), MersenneTwister(30_000 + semilla))
    partida = Partida((Symbol[], Symbol[]), (Symbol[], Symbol[]), (Float64[], Float64[]), (Float64[], Float64[]))
    for t in 1:rondas
        for k in 1:2
            push!(partida.elegidas[k], elegir!(jugadores[k], partida.ejecutadas[k], partida.ejecutadas[3-k], t, rng_azar[k]))
            push!(partida.ira[k], nivel_ira(jugadores[k]))
            push!(partida.gratitud[k], nivel_gratitud(jugadores[k]))
        end
        for k in 1:2
            elegida = partida.elegidas[k][t]
            push!(partida.ejecutadas[k], rand(rng_error[k]) < error ? contraria(elegida) : elegida)
        end
    end
    partida
end

# Métricas del jugador 1

coincidencia(p::Partida, regla) =
    100 * mean(p.elegidas[1][t] == regla(view(p.ejecutadas[1], 1:t-1), view(p.ejecutadas[2], 1:t-1), nothing)
               for t in eachindex(p.elegidas[1]))
cooperacion(p::Partida) = 100 * mean(==(:C), p.elegidas[1])
pago_medio(p::Partida, k = 1) = mean(pago.(p.ejecutadas[k], p.ejecutadas[3-k]))
cooperacion_mutua(p::Partida) = 100 * mean((p.ejecutadas[1] .== :C) .& (p.ejecutadas[2] .== :C))

# Frente a sonda(k): (traiciones toleradas, cooperaciones para perdonar); nothing = no responde, Inf = no perdona.
function respuesta_sonda(p::Partida, k)
    e = p.elegidas[1]
    respuesta = findfirst(t -> t > 20 && e[t] == :D, eachindex(e))
    (respuesta === nothing || respuesta > 21 + k) && return (nothing, nothing)
    perdon = findnext(==(:C), e, respuesta + 1)
    (respuesta - 21, perdon === nothing ? Inf : perdon - 21 - k)
end
