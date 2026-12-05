struct Aleatorio <: Agente
    rng::MersenneTwister
end

decidir!(a::Aleatorio, per::Percepcion) = rand(a.rng, [d for (d, muro) in zip(MOVS, per.muros) if !muro])

# De dónde sale el valor de una emoción en cada tick: la capa emocional real y sus controles de ablación.
abstract type FuenteEmocion end
struct Ausente <: FuenteEmocion end
struct Dinamica <: FuenteEmocion end
struct Constante <: FuenteEmocion
    valor::Float64
end
struct Desacoplada <: FuenteEmocion
    traza::Vector{Float64}
end

valor_emocion(::Ausente, _, _, _, _) = 0.0
valor_emocion(f::Constante, _, _, _, _) = f.valor
valor_emocion(f::Desacoplada, _, _, _, t) = f.traza[mod1(t, length(f.traza))]
valor_emocion(::Dinamica, actual, senal, q, _) = clamp((1 - q.decaimiento) * actual + q.ganancia * senal, 0.0, 1.0)

Base.@kwdef struct ParametrosMiedo
    ganancia::Float64    = 0.2
    decaimiento::Float64 = 0.1
    umbral::Float64      = 30.0
    peso_fuego::Float64  = 0.5
    k_lambda::Float64    = 1.0
    k_margen::Float64    = 30.0
    k_riesgo::Float64    = 100.0
end

Base.@kwdef struct ParametrosDeliberacion
    lambda::Float64        = 0.4
    margen::Float64        = 1.0
    histeresis::Float64    = 3.0
    tasa_esperada::Float64 = 0.0   # ρ: puntos por tick que se pierden al morir (0 = no valora el futuro)
end

struct ParametrosEfectivos
    lambda::Float64
    margen::Float64
    riesgo::Float64
    histeresis::Float64
end

const U_EXPLORAR = 0.5

mutable struct AgenteCapas <: Agente
    muros::BitMatrix
    cargador::Pos
    libres::Vector{Pos}
    horizonte::Int
    deliberacion::ParametrosDeliberacion
    parametros_miedo::ParametrosMiedo
    fuente::FuenteEmocion
    fuego::BitMatrix               # fuego que el agente ha descubierto
    dist_cargador::Matrix{Int}     # coste de volver al cargador según lo que cree del mapa
    recursos::Dict{Pos,Int}
    visto_en::Matrix{Int}
    m::Float64
    tipo::Symbol                   # :ninguna | :recoger | :recargar | :explorar
    destino::Pos
end

# Conoce muros y cargador; el fuego, salvo que `conoce_fuego`, lo descubre la capa reactiva.
function AgenteCapas(; horizonte, deliberacion = ParametrosDeliberacion(), parametros_miedo = ParametrosMiedo(),
                     fuente = Ausente(), conoce_fuego = false, mapa = MAPA)
    muros = mapa.muros
    fuego = conoce_fuego ? copy(mapa.fuego) : falses(size(muros))
    AgenteCapas(muros, mapa.cargador, mapa.libres, horizonte, deliberacion, parametros_miedo, fuente,
                fuego, dijkstra(muros, fuego, mapa.cargador)[1], Dict{Pos,Int}(),
                fill(-1000, size(muros)), 0.0, :ninguna, QUIETO)
end

nivel_miedo(a::AgenteCapas) = a.m

function decidir!(a::AgenteCapas, per::Percepcion)
    revisar_creencias!(a, per)
    actualizar_miedo!(a, per)
    propuesta = deliberar!(a, per, modular(a, per.t))
    something(reflejo!(a, per, propuesta), propuesta)
end

function revisar_creencias!(a::AgenteCapas, per::Percepcion)
    vistos = Set(first(r) for r in per.recursos)
    zona = max(Pos(1, 1), per.pos - Pos(RADIO, RADIO)):min(Pos(size(a.muros)), per.pos + Pos(RADIO, RADIO))
    a.visto_en[zona] .= per.t
    for p in zona
        haskey(a.recursos, p) && p ∉ vistos && delete!(a.recursos, p)
    end
    for (p, v) in per.recursos
        a.recursos[p] = v
    end
end

