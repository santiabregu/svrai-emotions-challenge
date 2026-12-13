# Pre-registro del Experimento 3 — Dilema del Prisionero iterado con ira y gratitud

Escrito el 13-dic-2026, **antes de ejecutar ningún episodio de este experimento**, y subido al repositorio en
un commit propio, anterior al código que lo ejecuta, para que la fecha de git lo acredite. Se aplican las mismas
reglas contra el sesgo antropomórfico que en los experimentos anteriores ([preregistro.md](preregistro.md),
sección 1):
- las emociones son variables con una ecuación;
- ningún comportamiento se clasifica a mano;
- toda diferencia atribuida a una variable debe desaparecer al quitarla;
- todos los parámetros se fijan aquí.

**Pregunta.** ¿Basta con dos variables que solo acumulan lo que hace el rival (`i`, «ira», y `g`, «gratitud») y
que solo modulan un parámetro de la utilidad para que aparezca una estrategia parecida a Tit-for-Tat (TfT)?
¿En qué se parece y en qué se diferencia, medido de forma objetiva?

## 1. Juego

Dilema del Prisionero iterado de la Práctica 5 (`clase5.jl`), reimplementado sin Agents.jl:
- 100 rondas por partida;
- acciones C (cooperar) y D (desertar);
- pagos para el jugador que elige la fila:

| | rival C | rival D |
|---|---|---|
| **C** | 3 | 0 |
| **D** | 5 | 1 |

**Errores de ejecución.** Con probabilidad `ε` se ejecuta la acción contraria a la elegida, de forma
independiente para cada jugador y cada ronda. Los dos jugadores observan las acciones ejecutadas, no las
elegidas. Se usan dos condiciones:
- **sin errores**: `ε = 0`, que es el torneo de clase;
- **con errores**: `ε = 0.05`.

**Números aleatorios comunes.** Cada puesto de la partida (jugador 1 y jugador 2) tiene un generador para sus
errores y otro para las jugadas de la estrategia Aleatoria. Los dos se fijan con la semilla, y los errores se
sortean en todas las rondas. Así, con la misma semilla, todas las configuraciones sufren los mismos errores en
las mismas rondas y se enfrentan a las mismas jugadas de Aleatoria.

En este experimento no hay mundo físico, así que no interviene la capa reactiva. La capa social se reduce a
observar la acción del rival.

## 2. Agente emocional

### 2.1 Capa deliberativa (utilidad)

El agente valora cada acción por sus puntos esperados más un peso `w` por los puntos esperados del rival.
Supone siempre que el rival coopera con probabilidad 1/2: no intenta predecirlo.

    U(C) = ½·3 + ½·0 + w·(½·3 + ½·5) = 1.5 + 4w
    U(D) = ½·5 + ½·1 + w·(½·0 + ½·1) = 3 + 0.5w
    elige C si U(C) ≥ U(D)   ⇔   w ≥ 3/7 ≈ 0.43

**Por qué la probabilidad es fija.** Si el agente estimara la probabilidad de cooperación del rival (con un
`w` fijo), cooperaría más cuanto *menos* coopera el rival:
- con `w = 0.5` y la certeza de que el rival coopera, U(C) = 4.5 y U(D) = 5, así que deserta;
- con la certeza de que el rival deserta, U(C) = 2.5 y U(D) = 1.5, así que coopera.

Además, una predicción aprendida podría producir reciprocidad por sí sola, y la ablación no la separaría de la
de las emociones. Con la probabilidad fija, todo cambio de conducta procede de `w`.

### 2.2 Capa emocional

Se usa la misma ecuación y los mismos parámetros que `m` y `e` (`α = 0.2`, `δ = 0.1`), y el mismo código
(`valor_emocion`). Ambas variables empiezan en 0. Tras cada ronda `t`, con la acción ejecutada por el rival:

    i_{t+1} = clamp((1 − δ)·i_t + α·[rival jugó D en t], 0, 1)
    g_{t+1} = clamp((1 − δ)·g_t + α·[rival jugó C en t], 0, 1)

La ira sube con cualquier D del rival, también cuando el agente había desertado en esa ronda.

### 2.3 Modulación (lo único que hacen las emociones)

    w = w₀ + k_g·g − k_i·i        con w₀ = 0.5, k_g = k_i = 1

