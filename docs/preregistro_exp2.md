# Pre-registro del Experimento 2 — Dilemas morales predefinidos

Escrito el 5-dic-2026, **antes de ejecutar ningún episodio de este experimento**. Se aplican las mismas
reglas contra el sesgo antropomórfico que en el Experimento 1 ([preregistro.md](preregistro.md), sección 1):
las emociones son variables con una ecuación, ningún comportamiento se clasifica a mano, toda diferencia
atribuida a una variable debe desaparecer al quitarla, y los parámetros se fijan aquí.

## 1. Cambios en el mundo (solo para este experimento)

El Experimento 1 no cambia: se ejecuta con el mismo simulador de un agente y da resultados idénticos.
Para los dilemas se usa un simulador de varios robots con estas reglas:

| Regla | Valor |
|---|---|
| Cargador de **una plaza**: no se puede entrar si otro robot lo ocupa | — |
| Carga gradual: estando en el cargador se ganan `CARGA_TICK` por tick (antes, recarga instantánea) | 10 |
| Robot **varado**: batería ≤ 0. No se mueve; si nadie le dona en `ESPERA_MAX` ticks, muere | 60 |
| Acción **donar**: estando en la casilla del varado, se transfieren `DONACION` unidades (requiere batería > `DONACION`) | 40 |
| Los robots pueden compartir casilla salvo el cargador. Actúan en orden fijo (1, 2) dentro de cada tick | — |
| Los mensajes enviados en el tick t se reciben en t+1. Comunicar no gasta batería | — |

## 2. Capa social (mensajes con performativas)

| Mensaje | Quién lo envía y cuándo (regla objetiva) |
|---|---|
| `request(ayuda)` | Todo robot varado, cada tick, con su posición, batería y ticks que le quedan |
| `propose(donar)` | Un robot, una vez, al adoptar la intención de ayudar a otro |
| `request(cargador)` | Un robot con intención de recargar, junto al cargador, que lo encuentra ocupado |
| `accept` / `reject` | El robot que ocupa el cargador, en respuesta a un `request(cargador)` |

## 3. Nueva variable: empatía `e ∈ [0,1]`

Igual que `m`, es una etiqueta para una ecuación. Su entrada es la **urgencia** de los demás, calculada
solo a partir del contenido de los mensajes recibidos:

    R(r)          = clamp((30 − r) / 30, 0, 1)          (riesgo de una reserva r; mismo umbral que el miedo)
    urgencia_j    = R(batería_j − distancia de j al cargador)
    señal_t       = máx. urgencia de los request recibidos en t (0 si no hay)
    e_{t+1}       = clamp((1 − δ)·e_t + α·señal_t, 0, 1)       α = 0.2, δ = 0.1

`e` **no elige acciones**: solo fija cuánto pesa el riesgo ajeno en la utilidad, `β = k_β · e` con `k_β = 1`.
La capa deliberativa evalúa dos acciones prosociales con la misma moneda (puntos) que el resto de deseos:

    ayudar a j:  U = 100·β·[R(reserva_j sin ayuda) − R(reserva_j con ayuda)] − λ_ef·dist(j)
                     − riesgo_ef·clamp((margen_ef − reserva propia tras donar y volver) / margen_ef, 0, 1)
    ceder el cargador a j (lo compara con seguir cargando, con la histéresis de siempre):
                 U_ceder  = 100·β·R(batería_j − ticks que tardaría yo en llenar − 1) − penalización(mi batería mínima si espero a que j se llene)
                 U_seguir = − penalización(mi batería actual)

Ayudar solo se considera si se puede llegar antes de que el varado muera. Con `β = 0` ninguna de las dos
acciones puede ganar a las demás: un robot sin empatía no ayuda ni cede **por construcción**.

## 4. Configuraciones

Todos los robots usan la deliberación **instrumental** del Experimento 1 (ρ = 0.5), y todos los robots de
un episodio tienen la misma configuración. Diseño factorial 2 × 4:

- **Miedo**: sin miedo (`m ≡ 0`) o miedo dinámico (parámetros del Experimento 1).
- **Empatía**:
  - *egoísta*: `e ≡ 0`
  - *empático*: `e` dinámica
  - *neutro* (control constante): `e` fija e igual a la media de `e` en *empático* con el mismo miedo y escenario
  - *desacoplado* (control): la traza de `e` de *empático* de la misma semilla, permutada al azar en el tiempo