# Capa reactiva (prioridad máxima): veta entrar en un fuego que no estaba en las creencias.
function reflejo!(a::AgenteCapas, per::Percepcion, propuesta::Pos)
    i = findfirst(==(propuesta), MOVS)
    (i !== nothing && per.fuego[i] && !a.fuego[per.pos + propuesta]) || return nothing
    a.fuego[per.pos + propuesta] = true
    a.dist_cargador = dijkstra(a.muros, a.fuego, a.cargador)[1]
    QUIETO
end

# Capa emocional: m reacciona a eventos objetivos (reserva baja, fuego adyacente) y decae.
function actualizar_miedo!(a::AgenteCapas, per::Percepcion)
    q = a.parametros_miedo
    reserva = per.bateria - a.dist_cargador[per.pos]
    amenaza = max(clamp((q.umbral - reserva) / q.umbral, 0.0, 1.0), q.peso_fuego * any(per.fuego))
    a.m = valor_emocion(a.fuente, a.m, amenaza, q, per.t)
end

# m no elige acciones: solo transforma los parámetros con los que delibera la capa inferior.
function modular(a::AgenteCapas, t::Int)
    d, q, m = a.deliberacion, a.parametros_miedo, a.m
    ParametrosEfectivos(d.lambda * (1 + q.k_lambda * m),
                        d.margen + q.k_margen * m,
                        d.tasa_esperada * (a.horizonte - t) + q.k_riesgo * m,
                        d.histeresis)
end

penalizacion(p::ParametrosEfectivos, reserva) = p.riesgo * clamp((p.margen - reserva) / p.margen, 0.0, 1.0)

# Capa deliberativa (BDI con utilidad): genera deseos, los puntúa y mantiene la intención
# salvo que otro deseo la supere en más de la histéresis.
function deliberar!(a::AgenteCapas, per::Percepcion, p::ParametrosEfectivos)
    dist, prev = dijkstra(a.muros, a.fuego, per.pos)
    utilidad = funcion_utilidad(a, per, p, dist)
    comprometerse!(a, deseos_individuales(a, per, p, dist, utilidad), utilidad_intencion(a, per, utilidad, p), p)
    primer_paso(prev, per.pos, a.destino)
end

# `gasto` es batería que se pierde en el destino además del camino (p. ej. la que se dona).
function funcion_utilidad(a::AgenteCapas, per::Percepcion, p::ParametrosEfectivos, dist)
    (valor, destino, peso_coste, gasto = 0) ->
        valor - peso_coste * dist[destino] -
        penalizacion(p, per.bateria - dist[destino] - gasto - a.dist_cargador[destino])
end

function deseos_individuales(a::AgenteCapas, per::Percepcion, p::ParametrosEfectivos, dist, utilidad)
    deseos = [(utilidad(0.0, a.cargador, p.lambda), :recargar, a.cargador)]
    for (q, v) in a.recursos
        dist[q] < INF && push!(deseos, (utilidad(v, q, p.lambda), :recoger, q))
    end
    candidatas = [q for q in a.libres if 0 < dist[q] < INF]
    explorar = argmax(q -> (utilidad(U_EXPLORAR, q, 0.0), per.t - a.visto_en[q] - 2dist[q]), candidatas)
    push!(deseos, (utilidad(U_EXPLORAR, explorar, 0.0), :explorar, explorar))
end

function comprometerse!(a::AgenteCapas, deseos, utilidad_actual, p::ParametrosEfectivos)
    mejor = argmax(first, deseos)
    if mejor[1] > utilidad_actual + p.histeresis
        a.tipo, a.destino = mejor[2], mejor[3]
    end
end

function utilidad_intencion(a::AgenteCapas, per::Percepcion, utilidad, p::ParametrosEfectivos)
    (a.tipo == :ninguna || per.pos == a.destino) && return -Inf
    a.tipo == :explorar && return utilidad(U_EXPLORAR, a.destino, 0.0)
    a.tipo == :recargar && return utilidad(0.0, a.destino, p.lambda)
    haskey(a.recursos, a.destino) ? utilidad(a.recursos[a.destino], a.destino, p.lambda) : -Inf
end