Valores:
- `w₀ = 0.5` es el peso inicial, sin historia. Está por encima de 3/7, así que el agente empieza cooperando.
- La decisión de la ronda `t` usa `g` e `i` actualizadas con las rondas 1…t−1.
- Combinando 2.1 y 2.3, el agente coopera si `g − i ≥ 3/7 − 0.5 ≈ −0.071`.

## 3. Configuraciones

Las variantes del agente emocional (todas con la capa deliberativa de 2.1):

| Configuración | `i` | `g` | Papel |
|---|---|---|---|
| **completo** | dinámica | dinámica | caso central |
| **solo ira** | dinámica | ≡ 0 | ablación de la gratitud |
| **solo gratitud** | ≡ 0 | dinámica | ablación de la ira |
| **sin emociones** | ≡ 0 | ≡ 0 | ablación completa (`w ≡ 0.5`) |
| **constante** | ≡ media | ≡ media | control: cada variable fija en su media en *completo* (todas las partidas y semillas de la misma condición de error) |
| **desacoplada** | permutada | permutada | control: las trazas de *completo* contra el mismo rival y con la misma semilla, permutadas en el tiempo con **la misma** permutación para `i` y `g` |

En las dos últimas filas, la traza es la secuencia de valores de la variable a lo largo de las 100 rondas.

**Estrategias de referencia** (de `clase5.jl`):
- Siempre-C;
- Siempre-D;
- TfT: empieza con C y luego repite la última acción del rival;
- TfTT: D solo si el rival jugó D en las dos últimas rondas;
- Rencorosa: D para siempre tras la primera D del rival;
- Aleatoria: C o D con probabilidad 1/2.

**Torneo.** Cada configuración y cada estrategia de referencia juega una partida contra cada una de las 6
estrategias de referencia y contra sí misma, en ambas condiciones de error.
- El jugador evaluado ocupa el puesto 1.
- En la partida contra sí mismo, cada copia usa sus propias variables (y, en *desacoplada*, su propia traza).
- Semillas 1–50.

**Sondas** (sin errores). Son rivales con guion fijo:
- C en las rondas 1–20;
- D en las rondas 21…20+k;
- C desde la ronda 21+k hasta la 100;
- con k ∈ {1, 2, 3, 5, 10}.

Se aplican a las 6 configuraciones y a TfT, TfTT y Rencorosa.

**Sensibilidad** (declarada). Se repite *completo* con `w₀ ∈ {0.3, 0.7}` en el torneo y en las sondas.

## 4. Métricas (calculadas automáticamente)

| Métrica | Definición |
|---|---|
| Coincidencia con TfT | % de rondas en que la acción *elegida* coincide con la que elegiría TfT ante la misma historia ejecutada del rival (ronda 1: C) |
| Coincidencia con Rencorosa / TfTT / Siempre-C | ídem con esas estrategias |
| Cooperación | % de rondas en que elige C |
| Pago | puntos por ronda del jugador evaluado, y del rival |
| Cooperación mutua | % de rondas en que ambas acciones ejecutadas son C |
| Pago en el torneo | media del pago por ronda sobre los 7 rivales |
| Traiciones toleradas (sonda) | `j` tal que la primera D propia tras la ronda 20 ocurre en la ronda 21 + j; «no responde» si no hay D propia hasta la ronda 21 + k |
| Cooperaciones para perdonar (sonda) | si respondió: `f` tal que la primera C propia posterior ocurre en la ronda 21 + k + f |
| `i` y `g` medias | media temporal de cada variable |

Intervalos de confianza al 95 % por bootstrap (2000 remuestreos) sobre las 50 semillas.

## 5. Hipótesis

Las predicciones numéricas de H13 y H14 se han calculado a mano con las ecuaciones de la sección 2, antes de
programar. Si el código no las reproduce, hay un error en el código.

- **H11** *(control de cordura, cierto por construcción)*:
  - *sin emociones* y *solo gratitud* eligen C en el 100 % de las rondas (`w ≥ 0.5 > 3/7`); contra Siempre-D
    sin errores obtienen 0 puntos por ronda;
  - *constante* juega una estrategia incondicional; se espera Siempre-C, porque la media de `g − i` será
    mayor que −0.071.
