# Figuras de los experimentos 1, 2 y 3. Requiere Plots.jl.
# Uso, desde la raíz del repositorio:  julia experimentos/graficas.jl

using Plots
include(joinpath(@__DIR__, "..", "src", "EmocionesFuncionales.jl"))

const T            = 400
const SEMILLAS     = 1:50
const RESULTADOS   = joinpath(@__DIR__, "..", "resultados")
const AZUL, NARANJA, GRIS, TINTA = "#2a78d6", "#eb6834", "#8a8984", "#52514e"
const VERDE, GRIS_CLARO, FONDO = "#1baf7a", "#d9d8d4", "#fcfcfb"

const CONFIGURACIONES = [
    (nombre = "Aleatorio", color = GRIS,    estilo = :dot,   crear = s -> Aleatorio(MersenneTwister(1000 + s))),
    (nombre = "A",         color = AZUL,    estilo = :dash,  crear = _ -> AgenteCapas(horizonte = T)),
    (nombre = "A+miedo",   color = AZUL,    estilo = :solid, crear = _ -> AgenteCapas(horizonte = T, fuente = Dinamica())),
    (nombre = "B",         color = NARANJA, estilo = :dash,
     crear = _ -> AgenteCapas(horizonte = T, deliberacion = ParametrosDeliberacion(tasa_esperada = 0.5))),
    (nombre = "B+miedo",   color = NARANJA, estilo = :solid,
     crear = _ -> AgenteCapas(horizonte = T, deliberacion = ParametrosDeliberacion(tasa_esperada = 0.5), fuente = Dinamica())),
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

# Experimento 3, sonda con k = 10: valor de g − i que usa cada decisión y acciones elegidas ronda a ronda.
function sonda_exp3(k = 10, rondas = 45)
    rival = Clasica(sonda(k))
    completo = jugar(AgenteEmocional(Dinamica(), Dinamica()), rival; semilla = 0)
    tft = jugar(Clasica(tit_for_tat), rival; semilla = 0)
    t = 1:rondas
    umbral = 3 / 7 - ParametrosPrisionero().peso_inicial
    p1 = plot(; ylabel = "g − i", xlims = (0.5, rondas + 0.5), legend = false,
              title = "Sonda: el rival deserta en las rondas 21–$(20 + k)", estilo_base()...)
    vspan!(p1, [20.5, 20.5 + k]; color = NARANJA, alpha = 0.12, label = nothing)
    hline!(p1, [umbral]; color = GRIS, linestyle = :dash, linewidth = 1.5)
    annotate!(p1, rondas, umbral + 0.08, text("umbral: coopera por encima", 8, TINTA, :right))
    plot!(p1, t, completo.gratitud[1][t] .- completo.ira[1][t]; color = AZUL)
    filas = ["rival" => completo.ejecutadas[2], "TfT" => tft.elegidas[1], "completo" => completo.elegidas[1]]
    p2 = plot(; xlabel = "ronda", xlims = (0.5, rondas + 0.5), ylims = (0.4, 3.6), legend = false,
              yticks = (1:3, first.(filas)), estilo_base()...)
    for (y, (_, acciones)) in enumerate(filas), (accion, color) in ((:C, GRIS_CLARO), (:D, NARANJA))
        rs = [r for r in t if acciones[r] == accion]
        scatter!(p2, rs, fill(y, length(rs)); marker = :rect, markersize = 4.5, markerstrokewidth = 0, color)
    end
    annotate!(p2, rondas, 3.45, text("naranja: deserta (D) · gris: coopera (C)", 8, TINTA, :right))
    savefig(plot(p1, p2; layout = grid(2, 1, heights = [0.62, 0.38]), size = (800, 520)),
            joinpath(RESULTADOS, "exp3_sonda.png"))
end

# Experimento 3, con errores (ε = 0.05): cooperación mutua contra una copia de sí mismo, una marca por semilla.
function errores_exp3(error = 0.05)
    configs = [("TfT", GRIS, () -> Clasica(tit_for_tat)),
               ("solo ira", GRIS, () -> AgenteEmocional(Dinamica(), Ausente())),
               ("TfTT", GRIS, () -> Clasica(tit_for_two_tats)),
               ("completo", AZUL, () -> AgenteEmocional(Dinamica(), Dinamica()))]
    p = plot(; ylabel = "cooperación mutua (%)", ylims = (-5, 105), xlims = (0.4, length(configs) + 0.6),
             xticks = (1:length(configs), [c[1] for c in configs]), legend = false,
             title = "Contra sí mismo con un 5 % de errores (50 semillas)", size = (800, 520), estilo_base()...)
    rng = MersenneTwister(1)
    for (x, (_, color, crear)) in enumerate(configs)
        valores = [cooperacion_mutua(jugar(crear(), crear(); semilla = s, error)) for s in SEMILLAS]
        scatter!(p, x .+ 0.25 .* (rand(rng, length(valores)) .- 0.5), valores; color, markersize = 4,
                 markerstrokewidth = 0, alpha = 0.7)
        plot!(p, [x - 0.25, x + 0.25], fill(mean(valores), 2); color = TINTA, linewidth = 2.5)
        annotate!(p, x + 0.3, mean(valores), text(@sprintf("%.0f %%", mean(valores)), 9, TINTA, :left))
    end
    annotate!(p, length(configs) - 0.2, 0, text("2 semillas con errores en las rondas 1–2", 8, TINTA, :right))
    savefig(p, joinpath(RESULTADOS, "exp3_errores.png"))
end

# Experimento 2, rescate: desenlace de cada episodio, leído de resultados/exp2.csv (lo escribe exp2_dilemas.jl).
const DESENLACES = [("ayuda y sobreviven los dos", AZUL), ("ayuda, pero no sobrevive el rescatado", VERDE),
                    ("ayuda y no sobrevive el que ayuda", NARANJA), ("no ayuda", GRIS_CLARO)]

function desenlaces_rescate()
    episodios = Dict{Tuple{String,String},Vector{Int}}()
    for linea in Iterators.drop(eachline(joinpath(RESULTADOS, "exp2.csv")), 1)
        escenario, configuracion, resto = split(linea, '"')     # la configuración va entre comillas y lleva coma
        startswith(escenario, "rescate") || continue
        campos = split(resto, ',')                              # "", semilla, vivo1, vivo2, puntos, donaciones, …
        vivo1, vivo2, ayuda = campos[3] == "true", campos[4] == "true", parse(Int, campos[6]) > 0
        desenlace = !ayuda ? 4 : !vivo1 ? 3 : !vivo2 ? 2 : 1
        push!(get!(episodios, (chop(escenario), configuracion), Int[]), desenlace)
    end
    perfiles = ["egoísta", "empático", "neutro", "desacoplado"]
    filas = [(perfil, miedo) for miedo in ("sin miedo", "con miedo") for perfil in perfiles]
    ys = [i + (i > length(perfiles) ? 0.6 : 0) for i in eachindex(filas)]
    etiquetas = ["$perfil, $(miedo == "sin miedo" ? "sin m" : "con m")" for (perfil, miedo) in filas]
    paneles = map(enumerate((40, 80))) do (n, b0)
        p = plot(; xlims = (0, 100), ylims = (0.4, last(ys) + 0.6), yflip = true, legend = false, grid = false,
                 xlabel = "% de episodios", title = "Rescate, b₀ = $b0", estilo_base()..., tickfontsize = 11, guidefontsize = 12,
                 yticks = n == 1 ? (ys, etiquetas) : (ys, fill("", length(ys))))
        for (y, (perfil, miedo)) in zip(ys, filas)
            d = episodios[("rescate b0=$b0", "$perfil, $miedo")]
            x0 = 0.0
            for (k, (_, color)) in enumerate(DESENLACES)
                ancho = 100 * count(==(k), d) / length(d)
                ancho > 0 && plot!(p, Shape([x0, x0 + ancho, x0 + ancho, x0], [y - 0.38, y - 0.38, y + 0.38, y + 0.38]);
                                   color, linecolor = FONDO, linewidth = 1.5)
                x0 += ancho
            end
        end
        p
    end
    leyenda = plot(; framestyle = :none, legend = :top, legend_column = 2, legendfontsize = 11,
                   background_color = FONDO, foreground_color_legend = nothing)
    for (nombre, color) in DESENLACES
        plot!(leyenda, Shape([0, 0, 0], [0, 0, 0]); color, linecolor = FONDO, label = nombre)
    end
    savefig(plot(paneles..., leyenda; layout = @layout([a b; c{0.13h}]), size = (1000, 500), dpi = 150,
                 left_margin = 3Plots.mm, right_margin = 5Plots.mm, bottom_margin = 2Plots.mm),
            joinpath(RESULTADOS, "exp2_rescate.png"))
end

mkpath(RESULTADOS)
desenlaces_rescate()
curvas_supervivencia()
episodio(1)
sonda_exp3()
errores_exp3()
