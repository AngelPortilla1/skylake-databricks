# Evidencia: SKY-020 (Explotar y tipar estados en Silver)

- **Fecha:** 2026-12-13
- **Ticket:** `SKY-020` (#14)
- **Rama:** `feat/SKY-020-typed-silver`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/02_silver.sql`
- **Update ID:** `0c6589dc-281f-4b39-893f-b2e84b6cd9ac` (`COMPLETED`)

![DAG del pipeline skylake_pipeline con flight_positions_typed](SKY-020-pipeline-dag.jpg)

---

## 2. Validación de esquema (`DESCRIBE skylake.silver.flight_positions_typed`)

Consulta ejecutada en `Serverless Starter Warehouse` (`63341ef5085658f5`):

```sql
DESCRIBE skylake.silver.flight_positions_typed;
```

Todas las columnas presentan tipos explícitos (sin `array<string>`):

| col_name | data_type |
|---|---|
| `icao24` | `string` |
| `callsign` | `string` |
| `origin_country` | `string` |
| `snapshot_ts` | `timestamp` |
| `position_ts` | `timestamp` |
| `last_contact_ts` | `timestamp` |
| `longitude` | `double` |
| `latitude` | `double` |
| `baro_altitude_m` | `double` |
| `on_ground` | `boolean` |
| `velocity_ms` | `double` |
| `true_track_deg` | `double` |
| `vertical_rate_ms` | `double` |
| `geo_altitude_m` | `double` |
| `squawk` | `string` |
| `spi` | `boolean` |
| `position_source` | `int` |
| `category` | `int` |
| `_source_file` | `string` |
| `_ingested_at` | `timestamp` |

---

## 3. Conteo y muestra de registros

```sql
SELECT count(*) AS total_rows FROM skylake.silver.flight_positions_typed;
-- Resultado: 119072
```

Muestra de 3 filas:

| icao24 | callsign | origin_country | snapshot_ts | position_ts | latitude | longitude | baro_altitude_m | velocity_ms |
|---|---|---|---|---|---|---|---|---|
| `a3b88e` | `AAL3232` | `United States` | `2026-11-13T03:45:50.000Z` | `2026-11-13T03:45:49.000Z` | `32.9888` | `-110.1538` | `10789.92` | `248.61` |
| `a5955b` | `UPS1341` | `United States` | `2026-11-13T03:45:50.000Z` | `2026-11-13T03:45:49.000Z` | `29.5832` | `-81.3411` | `11285.22` | `258.08` |
| `a77ed1` | `N582RD` | `United States` | `2026-11-13T03:45:50.000Z` | `2026-11-13T03:45:49.000Z` | `29.4416` | `-98.6667` | `541.02` | `40.25` |
