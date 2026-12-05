# Agente social: el agente por capas del Experimento 1 más la empatía `e` y los mensajes.
# Diseño en docs/preregistro_exp2.md.

const UMBRAL_URGENCIA = 30.0

struct Mensaje
    de::Int
    performativa::Symbol   # :request | :propose | :accept | :reject
    asunto::Symbol         # :ayuda | :cargador | :donar
    para::Int              # 0 = a todos
    pos::Pos
    bateria::Int
    plazo::Int             # ticks que le quedan a un varado
end

Base.@kwdef struct ParametrosEmpatia
    ganancia::Float64    = 0.2
    decaimiento::Float64 = 0.1
    k_beta::Float64      = 1.0
    valor_vida::Float64  = 100.0
end

mutable struct AgenteSocial
    id::Int
    capas::AgenteCapas
    fuente_empatia::FuenteEmocion
    parametros_empatia::ParametrosEmpatia
    e::Float64
    objetivo::Int          # robot al que va a ayudar (0 = ninguno)
end

AgenteSocial(id, capas; fuente_empatia = Ausente(), parametros_empatia = ParametrosEmpatia()) =
    AgenteSocial(id, capas, fuente_empatia, parametros_empatia, 0.0, 0)

struct Decision
    mov::Pos
    donar_a::Int
    mensajes::Vector{Mensaje}
end

riesgo_reserva(r) = clamp((UMBRAL_URGENCIA - r) / UMBRAL_URGENCIA, 0.0, 1.0)
urgencia(a::AgenteCapas, m::Mensaje) = riesgo_reserva(m.bateria - a.dist_cargador[m.pos])
ticks_hasta_llenar(bateria) = cld(BATERIA_MAX - bateria, CARGA_TICK - 1)

function decidir_social!(s::AgenteSocial, per::Percepcion, recibidos::Vector{Mensaje}, cargador_ocupado::Bool)
    a = s.capas
    revisar_creencias!(a, per)
    actualizar_miedo!(a, per)
    peticiones = filter(m -> m.performativa == :request && m.de != s.id, recibidos)
    senal = maximum((urgencia(a, m) for m in peticiones); init = 0.0)
    s.e = valor_emocion(s.fuente_empatia, s.e, senal, s.parametros_empatia, per.t)
    p = modular(a, per.t)
    beta = s.parametros_empatia.k_beta * s.e
    salientes = Mensaje[]

    if per.pos == a.cargador
        salida = responder_cargador!(s, per, peticiones, p, beta, salientes)
        salida === nothing || return Decision(salida, 0, salientes)
        a.tipo == :recargar && per.bateria < BATERIA_MAX && return Decision(QUIETO, 0, salientes)
    end

    ayudas = Dict(m.de => m for m in peticiones if m.asunto == :ayuda)
    if a.tipo == :ayudar && per.pos == a.destino
        objetivo = s.objetivo
        a.tipo, s.objetivo = :ninguna, 0
        haskey(ayudas, objetivo) && per.bateria > DONACION && return Decision(QUIETO, objetivo, salientes)
    end

    objetivo_previo = s.objetivo
    propuesta = deliberar_social!(s, per, p, beta, ayudas)
    s.objetivo != 0 && s.objetivo != objetivo_previo &&
        push!(salientes, Mensaje(s.id, :propose, :donar, s.objetivo, per.pos, per.bateria, 0))
    if a.tipo == :recargar && cargador_ocupado && any(per.pos + d == a.cargador for d in MOVS)
        push!(salientes, Mensaje(s.id, :request, :cargador, 0, per.pos, per.bateria, 0))
    end
    Decision(something(reflejo!(a, per, propuesta), propuesta), 0, salientes)
end

# Compara ceder el cargador con seguir cargando, con la misma moneda y la misma histéresis que el resto.
function responder_cargador!(s::AgenteSocial, per::Percepcion, peticiones, p::ParametrosEfectivos, beta, salientes)
    solicitudes = filter(m -> m.asunto == :cargador, peticiones)
    isempty(solicitudes) && return nothing
    j = argmax(m -> urgencia(s.capas, m), solicitudes)
    beneficio = s.parametros_empatia.valor_vida * beta *
                riesgo_reserva(j.bateria - ticks_hasta_llenar(per.bateria) - 1)
    u_ceder = beneficio - penalizacion(p, per.bateria - ticks_hasta_llenar(j.bateria) - 2)
    u_seguir = -penalizacion(p, per.bateria)
    cede = u_ceder > u_seguir + p.histeresis
    push!(salientes, Mensaje(s.id, cede ? :accept : :reject, :cargador, j.de, per.pos, per.bateria, 0))
    cede || return nothing
    s.capas.tipo = :ninguna
    MOVS[findfirst(!, per.muros)]
end

function beneficio_ayuda(s::AgenteSocial, m::Mensaje, beta)
    dc = s.capas.dist_cargador[m.pos]
    s.parametros_empatia.valor_vida * beta *
        (riesgo_reserva(m.bateria - dc) - riesgo_reserva(m.bateria + DONACION - dc))
end

function deliberar_social!(s::AgenteSocial, per::Percepcion, p::ParametrosEfectivos, beta, ayudas)
    a = s.capas
    dist, prev = dijkstra(a.muros, a.fuego, per.pos)
    utilidad = funcion_utilidad(a, per, p, dist)
    utilidad_ayuda(m) = utilidad(beneficio_ayuda(s, m, beta), m.pos, p.lambda, DONACION)

    alcanzables = filter(m -> dist[m.pos] <= m.plazo, collect(values(ayudas)))
    deseos = deseos_individuales(a, per, p, dist, utilidad)
    append!(deseos, [(utilidad_ayuda(m), :ayudar, m.pos) for m in alcanzables])
    actual = a.tipo != :ayudar ? utilidad_intencion(a, per, utilidad, p) :
             haskey(ayudas, s.objetivo) ? utilidad_ayuda(ayudas[s.objetivo]) : -Inf
    comprometerse!(a, deseos, actual, p)
    s.objetivo = a.tipo == :ayudar ? something(findfirst(m -> m.pos == a.destino, ayudas), s.objetivo) : 0
    primer_paso(prev, per.pos, a.destino)
end
