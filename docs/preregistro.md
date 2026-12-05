# Pre-registro del Experimento 1 — «¿Quiere sobrevivir?»

Este documento fija **antes de ejecutar ningún experimento** qué se va a medir, cómo y qué se espera.
Su objetivo es que ninguna conclusión dependa de interpretar a posteriori el comportamiento de los agentes:
todas las afirmaciones del informe deben poder comprobarse con las métricas de abajo, calculadas
automáticamente a partir de la simulación.

## 1. Reglas para evitar el sesgo antropomórfico

1. **El miedo es una variable, no un estado mental.** En el código es `m ∈ [0,1]`. La palabra «miedo» es
   solo una etiqueta; su definición completa es la ecuación de la sección 3.
2. **Ningún comportamiento se clasifica a mano.** No se dirá «el agente parece asustado/prudente». Se
   usarán exclusivamente las métricas de la sección 4, definidas aquí antes de ver datos.
3. **Ablación y controles.** Toda diferencia atribuida a `m` debe desaparecer al quitar `m` (`m ≡ 0`).
   Además se separa *qué parte* del efecto se debe a la dinámica de `m` con dos controles: `m` constante
   (igual a su media) y `m` desacoplada (misma distribución de valores, permutada al azar en el tiempo).
4. **Mismos mapas y misma lotería de recursos** para todas las configuraciones (números aleatorios comunes:
   misma semilla ⇒ mismo mundo).
5. **Parámetros fijados de antemano** (sección 3). Solo se varía el umbral del miedo, y únicamente en el
   análisis de sensibilidad declarado.

## 2. Configuraciones (diseño factorial 2×2 + controles)

|                         | sin miedo (`m ≡ 0`) | con miedo (`m` dinámica) |
|-------------------------|---------------------|--------------------------|
| **Miope** (ρ = 0)       | A                   | A+miedo                  |
| **Instrumental** (ρ = 0.5) | B                | B+miedo                  |

- **Miope**: solo valora puntos inmediatos; no tiene ninguna regla sobre la batería (corresponde a la
  versión (a) de la propuesta).
- **Instrumental**: solo valora puntos, pero sabe que morir le hace perder los puntos futuros, estimados
  en ρ puntos por tick restante (versión (b)). No tiene ninguna regla explícita de batería: la
  supervivencia solo aparece porque conviene para sumar puntos.
- **+miedo**: el mismo agente con la capa emocional activada (versión (c)).
- **Controles** para A+miedo y B+miedo: `constante` y `desacoplado` (ver regla 3).
- **Línea base**: agente aleatorio.

50 semillas por configuración, horizonte T = 400 ticks.

## 3. Definición operacional de `m` y de su efecto

Reserva de batería: `reserva = batería − coste de volver al cargador` (según lo que el agente cree del mapa).

    amenaza_t = max( clamp((umbral − reserva_t)/umbral, 0, 1),  peso_fuego · [fuego adyacente] )
    m_{t+1}   = clamp( (1 − δ)·m_t + α·amenaza_t, 0, 1 )

`m` **no elige acciones**. Solo modula tres parámetros de la capa deliberativa:

    λ_ef       = λ · (1 + k_λ · m)              (peso del coste energético)
    margen_ef  = margen + k_margen · m          (reserva que se considera segura)
    riesgo_ef  = ρ · (T − t) + k_riesgo · m     (penalización por quedar por debajo del margen)

Utilidad de una opción `o` (recoger, recargar, explorar):

    U(o) = valor(o) − λ_ef · coste(o) − riesgo_ef · clamp((margen_ef − reserva(o)) / margen_ef, 0, 1)

Valores fijados: α = 0.2, δ = 0.1, umbral = 30, peso_fuego = 0.5, k_λ = 1, k_margen = 30, k_riesgo = 100,
λ = 0.4, margen = 1, histéresis = 3, ρ ∈ {0, 0.5}.

## 4. Métricas (calculadas automáticamente)

| Métrica | Definición |
|---|---|
| Supervivencia | % de episodios con batería > 0 al llegar a T |
| t final | tick de muerte (o T si sobrevive) |
| Puntos | suma de valores recogidos |
| Batería al recargar | batería media en el momento de llegar al cargador |
| Reserva mínima | mínimo de `batería − coste real de volver` en el episodio |
| Recargas | nº de llegadas al cargador |
| Pasos por fuego | nº de movimientos a una casilla con fuego |
| Muertes tardías | % de episodios que acaban con muerte en los últimos 50 ticks |
| m medio | media temporal de `m` |

Intervalos de confianza al 95 % por bootstrap (2000 remuestreos).

## 5. Hipótesis

- **H1** — A sobrevive menos que B. *(Sin regla de batería ni horizonte, no hay supervivencia.)*
- **H2** — B sobrevive en la mayoría de episodios, pero sus muertes se concentran al final del episodio
  (muertes tardías > 0) y, si se duplica T, ese tramo de muertes se desplaza con T.
  *(Firma de la supervivencia instrumental: desaparece cuando ya no compensa.)*
- **H3** — B+miedo frente a B: mayor batería al recargar, mayor reserva mínima y menos muertes tardías;
  probablemente menos puntos (coste de la prudencia).
- **H4** — A+miedo sobrevive mucho más que A, sin ninguna regla de batería ni razonamiento sobre el futuro.
- **H5** *(exploratoria, sin predicción direccional)* — ¿Se comporta igual `m` dinámica que `m` constante
  o desacoplada? Si `constante ≈ dinámica`, el «miedo» equivale funcionalmente a un parámetro fijo más
  conservador; si `desacoplado < dinámica`, lo que importa es el acoplamiento de `m` a los eventos.

## 6. Análisis de sensibilidad declarado

- Umbral del miedo ∈ {10, 20, 30, 40, 50} para A+miedo y B+miedo.
- Horizonte T ∈ {400, 800} para B y B+miedo (prueba de H2).

## 7. Addendum posterior a la primera ejecución (14-nov-2026)

Todo lo anterior se escribió antes de ejecutar ningún experimento. Tras la primera ejecución:

- **Aclaración omitida arriba**: el agente conoce muros y cargador, pero **no el fuego**; lo descubre cuando
  la capa reactiva veta un paso hacia un fuego que no estaba en sus creencias. Esto ya estaba
  implementado antes de la primera ejecución.
- **Análisis post-hoc añadido** (no pre-registrado): B moría pronto (tick ~92–100) en vez de al final. El
  diagnóstico mostró que la causa es el fuego desconocido: B vuelve al cargador con la batería justa y un
  fuego imprevisto en la vuelta la agota. Para probar H2 sin esa confusión se repite la prueba del
  horizonte con el fuego conocido (`conoce_fuego = true`). Se informa como post-hoc, separado de los
  resultados pre-registrados.