- **H12** — Sin errores, *completo* elige C en ≥ 95 % de las rondas contra Siempre-C, TfT, TfTT, Rencorosa y
  contra sí mismo, y elige D en ≥ 95 % contra Siempre-D (la predicción es C en la ronda 1 y D desde la ronda 2).
  Al quitar la ira (*solo gratitud*), la D contra Siempre-D desaparece.
- **H13** *(no es TfT exacto)* — En las sondas, *completo*:
  - con k ≤ 4 no responde;
  - con k = 5 responde tras la 5.ª D y perdona tras 1 C;
  - con k = 10 responde tras la 5.ª D y perdona tras 3 C.

  TfT responde tras la 1.ª D y perdona tras 1 C. Frente a un rival que deserta desde la ronda 1 (Siempre-D),
  *completo* responde en la ronda 2, como TfT.
- **H14** — *Solo ira* se parece a Rencorosa:
  - en las sondas responde tras la 1.ª D y tarda en perdonar entre 10 C (k = 1) y 26 C (k = 10);
  - contra Aleatoria, coincide más con Rencorosa que con TfT.
- **H15** — Con errores, *completo* contra sí mismo tiene más cooperación mutua y más pago por ronda que TfT
  contra TfT. Motivo: una D aislada no basta para que *completo* responda (H13), así que un error no inicia la
  cadena de represalias que sufre TfT.
- **H16** *(exploratoria, sin predicción direccional salvo la indicada)* — Comparación de *completo* con
  *constante* y *desacoplada*: se espera que *desacoplada* coincida menos con TfT que *completo*. Se
  informará también del puesto de *completo* en el torneo, por pago medio, frente a las estrategias de
  referencia, con y sin errores, y del efecto de `w₀` en la sensibilidad.

Tabla de predicciones para las sondas (traiciones toleradas / cooperaciones para perdonar; «—» = no responde;
«∞» = no perdona):

| | k=1 | k=2 | k=3 | k=5 | k=10 |
|---|---|---|---|---|---|
| TfT | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| TfTT | — | 2 / 1 | 2 / 1 | 2 / 1 | 2 / 1 |
| Rencorosa | 1 / ∞ | 1 / ∞ | 1 / ∞ | 1 / ∞ | 1 / ∞ |
| completo | — | — | — | 5 / 1 | 5 / 3 |
| solo ira | 1 / 10 | 1 / 16 | 1 / 20 | 1 / 24 | 1 / 26 |

## 6. Ejecuciones piloto declaradas

Antes de la ejecución final se permiten ejecuciones con las semillas 1001–1003 **solo** para comprobar que el
código no falla. No se cambiará ningún parámetro de este documento a la vista de esas ejecuciones. Si hiciera
falta un cambio, se añadirá un addendum fechado y se marcará como post-hoc todo lo que dependa de él.

## 7. Addendum posterior a la ejecución (13-dic-2026)

Todo lo anterior se escribió y se subió a GitHub antes de la ejecución final, y no se cambió ningún parámetro.

- **Piloto.** Las semillas 1001–1003 solo sirvieron para comprobar que el código no fallaba. Las sondas no
  dependen de la semilla, así que el piloto ya mostró sus valores finales; coincidieron con la tabla de la
  sección 5, calculada a mano antes de programar.
- **Nota sobre el control desacoplado (por construcción, no es un resultado).** La cooperación de
  *desacoplada* es idéntica a la de *completo* contra cada rival. La acción de cada ronda depende solo del par
  (`i`, `g`) de esa ronda, y la permutación conjunta conserva todos los pares: el control juega las mismas
  jugadas en otro orden. Por tanto, solo informa de *cuándo* se coopera (coincidencia con TfT y pagos), no de
  *cuánto*.
- **Diagnóstico post-hoc** (no pre-registrado). Con errores, *completo* contra sí mismo coopera mutuamente entre
  el 83 % y el 96 % en 48 de las 50 semillas, y el 0 % en las semillas 25 y 41. En la 25 se equivocan los dos
  jugadores en la ronda 1; en la 41, el jugador 1 en las rondas 1 y 2. En ambos casos, antes de que la
  gratitud se haya acumulado. Cada agente reacciona como ante un rival
  que deserta desde el principio (H13: respuesta inmediata), y los dos quedan en deserción mutua. De ahí no se
  sale, porque perdonar exige varias C seguidas del rival, que solo pueden aparecer por errores. Se informa
  en `resultados/exp3.md` como post-hoc.
