# ¿Miedo o variable? Emociones funcionales en una arquitectura multiagente por capas

Trabajo final de SVRAI 2026-27 (MULCIA, Universidad de Sevilla).

Se muestra, por construcción, que comportamientos que un observador llamaría «miedo» o «instinto de
supervivencia» pueden surgir de una única variable de estado interna `m ∈ [0,1]` que **no elige acciones**:
solo modula los parámetros de la capa deliberativa. El diseño experimental, las métricas y las hipótesis
están fijados en [docs/preregistro.md](docs/preregistro.md).

## Estado: MVP

Un agente con tres capas en el mundo de la Práctica 2 (cuadrícula con muros, fuego, recursos que caducan,
batería y cargador) y el Experimento 1 completo con ablación y controles.

| Capa | Fichero | Qué hace |
|---|---|---|
| Reactiva | `src/agentes.jl` · `reflejo!` | Veta entrar en un fuego no previsto y lo añade a las creencias |
| Emocional | `src/agentes.jl` · `actualizar_miedo!`, `modular` | Actualiza `m` con eventos objetivos y transforma λ, margen y penalización por riesgo |
| Deliberativa | `src/agentes.jl` · `deliberar!` | BDI con utilidad: genera deseos (recoger, recargar, explorar) y mantiene la intención con histéresis |

## Reproducir

Requiere Julia ≥ 1.10. El núcleo solo usa la biblioteca estándar.

```sh
julia experimentos/exp1_supervivencia.jl   # tablas → resultados/exp1.md y resultados/exp1.csv (~30 s)
julia experimentos/graficas.jl             # figuras → resultados/*.png (requiere Plots.jl)
```

## Estructura

```
src/mundo.jl            mundo de la Práctica 2, percepción y Dijkstra
src/simulacion.jl       bucle de simulación y métricas por episodio
src/agentes.jl          agente por capas, fuentes de m (dinámica y controles) y agente aleatorio
src/estadistica.jl      intervalos de confianza por bootstrap
experimentos/           scripts de los experimentos y figuras
docs/preregistro.md     diseño, métricas e hipótesis fijadas antes de ejecutar
resultados/             salidas generadas
```
