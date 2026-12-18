# ¿Miedo o variable? Emociones funcionales en una arquitectura multiagente por capas

Trabajo final de SVRAI 2026-27 (MULCIA, Universidad de Sevilla).

Se muestra, por construcción, que comportamientos que un observador llamaría «instinto de supervivencia»,
«altruismo» o «rencor» pueden surgir de una o dos variables de estado internas (`m`, `e`, `i`, `g`, todas en
[0,1]) que **no eligen acciones**: solo modulan los parámetros de la capa deliberativa. El diseño experimental,
las métricas y las hipótesis se fijan antes de ejecutar: [docs/preregistro.md](docs/preregistro.md)
(Experimento 1), [docs/preregistro_exp2.md](docs/preregistro_exp2.md) (Experimento 2) y
[docs/preregistro_exp3.md](docs/preregistro_exp3.md) (Experimento 3, subido antes de programarlo y ejecutarlo).

## Estado: MVP + extensiones 1 y 2

- **MVP**: un agente con tres capas en el mundo de la Práctica 2 (cuadrícula con muros, fuego, recursos que
  caducan, batería y cargador) y el Experimento 1 completo con ablación y controles.
- **Extensión 1**: varios robots, capa social con mensajes (`request`, `propose`, `accept`, `reject`), una
  segunda variable `e ∈ [0,1]` («empatía») que modula el peso del riesgo ajeno, y el Experimento 2 con dos
  dilemas diseñados a mano (rescatar a un robot varado; un único cargador para dos).
- **Extensión 2**: Dilema del Prisionero iterado (Práctica 5) con dos variables, `i` («ira», acumula las
  deserciones del rival) y `g` («gratitud», acumula sus cooperaciones), que solo modulan el peso de los puntos
  del rival en la utilidad. Experimento 3: torneo con y sin errores de ejecución, ablaciones, controles y sondas.
- **Informe**: [informe/informe.pdf](informe/informe.pdf) (fuente LaTeX en `informe/informe.tex`).

| Capa | Fichero | Qué hace |
|---|---|---|
| Reactiva | `src/agentes.jl` · `reflejo!` | Veta entrar en un fuego no previsto y lo añade a las creencias |
| Emocional | `src/agentes.jl` · `actualizar_miedo!`, `modular` | Actualiza `m` con eventos objetivos y transforma λ, margen y penalización por riesgo |
| Deliberativa | `src/agentes.jl` · `deliberar!` | BDI con utilidad: genera deseos (recoger, recargar, explorar) y mantiene la intención con histéresis |
| Social | `src/social.jl` · `decidir_social!` | Mensajes con performativas; `e` modula el peso del riesgo ajeno en los deseos de ayudar y ceder el cargador |

## Reproducir

Requiere Julia ≥ 1.10. El núcleo solo usa la biblioteca estándar.

```sh
julia experimentos/exp1_supervivencia.jl   # tablas → resultados/exp1.md y resultados/exp1.csv (~30 s)
julia experimentos/exp2_dilemas.jl         # tablas → resultados/exp2.md y resultados/exp2.csv (~15 s)
julia experimentos/exp3_prisionero.jl      # tablas → resultados/exp3.md y resultados/exp3.csv (~10 s)
julia experimentos/graficas.jl             # figuras → resultados/*.png (requiere Plots.jl)
```

## Estructura

```
src/mundo.jl            mundo de la Práctica 2, percepción y Dijkstra
src/simulacion.jl       bucle de simulación y métricas por episodio
src/agentes.jl          agente por capas, fuentes de emoción (dinámica y controles) y agente aleatorio
src/social.jl           agente social: empatía, mensajes, ayudar y ceder el cargador
src/multiagente.jl      mundo de varios robots: cargador de una plaza, varados y donaciones
src/dilemas.jl          mapas y robots de los dos dilemas del Experimento 2
src/estadistica.jl      intervalos de confianza por bootstrap
src/prisionero.jl       Dilema del Prisionero: estrategias de clase y agente con ira y gratitud
experimentos/           scripts de los experimentos y figuras
docs/preregistro*.md    diseño, métricas e hipótesis fijadas antes de ejecutar cada experimento
resultados/             salidas generadas
informe/                informe del trabajo (PDF y fuente LaTeX)
```
