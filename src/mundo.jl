# Mundo de la Práctica 2 (Sesión 2 · Arquitecturas): robot recolector con batería,
# recursos que aparecen y caducan, fuego que encarece el paso y un cargador.

const Pos    = CartesianIndex{2}
const MOVS   = (Pos(-1, 0), Pos(1, 0), Pos(0, -1), Pos(0, 1))   # ↑ ↓ ← →
const QUIETO = Pos(0, 0)

chebyshev(v::Pos) = maximum(abs.(Tuple(v)))

const RADIO        = 3
const BATERIA_MAX  = 100
const FUEGO_EXTRA  = 8
const P_GENERAR    = 0.12
const MAX_RECURSOS = 10
const TTL          = 150
const INF          = typemax(Int) ÷ 2

const PLANO = [
    "########################",
    "#C.....#........#......#",
    "#......#........#......#",
    "#..FF..#.####...#......#",
    "#..FF.......#...#......#",
    "#......#....#..FFF.....#",
    "#......#....#...#......#",
    "#......#.####...#......#",
    "#......#........#......#",
    "#......#...............#",
    "#......#........#......#",
    "########################",
]

struct Mapa
    muros::BitMatrix
    fuego::BitMatrix
    cargador::Pos
    libres::Vector{Pos}
end

function crear_mapa(plano)
    f, c = length(plano), length(plano[1])
    muros, fuego = falses(f, c), falses(f, c)
    cargador = QUIETO
    libres = Pos[]
    for p in CartesianIndices((f, c))
        ch = plano[p[1]][p[2]]
        ch == '#' && (muros[p] = true)
        ch == 'F' && (fuego[p] = true)
        ch == 'C' && (cargador = p)
        ch == '.' && push!(libres, p)
    end
    Mapa(muros, fuego, cargador, libres)
end

const MAPA = crear_mapa(PLANO)

struct Recurso
    valor::Int
    caduca::Int
end

mutable struct Mundo
    mapa::Mapa
    recursos::Dict{Pos,Recurso}
    t::Int
    rng::MersenneTwister
end

function generar!(mundo::Mundo; forzar = false)
    # Siempre 3 tiradas por tick: con la misma semilla todos los agentes ven la misma lotería de recursos.
    u, p, w = rand(mundo.rng), rand(mundo.rng, mundo.mapa.libres), rand(mundo.rng)
    (forzar || u < P_GENERAR) || return
    (length(mundo.recursos) < MAX_RECURSOS && !haskey(mundo.recursos, p)) || return
    valor = w < 0.50 ? 3 : w < 0.85 ? 10 : 30
    mundo.recursos[p] = Recurso(valor, mundo.t + TTL)
end

function crear_mundo(semilla; mapa = MAPA)
    m = Mundo(mapa, Dict{Pos,Recurso}(), 0, MersenneTwister(semilla))
    for _ in 1:5
        generar!(m; forzar = true)
    end
    m
end

function avanzar!(mundo::Mundo, t::Int)
    mundo.t = t
    filter!(kv -> kv.second.caduca > t, mundo.recursos)
    generar!(mundo)
end

struct Percepcion
    pos::Pos
    bateria::Int
    t::Int
    muros::NTuple{4,Bool}              # ↑ ↓ ← →
    fuego::NTuple{4,Bool}              # ↑ ↓ ← →
    recursos::Vector{Tuple{Pos,Int}}   # (posición, valor) a distancia ≤ RADIO
end

function percibir(mundo::Mundo, pos::Pos, bateria::Int)
    m = mundo.mapa
    vis = Tuple{Pos,Int}[(p, r.valor) for (p, r) in mundo.recursos if chebyshev(p - pos) <= RADIO]
    Percepcion(pos, bateria, mundo.t, map(d -> m.muros[pos + d], MOVS),
               map(d -> m.fuego[pos + d], MOVS), sort!(vis))
end

coste(fuego::BitMatrix, p::Pos) = fuego[p] ? 1 + FUEGO_EXTRA : 1

function vecinos(muros::BitMatrix, p::Pos)
    filter(q -> checkbounds(Bool, muros, q) && !muros[q], [p + d for d in MOVS])
end

# Dijkstra de un origen a todas las celdas. `fuego` es el fuego que se conoce (real o creído).
function dijkstra(muros::BitMatrix, fuego::BitMatrix, origen::Pos)
    dist = fill(INF, size(muros))
    prev = fill(QUIETO, size(muros))
    dist[origen] = 0
    cola = [(0, origen)]
    while !isempty(cola)
        d, p = monticulo_extraer!(cola)
        d > dist[p] && continue
        for q in vecinos(muros, p)
            nd = d + coste(fuego, q)
            if nd < dist[q]
                dist[q] = nd
                prev[q] = p
                monticulo_insertar!(cola, (nd, q))
            end
        end
    end
    dist, prev
end

function monticulo_insertar!(h, x)
    push!(h, x)
    i = length(h)
    while i > 1 && h[i] < h[i ÷ 2]
        h[i], h[i ÷ 2] = h[i ÷ 2], h[i]
        i ÷= 2
    end
end

function monticulo_extraer!(h)
    top = h[1]
    x = pop!(h)
    if !isempty(h)
        h[1] = x
        i, n = 1, length(h)
        while true
            m = i
            2i     <= n && h[2i]     < h[m] && (m = 2i)
            2i + 1 <= n && h[2i + 1] < h[m] && (m = 2i + 1)
            m == i && break
            h[i], h[m] = h[m], h[i]
            i = m
        end
    end
    top
end

function primer_paso(prev, origen::Pos, destino::Pos)
    p = destino
    while prev[p] != origen
        prev[p] == QUIETO && return QUIETO
        p = prev[p]
    end
    p - origen
end
