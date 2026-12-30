# Evidencia: SKY-033 (Detección de anomalías simples en Gold)

- **Fecha:** 2026-12-29
- **Ticket:** `SKY-033` (#23)
- **Rama:** `feat/SKY-033-flight-anomalies`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/03_gold.sql`
- **Update ID:** `1599637e-8a1a-4083-af1d-4647ea25a7ff` (`COMPLETED`, 1 m 33 s)
- **Vista materializada creada:** `skylake.gold.flight_anomalies`

---

## 2. Tipos de anomalía documentados y distribución

| `anomaly_type` | Regla heurística | Filas detectadas | Aeronaves distintas |
|---|---|---:|---:|
| `descenso_brusco` | `on_ground = false AND baro_altitude_m > 3000 AND vertical_rate_ms < -20` | `154` | `150` |
| `squawk_7700_emergencia` | `squawk = '7700'` (emergencia general) | `30` | `30` |
| `squawk_7500_secuestro` | `squawk = '7500'` (interferencia ilícita / secuestro) | `19` | `19` |
| `squawk_7600_falla_radio` | `squawk = '7600'` (falla de comunicaciones) | `16` | `16` |
| **Total** | | **`219`** | — |

---

## 3. Revisión manual de 5 casos (estimación de falsos positivos)

Se cruzaron los casos de `skylake.gold.flight_anomalies` con `skylake.gold.dim_aircraft` (`is_current = true`) para evaluar contexto operacional:

| # | `anomaly_type` | `icao24` / `callsign` | Aeronave (`dim_aircraft`) | Datos observados | Diagnóstico manual |
|---:|---|---|---|---|---|
| 1 | `descenso_brusco` | `a808d5` / `ATAC31` | Dassault `MIRAGE F1 CR` (US) | `3,512.8 m`, `-114.44 m/s`, `(32.444, -113.379)` (Arizona) | **Falso positivo:** caza operado en entrenamiento táctico adversario (ATAC); maniobras de picado rápido son esperables. |
| 2 | `descenso_brusco` | `ae2efa` / `RNGR721` | Raytheon `T-6B Texan II` (US) | `3,490.0 m`, `-108.26 m/s`, `(28.778, -97.326)` (Texas) | **Falso positivo:** entrenador militar en maniobra acrobática combinada con ruido barométrico ADS-B. |
| 3 | `squawk_7500_secuestro` | `a32c3e` / `AAL570` | Boeing `737 MAX 8` — American Airlines | `alt_m = NULL`, `vrate_ms = NULL`, `(32.904, -97.035)` (DFW) | **Falso positivo:** aeronave en tierra en aeropuerto Dallas–Fort Worth; código transitorio de transpondedor en plataforma/mantenimiento. |
| 4 | `squawk_7600_falla_radio` | `a3426d` / `SFE1` | Leonardo `AW169` (US) | `alt_m = NULL`, `vrate_ms = NULL`, `(30.276, -97.734)` (Austin) | **Falso positivo:** helicóptero en tierra sin reporte de altitud ni tasa vertical. |
| 5 | `squawk_7700_emergencia` | `e80416` / `LAN778` | Airbus `A320 233` (Chile) | `8,801.1 m`, `-11.05 m/s`, `(-23.310, -45.146)` (cerca de São Paulo) | **Candidato plausible (requiere confirmación):** vuelo comercial en vuelo y descenso controlado (`~2,175 ft/min`); un solo snapshot no basta para distinguir evento sostenido de cambio momentáneo de squawk. |

### Conclusión sobre falsos positivos

- **Tasa estimada de falsos positivos en la muestra:** **80 % (4 de 5 casos)**.
- **Causas principales:** tráfico militar/entrenamiento acrobático en `descenso_brusco`, aeronaves en tierra (`baro_altitude_m IS NULL`) en reglas de `squawk`, y falta de confirmación temporal en múltiples snapshots consecutivos (la ingesta opera en cadencia de ~30 min).
- **Nota:** Estas reglas son heurísticas exploratorias con fines analíticos y **no constituyen un sistema de seguridad operacional**.

---

## 4. Verificación adicional local

- `uv run pytest`: `3 passed in 4.97s`.
