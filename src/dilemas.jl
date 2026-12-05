# Escenarios del Experimento 2, fijados en docs/preregistro_exp2.md (sección 5).

const MAPA_RESCATE = crear_mapa([
    "####################",
    "#C.......#.........#",
    "#........#.........#",
    "#....FF..#...FF....#",
    "#....FF............#",
    "#........#.........#",
    "#........#.........#",
    "####################",
])

const MAPA_CARGADOR = crear_mapa([
    "############",
    "#....C.....#",
    "#..........#",
    "#..........#",
    "#..........#",
    "############",
])

# `crear_agente(id, mapa)` devuelve el AgenteSocial de cada robot.
function rescate(crear_agente, semilla; bateria_inicial)
    mundo = crear_mundo(semilla; mapa = MAPA_RESCATE)
    robots = [Robot(crear_agente(1, MAPA_RESCATE), Pos(2, 12), bateria_inicial),
              Robot(crear_agente(2, MAPA_RESCATE), Pos(7, 15), 0)]
    mundo, robots
end

function un_cargador(crear_agente, semilla)
    baterias = MersenneTwister(10_000 + semilla)
    mundo = crear_mundo(semilla; mapa = MAPA_CARGADOR)
    robots = [Robot(crear_agente(1, MAPA_CARGADOR), Pos(2, 8), rand(baterias, 15:30)),
              Robot(crear_agente(2, MAPA_CARGADOR), Pos(5, 11), rand(baterias, 10:20))]
    mundo, robots
end
