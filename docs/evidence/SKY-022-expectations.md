# Evidencia: SKY-022 (Expectations — calidad declarativa en Silver)

- **Fecha:** 2026-12-21
- **Ticket:** `SKY-022` (#15)
- **Rama:** `feat/SKY-022-expectations`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/02_silver.sql`
- **Update ID:** `eef505ca-0bb0-47ca-8e48-a33b5857e9a3` (`COMPLETED`, 55 s)
- **Procesamiento incremental observado en el update:**
  - `skylake.bronze.flight_states_raw`: `29` archivos nuevos procesados.
  - `skylake.silver.flight_positions_typed`: `48,855` filas nuevas (`167,927` acumuladas).
  - `skylake.silver.flight_positions_valid`: `167,927` filas procesadas (`dropped_records = 0`).

---

## 2. Reglas declarativas implementadas (`skylake.silver.flight_positions_valid`)

| Regla (`CONSTRAINT`) | Condición | Acción ante violación |
|---|---|---|
| `icao24_presente` | `icao24 IS NOT NULL AND length(icao24) = 6` | `ON VIOLATION DROP ROW` |
| `snapshot_presente` | `snapshot_ts IS NOT NULL` | `ON VIOLATION DROP ROW` |
| `posicion_presente` | `position_ts IS NOT NULL AND latitude IS NOT NULL AND longitude IS NOT NULL` | `ON VIOLATION DROP ROW` |
| `latitud_valida` | `latitude BETWEEN -90 AND 90` | `ON VIOLATION DROP ROW` |
| `longitud_valida` | `longitude BETWEEN -180 AND 180` | `ON VIOLATION DROP ROW` |
| `velocidad_plausible` | `velocity_ms IS NULL OR velocity_ms < 400` | Warn (solo métrica) |
| `altitud_plausible` | `baro_altitude_m IS NULL OR baro_altitude_m BETWEEN -500 AND 20000` | Warn (solo métrica) |

---

## 3. Métricas de `event_log`

Consulta ejecutada en `Serverless Starter Warehouse` (`63341ef5085658f5`, `statement_id: 01f1fd6a-4280-16c1-af86-1a51c11a3197`):

```sql
SELECT
  origin.flow_name,
  details:flow_progress:metrics:num_output_rows AS num_output_rows,
  details:flow_progress:data_quality:dropped_records AS dropped_records,
  details:flow_progress:data_quality:expectations AS expectations
FROM event_log('49ab89d2-2564-486b-a75b-e9306d08bac2')
WHERE origin.update_id = 'eef505ca-0bb0-47ca-8e48-a33b5857e9a3'
  AND event_type = 'flow_progress'
  AND details:flow_progress:data_quality IS NOT NULL;
```

Resultados para `skylake.silver.flight_positions_valid`:

| Regla | `passed_records` | `failed_records` | Acción |
|---|---:|---:|---|
| `icao24_presente` | `167,927` | `0` | `DROP ROW` |
| `snapshot_presente` | `167,927` | `0` | `DROP ROW` |
| `posicion_presente` | `167,927` | `0` | `DROP ROW` |
| `latitud_valida` | `167,927` | `0` | `DROP ROW` |
| `longitud_valida` | `167,927` | `0` | `DROP ROW` |
| `velocidad_plausible` | `167,922` | `5` | Warn (métrica) |
| `altitud_plausible` | `167,811` | `116` | Warn (métrica) |

---

## 4. Validación de conteos

Consulta ejecutada en `Serverless Starter Warehouse` (`statement_id: 01f1fd6a-3e7e-1526-822f-4bd2dd785b19`):

```sql
SELECT 'flight_positions_typed' AS tabla, count(*) AS filas
FROM skylake.silver.flight_positions_typed
UNION ALL
SELECT 'flight_positions_valid' AS tabla, count(*) AS filas
FROM skylake.silver.flight_positions_valid;
```

| Tabla | Filas |
|---|---:|
| `skylake.silver.flight_positions_typed` | `167,927` |
| `skylake.silver.flight_positions_valid` | `167,927` |

> **Observación:** Las reglas estructurales (`DROP ROW`) no tuvieron rechazos en este lote (0 filas descartadas), mientras que las reglas heurísticas en modo métrica detectaron `5` registros con `velocity_ms >= 400` y `116` con `baro_altitude_m` fuera del rango `[-500, 20000]`.