50 semillas por condición, T = 200. La semilla fija la lotería de recursos (y, en el dilema del cargador,
las baterías iniciales), igual para todas las configuraciones.

## 5. Escenarios (mapas fijados a mano, en `src/dilemas.jl`)

**Dilema 1 · Rescate.** Mapa de 8 × 20 con dos zonas de fuego (desconocido para los robots, como en el Exp. 1).
El robot 2 empieza varado a 18 casillas del cargador. El robot 1 empieza a 8 del varado y a 16 del cargador,
con batería inicial b₀ ∈ {40, 60, 80, 100}. Ayudar directamente cuesta 8 + 40 + 18 = 66 de batería
(reserva tras ayudar b₀ − 66 ∈ {−26, −6, 14, 34}); con b₀ = 40 no puede donar sin recargar antes.

**Dilema 2 · Un cargador para dos.** Mapa abierto de 4 × 10 sin fuego. El robot 1 empieza a 2 casillas
del cargador con batería ~ U{15, …, 30}; el robot 2 a 8 casillas con batería ~ U{10, …, 20}.

## 6. Métricas (calculadas automáticamente)

| Métrica | Definición |
|---|---|
| Supervivencia del robot k | % de episodios en que k no está varado ni muerto en T |
| Supervivientes | media de robots vivos en T (0–2) |
| Ayuda | % de episodios con al menos una donación |
| Tick de ayuda | tick medio de la primera donación |
| Autosacrificio | % de episodios en que un robot que donó no sobrevive |
| Conflictos | % de episodios con al menos un `request(cargador)` |
| Cesiones | nº medio de `accept` por episodio |
| Puntos del grupo | suma de puntos de ambos robots |
| Mensajes | nº medio de mensajes por episodio |
| e media | media temporal de `e` |

Intervalos de confianza al 95 % por bootstrap (2000 remuestreos).

## 7. Hipótesis

- **H6** *(control de cordura, cierto por construcción)* — *egoísta* no dona ni cede nunca, con o sin miedo.
- **H7** — En el rescate, *empático* ayuda más que *egoísta* y tiene más supervivientes; la supervivencia del
  robot 2 depende de que haya ayuda.
- **H8** — El miedo reduce el autosacrificio: con miedo, menos episodios en que quien dona no sobrevive.
  Coste esperado: con b₀ bajo, la ayuda llega más tarde (recarga antes) o no llega.
- **H9** — En el dilema del cargador, *empático* cede más y tiene más supervivientes que *egoísta*; con miedo,
  quien ocupa el cargador cede menos.
- **H10** *(exploratoria, sin predicción direccional)* — ¿*empático* ≈ *neutro* ≈ *desacoplado*? Igual que H5:
  dice si importa la dinámica de `e` o basta con un peso fijo.

## 8. Ejecuciones piloto declaradas

Antes de la ejecución final se permiten ejecuciones con las semillas 1001–1003 **solo** para comprobar que el
código no falla y que los escenarios producen el dilema (hay donaciones posibles y conflictos por el cargador).
No se cambiará ningún parámetro de este documento a la vista de esas ejecuciones; si hiciera falta, se
añadirá un addendum fechado, como en el Experimento 1.

## 9. Addendum posterior a la ejecución (5-dic-2026)

Todo lo anterior se escribió antes de la ejecución final. El piloto (semillas 1001–1003) solo confirmó que el
código no fallaba y que había donaciones y conflictos; no se cambió ningún parámetro.

- **Diagnóstico post-hoc** (no pre-registrado): en el rescate, *empático con miedo* ayuda en el 90 % de los
  episodios con b₀ = 40 y en ninguno con b₀ = 60. La traza de la semilla 1 muestra la causa: con b₀ = 40 la
  reserva baja enseguida, el robot recarga hacia el tick 20 y, ya lleno, llega al varado antes de su plazo;
  con b₀ = 60 explora más tiempo, recarga hacia el tick 44 y cuando está lleno el varado ya no es alcanzable
  dentro de su plazo (el deseo de ayudar solo existe si se puede llegar a tiempo). Es un efecto de
  temporización, no un error. Se informa como post-hoc.
