# Figuras del Experimento 1. Requiere Plots.jl.
# Uso, desde la raíz del repositorio:  julia experimentos/graficas.jl

using Plots
include(joinpath(@__DIR__, "..", "src", "EmocionesFuncionales.jl"))

const T            = 400
const SEMILLAS     = 1:50
const RESULTADOS   = joinpath(@__DIR__, "..", "resultados")
const AZUL, NARANJA, GRIS, TINTA = "#2a78d6", "#eb6834", "#8a8984", "#52514e"

const CONFIGURACIONES = [
    (nombre = "Aleatorio", color = GRIS,    estilo = :dot,   crear = s -> Aleatorio(MersenneTwister(1000 + s))),
    (nombre = "A",         color = AZUL,    estilo = :dash,  crear = _ -> AgenteCapas(horizonte = T)),
    (nombre = "A+miedo",   color = AZUL,    estilo = :solid, crear = _ -> AgenteCapas(horizonte = T, fuente = MiedoDinamico())),
    (nombre = "B",         color = NARANJA, estilo = :dash,
     crear = _ -> AgenteCapas(horizonte = T, deliberacion = ParametrosDeliberacion(tasa_esperada = 0.5))),
    (nombre = "B+miedo",   color = NARANJA, estilo = :solid,
     crear = _ -> AgenteCapas(horizonte = T, deliberacion = ParametrosDeliberacion(tasa_esperada = 0.5), fuente = MiedoDinamico())),
]

estilo_base() = (linewidth = 2, gridalpha = 0.15, foreground_color_axis = TINTA, guidefontcolor = TINTA,
                 tickfontcolor = TINTA, legend_foreground_color = nothing, background_color = "#fcfcfb", dpi = 150)

function curvas_supervivencia()
    p = plot(; xlabel = "tick", ylabel = "% de episodios con batería > 0", ylims = (0, 105),
             title = "Supervivencia a lo largo del episodio (50 semillas)", legend = (0.55, 0.42), estilo_base()...)
    for c in CONFIGURACIONES
        finales = [simular(c.crear(s), s; T).t_final for s in SEMILLAS]
        vivos = [100 * mean(finales .>= t) for t in 1:T]
        plot!(p, 1:T, vivos; label = c.nombre, color = c.color, linestyle = c.estilo)
    end
    savefig(p, joinpath(RESULTADOS, "supervivencia.png"))
end

function episodio(semilla)
    b, bm = CONFIGURACIONES[4], CONFIGURACIONES[5]
    eb, ebm = simular(b.crear(semilla), semilla; T), simular(bm.crear(semilla), semilla; T)
    p1 = plot(; ylabel = "batería", ylims = (0, 105), legend = :bottomright,
              title = "Episodio (semilla $semilla): B frente a B+miedo", estilo_base()...)
    plot!(p1, eb.bateria; label = "B", color = b.color, linestyle = b.estilo)
    plot!(p1, ebm.bateria; label = "B+miedo", color = bm.color, linestyle = bm.estilo)
    p2 = plot(ebm.miedo; xlabel = "tick", ylabel = "m (B+miedo)", ylims = (0, 1.05), label = nothing,
              color = bm.color, estilo_base()...)
    savefig(plot(p1, p2; layout = grid(2, 1, heights = [0.6, 0.4]), size = (800, 560)),
            joinpath(RESULTADOS, "episodio.png"))
end

mkpath(RESULTADOS)
curvas_supervivencia()
episodio(1)
