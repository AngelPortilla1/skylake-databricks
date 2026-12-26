# Evidencia: SKY-025 (Checks de calidad en SQL para Silver)

- **Fecha:** 2026-12-26
- **Ticket:** `SKY-025` (#19)
- **Rama:** `feat/SKY-025-silver-sql-checks`
- **Estado:** Completado

---

## 1. Archivo de checks versionado

- **Ruta:** [`tests/sql/silver_checks.sql`](../../tests/sql/silver_checks.sql)
- **Contrato:** Cada consulta SQL verifica una invariante crítica de la capa Silver y **debe devolver `0` filas**. Se ejecuta tras cada actualización de `skylake_pipeline` y quedará automatizado en CI durante la Etapa 6.

---

## 2. Resultados de ejecución en Databricks

Consultas ejecutadas sobre `Serverless Starter Warehouse` (`63341ef5085658f5`) mediante `databricks experimental aitools tools query --profile skylake-dev`:

| # | Check | Consulta | Filas devueltas | Estado |
|---:|---|---|---:|---|
| 1 | Cero duplicados en `silver.flight_positions` | `SELECT icao24, position_ts FROM skylake.silver.flight_positions GROUP BY 1, 2 HAVING count(*) > 1` | `0` (`[]`) | PASS |
| 2 | Coordenadas en rango válido | `SELECT * FROM skylake.silver.flight_positions WHERE latitude NOT BETWEEN -90 AND 90 OR longitude NOT BETWEEN -180 AND 180` | `0` (`[]`) | PASS |
| 3 | Única versión vigente en `silver.dim_aircraft_scd2` | `SELECT icao24 FROM skylake.silver.dim_aircraft_scd2 WHERE __END_AT IS NULL GROUP BY icao24 HAVING count(*) > 1` | `0` (`[]`) | PASS |

---

## 3. Verificación adicional local

- `uv run pytest`: `3 passed in 5.30s` (`tests/test_load_sample.py`).
