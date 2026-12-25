# Evidencia: SKY-023 (Dimensión de aeronaves con SCD Tipo 2 en Silver)

- **Fecha:** 2026-12-24
- **Ticket:** `SKY-023` (#18)
- **Rama:** `feat/SKY-023-aircraft-scd2`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/02_silver.sql`
- **Update ID:** `fb4d8569-edbf-48d9-8db3-044564a91392` (`COMPLETED`, 1 m 20 s)
- **Objetos creados:**
  - `skylake.silver.aircraft_staging`: normaliza `icao24` (`lower(trim(icao24))`) y extrae `snapshot_date` (`DATE`) desde `_source_file` (`aircraft_YYYY_MM.csv` → `YYYY-MM-01`).
  - `skylake.silver.dim_aircraft_scd2` + flujo `aircraft_scd2`: `AUTO CDC INTO ... KEYS (icao24) SEQUENCE BY snapshot_date COLUMNS * EXCEPT (snapshot_date) STORED AS SCD TYPE 2`.

---

## 2. Esquema verificado (`skylake.silver.dim_aircraft_scd2`)

Verificado con `databricks experimental aitools tools discover-schema skylake.silver.dim_aircraft_scd2`:

| col_name | data_type |
|---|---|
| `icao24` | `string` |
| `registration` | `string` |
| `manufacturer_name` | `string` |
| `model` | `string` |
| `operator_name` | `string` |
| `country` | `string` |
| `__START_AT` | `date` |
| `__END_AT` | `date` |

---

## 3. Verificación de conteos y unicidad de versión vigente

Consulta ejecutada en `Serverless Starter Warehouse`:

```sql
SELECT
  count(*) AS total_rows,
  count(DISTINCT icao24) AS distinct_icao24,
  sum(CASE WHEN __END_AT IS NULL THEN 1 ELSE 0 END) AS current_rows,
  sum(CASE WHEN __END_AT IS NOT NULL THEN 1 ELSE 0 END) AS closed_rows,
  (SELECT count(*) FROM (
    SELECT icao24 FROM skylake.silver.dim_aircraft_scd2
    GROUP BY icao24 HAVING count(*) > 1
  )) AS aircraft_with_history,
  (SELECT count(*) FROM (
    SELECT icao24 FROM skylake.silver.dim_aircraft_scd2
    WHERE __END_AT IS NULL GROUP BY icao24 HAVING count(*) > 1
  )) AS duplicate_current_versions
FROM skylake.silver.dim_aircraft_scd2;
```

| Métrica | Valor |
|---|---:|
| `total_rows` | `616,698` |
| `distinct_icao24` | `616,648` |
| `current_rows` (`__END_AT IS NULL`) | `616,648` |
| `closed_rows` (`__END_AT IS NOT NULL`) | `50` |
| `aircraft_with_history` (`count(*) > 1`) | `50` |
| `duplicate_current_versions` | `0` |

> Las `616,598` aeronaves sin cambios entre `aircraft_2026_11.csv` y `aircraft_2026_12.csv` mantienen una única fila vigente (`__START_AT = 2026-11-01`, `__END_AT IS NULL`), mientras que exactamente las `50` aeronaves modificadas presentan dos versiones.

---

## 4. Muestra del historial de cambios (`__START_AT` y `__END_AT`)

Consulta ejecutada en `Serverless Starter Warehouse`:

```sql
SELECT icao24, operator_name, __START_AT, __END_AT
FROM skylake.silver.dim_aircraft_scd2
WHERE icao24 IN (
  SELECT icao24 FROM skylake.silver.dim_aircraft_scd2
  GROUP BY icao24 HAVING count(*) > 1
)
ORDER BY icao24, __START_AT
LIMIT 10;
```

| `icao24` | `operator_name` | `__START_AT` | `__END_AT` |
|---|---|---|---|
| `00015f` | `Baf` | `2026-11-01` | `2026-12-01` |
| `00015f` | `Baf (Updated)` | `2026-12-01` | `NULL` |
| `0004fc` | `Royal Air Force` | `2026-11-01` | `2026-12-01` |
| `0004fc` | `Royal Air Force (Updated)` | `2026-12-01` | `NULL` |
| `000e28` | `Royal Air Force` | `2026-11-01` | `2026-12-01` |
| `000e28` | `Royal Air Force (Updated)` | `2026-12-01` | `NULL` |
| `001245` | `Royal Air Force` | `2026-11-01` | `2026-12-01` |
| `001245` | `Royal Air Force (Updated)` | `2026-12-01` | `NULL` |
| `0013ab` | `Royal Air Force` | `2026-11-01` | `2026-12-01` |
| `0013ab` | `Royal Air Force (Updated)` | `2026-12-01` | `NULL` |
