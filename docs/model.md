# Modelo Dimensional de la Capa Gold (`skylake.gold`)

La capa Gold implementa un **esquema en estrella (*star schema*)** construido mediante **Materialized Views** en [`src/pipelines/03_gold.sql`](../src/pipelines/03_gold.sql) dentro del pipeline declarativo `skylake_pipeline`.

> **¿Por qué Materialized Views?** Las tablas Silver `flight_positions` y `dim_aircraft_scd2` son alimentadas mediante `AUTO CDC` (SCD Tipo 1 y Tipo 2), por lo que reciben actualizaciones/merges y no son *append-only*. Las Materialized Views en serverless permiten lecturas batch consistentes con refresco incremental automático (ver [`ADR-002`](decisions/ADR-002-auto-cdc-y-materialized-views.md)).

---

## 1. Definición de grano

| Tabla (`skylake.gold.*`) | Tipo | Grano | Contenido principal |
|---|---|---|---|
| `fact_flight_positions` | Hecho | Una observación válida y deduplicada de una aeronave en un instante (`icao24`, `position_ts`) | Métricas de vuelo (altitud barométrica/geométrica, velocidad, rumbo, tasa vertical, `on_ground`, `squawk`), índice espacial H3 (`h3_r4`) y claves hacia dimensiones (`icao24`, `origin_country`, `position_hour`, `position_date`). Clusterizada con `CLUSTER BY (position_date, icao24)`. |
| `dim_aircraft` | Dimensión (SCD2) | Una versión histórica de una aeronave (`icao24`, `valid_from`) | Atributos del catálogo OpenSky (`registration`, `manufacturer_name`, `model`, `operator_name`, `country`) y vigencia temporal (`valid_from`, `valid_to`, `is_current`). |
| `dim_country` | Dimensión | Un país de origen (`country_name`) | Catálogo de países presentes en las observaciones de vuelo. |
| `dim_time` | Dimensión | Una hora calendario (`hour_ts`, desde `2026-11-01` hasta `2027-12-31`) | Fecha (`date`), hora del día (`hour_of_day`), día de la semana (`day_of_week`) e indicador de fin de semana (`is_weekend`). |

---

## 2. Diagrama del modelo dimensional

```mermaid
erDiagram
    fact_flight_positions {
        string icao24 FK
        timestamp position_ts PK
        date position_date
        timestamp position_hour FK
        string origin_country FK
        string callsign
        double latitude
        double longitude
        double baro_altitude_m
        double geo_altitude_m
        double velocity_ms
        double true_track_deg
        double vertical_rate_ms
        boolean on_ground
        string squawk
        bigint h3_r4
    }

    dim_aircraft {
        string icao24 PK
        date valid_from PK
        date valid_to
        boolean is_current
        string registration
        string manufacturer_name
        string model
        string operator_name
        string country
    }

    dim_country {
        string country_name PK
    }

    dim_time {
        timestamp hour_ts PK
        date date
        int hour_of_day
        int day_of_week
        boolean is_weekend
    }

    dim_aircraft ||--o{ fact_flight_positions : "icao24 + vigencia [valid_from, valid_to)"
    dim_country ||--o{ fact_flight_positions : "country_name = origin_country"
    dim_time ||--o{ fact_flight_positions : "hour_ts = position_hour"
```

---

## 3. Consulta analítica de ejemplo (hecho + dimensiones)

La siguiente consulta une el hecho `fact_flight_positions` con `dim_time`, `dim_country` y la versión histórica vigente en la fecha del vuelo de `dim_aircraft` (join temporal `[valid_from, valid_to)`):

```sql
SELECT
  t.date,
  t.hour_of_day,
  t.is_weekend,
  c.country_name,
  COALESCE(a.operator_name, 'Sin operador') AS operator_name,
  count(*) AS observations,
  count(DISTINCT f.icao24) AS unique_aircraft,
  round(avg(f.velocity_ms) * 3.6, 1) AS avg_speed_kmh
FROM skylake.gold.fact_flight_positions f
INNER JOIN skylake.gold.dim_time t
  ON f.position_hour = t.hour_ts
INNER JOIN skylake.gold.dim_country c
  ON f.origin_country = c.country_name
LEFT JOIN skylake.gold.dim_aircraft a
  ON f.icao24 = a.icao24
 AND f.position_date >= a.valid_from
 AND (f.position_date < a.valid_to OR a.valid_to IS NULL)
WHERE f.on_ground = false
GROUP BY ALL
ORDER BY observations DESC
LIMIT 10;
```
