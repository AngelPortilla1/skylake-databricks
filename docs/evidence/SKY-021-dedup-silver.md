# Evidencia: SKY-021 (Deduplicación con AUTO CDC Tipo 1 en Silver)

- **Fecha:** 2026-12-22
- **Ticket:** `SKY-021` (#16)
- **Rama:** `feat/SKY-021-dedup-silver`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/02_silver.sql`
- **Update ID:** `5737b9c1-39ce-46da-b5e1-03bf3777e310` (`COMPLETED`, 1 m 06 s)
- **Métricas incrementales del update (`event_log`, `statement_id: 01f1fe89-6bcf-1ce3-ba28-c65c23695f01`):**
  - `skylake.bronze.flight_states_raw`: `6` archivos nuevos procesados.
  - `skylake.silver.flight_positions_typed`: `8,873` filas nuevas.
  - `skylake.silver.flight_positions_valid`: `8,873` filas nuevas válidas.
  - `flight_positions_dedup` (`AUTO CDC` SCD Tipo 1): `num_upserted_rows = 176,477`.

---

## 2. Verificación de cero duplicados

Consulta ejecutada en `Serverless Starter Warehouse` (`63341ef5085658f5`, `statement_id: 01f1fe89-6658-13e7-a7b4-eb39ab6938f8`):

```sql
SELECT icao24, position_ts, count(*) AS c
FROM skylake.silver.flight_positions
GROUP BY icao24, position_ts
HAVING count(*) > 1;
```

- **Resultado:** `0` filas devueltas (`total_row_count: 0`).

---

## 3. Conteo comparativo (valid vs deduplicada)

Consulta ejecutada en `Serverless Starter Warehouse` (`statement_id: 01f1fe89-6a64-16ee-8c2c-e13953c6b3ef`):

```sql
SELECT 'flight_positions_valid' AS tabla, count(*) AS filas
FROM skylake.silver.flight_positions_valid
UNION ALL
SELECT 'flight_positions' AS tabla, count(*) AS filas
FROM skylake.silver.flight_positions;
```

| Tabla | Filas |
|---|---:|
| `skylake.silver.flight_positions_valid` | `176,800` |
| `skylake.silver.flight_positions` | `176,477` |

- **Duplicados eliminados por `(icao24, position_ts)`:** `323` filas (conservando la observación del `snapshot_ts` más reciente).

---

## 4. Decisión de arquitectura relacionada

- [`docs/decisions/ADR-002-auto-cdc-y-materialized-views.md`](../decisions/ADR-002-auto-cdc-y-materialized-views.md) — explica el uso de `AUTO CDC` SCD Tipo 1 en Silver y la necesidad de usar **Materialized Views** en Gold.
