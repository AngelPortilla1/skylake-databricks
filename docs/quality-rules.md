# Catálogo de Reglas de Calidad en Silver (`flight_positions`)

Este documento centraliza las reglas de calidad aplicadas sobre `skylake.silver.flight_positions_typed` en [`src/pipelines/02_silver.sql`](../src/pipelines/02_silver.sql) para mantener sincronizadas:

1. Las **Expectations declarativas** de `skylake.silver.flight_positions_valid`.
2. La **tabla de cuarentena** `skylake.silver.rejected_records` (`reject_reason`).

---

## 1. Reglas estructurales (`ON VIOLATION DROP ROW` ↔ Cuarentena)

Cada regla con severidad `DROP ROW` en `flight_positions_valid` tiene su condición complementaria exacta (por leyes de De Morgan) en el `WHERE` y en el `CASE ... END AS reject_reason` de `rejected_records`.

> **Orden de precedencia:** Cuando un registro incumple más de una condición, `CASE` asigna el primer motivo según el orden de prioridad de la tabla.

| Prioridad | `CONSTRAINT` en `flight_positions_valid` | Condición válida (`EXPECT`) | Condición de cuarentena (`rejected_records`) | `reject_reason` |
|---:|---|---|---|---|
| 1 | `icao24_presente` | `icao24 IS NOT NULL AND length(icao24) = 6` | `icao24 IS NULL OR length(icao24) <> 6` | `icao24_invalido` |
| 2 | `snapshot_presente` | `snapshot_ts IS NOT NULL` | `snapshot_ts IS NULL` | `snapshot_nulo` |
| 3 | `posicion_presente` | `position_ts IS NOT NULL AND latitude IS NOT NULL AND longitude IS NOT NULL` | `latitude IS NULL OR longitude IS NULL OR position_ts IS NULL` | `sin_posicion` |
| 4 | `latitud_valida` | `latitude BETWEEN -90 AND 90` | `latitude NOT BETWEEN -90 AND 90` | `latitud_fuera_de_rango` |
| 5 | `longitud_valida` | `longitude BETWEEN -180 AND 180` | `longitude NOT BETWEEN -180 AND 180` | `longitud_fuera_de_rango` |

### Invariante de reconciliación

Dado que ambas tablas leen como stream desde `skylake.silver.flight_positions_typed` con predicados mutuamente excluyentes y colectivamente exhaustivos (antes de la deduplicación `AUTO CDC` en `flight_positions`), siempre debe cumplirse:

```text
count(skylake.silver.flight_positions_typed) = count(skylake.silver.flight_positions_valid) + count(skylake.silver.rejected_records)
```

---

## 2. Reglas heurísticas en modo observación (solo métrica en `event_log`)

Estas reglas no llevan cláusula `ON VIOLATION DROP ROW`, por lo que **no descartan filas** de `flight_positions_valid` ni deben incluirse en el filtro `WHERE` de `rejected_records` (hacerlo rompería el invariante de reconciliación):

| `CONSTRAINT` | Condición esperada (`EXPECT`) | Acción |
|---|---|---|
| `velocidad_plausible` | `velocity_ms IS NULL OR velocity_ms < 400` | Registra conteo en `event_log` (se analiza en Gold `flight_anomalies`) |
| `altitud_plausible` | `baro_altitude_m IS NULL OR baro_altitude_m BETWEEN -500 AND 20000` | Registra conteo en `event_log` |

---

## 3. Procedimiento al agregar o modificar reglas

Cada vez que se agregue, elimine o edite una regla con `ON VIOLATION DROP ROW` en `flight_positions_valid`:

1. Actualizar la cláusula `CONSTRAINT` en `skylake.silver.flight_positions_valid` (`src/pipelines/02_silver.sql`).
2. Actualizar de forma simétrica tanto el `CASE ... END AS reject_reason` como el `WHERE` en `skylake.silver.rejected_records`.
3. Actualizar la tabla de la sección 1 de este documento.
4. Verificar tras la actualización de `skylake_pipeline` que el invariante `typed = valid + rejected_records` se mantiene exacto (`diferencia = 0`).
