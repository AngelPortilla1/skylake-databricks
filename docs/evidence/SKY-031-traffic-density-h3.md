# Evidencia: SKY-031 (Densidad de tráfico con H3 en Gold)

- **Fecha:** 2026-12-27
- **Ticket:** `SKY-031` (#21)
- **Rama:** `feat/SKY-031-traffic-density-h3`
- **Estado:** Completado

---

## 1. Comparación de resolución H3 (resolución 4 vs 5)

Antes de materializar la tabla se compararon ambas resoluciones sobre `skylake.gold.fact_flight_positions` (`on_ground = false`):

| Resolución H3 | Celdas distintas | Filas celda-hora | Promedio obs./celda-hora | Evaluación para mapa continental |
|---|---:|---:|---:|---|
| **Resolución 4** (`~1,770 km²`) | `6,310` | `96,446` | `1.85` | **Elegida:** agrupa hubs y corredores aéreos sin fragmentación excesiva y reutiliza `h3_r4`. |
| Resolución 5 (`~253 km²`) | `23,919` | `145,058` | `1.23` | Descartada: ~3.8× más celdas y alta dispersión para el bounding box continental. |

---

## 2. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/03_gold.sql`
- **Update ID:** `cd3473a8-ac27-462a-aa07-3da262945725` (`COMPLETED`, 1 m 23 s)
- **Vista materializada creada:** `skylake.gold.traffic_density_h3` (`CLUSTER BY (position_hour)`)

Resumen verificado en `Serverless Starter Warehouse`:

| Métrica | Valor |
|---|---|
| `total_rows` | `102,010` |
| `distinct_cells` | `6,393` |
| `min_hour` | `2026-11-13T03:00:00.000Z` |
| `max_hour` | `2026-12-27T23:00:00.000Z` |

---

## 3. Top 10 hexágonos más densos (últimas 24 horas)

```sql
WITH bounds AS (
  SELECT max(position_hour) AS max_hr
  FROM skylake.gold.traffic_density_h3
)
SELECT
  h3_cell,
  sum(aircraft_count)            AS total_aircraft_hours,
  sum(observations)              AS total_observations,
  round(avg(avg_altitude_m), 1)  AS avg_altitude_m,
  round(avg(avg_velocity_ms) * 3.6, 1) AS avg_speed_kmh,
  round(avg(center_lat), 4)      AS center_lat,
  round(avg(center_lon), 4)      AS center_lon
FROM skylake.gold.traffic_density_h3, bounds
WHERE position_hour >= bounds.max_hr - INTERVAL 24 HOURS
GROUP BY h3_cell
ORDER BY total_observations DESC
LIMIT 10;
```

| # | `h3_cell` | `total_observations` | `avg_altitude_m` | `avg_speed_kmh` | `center_lat` | `center_lon` | Referencia geográfica aproximada |
|---:|---|---:|---:|---:|---:|---:|---|
| 1 | `595682491889614847` | `94` | `2,158.0` | `403.0` | `25.9091` | `-80.1759` | Miami / Fort Lauderdale (MIA/FLL) |
| 2 | `595157432137678847` | `77` | `1,927.2` | `221.1` | `32.8881` | `-96.9983` | Dallas–Fort Worth (DFW) |
| 3 | `595678858347282431` | `61` | `1,542.0` | `335.8` | `29.9950` | `-95.3412` | Houston (IAH) |
| 4 | `595157664065912831` | `56` | `2,129.2` | `357.3` | `32.6378` | `-97.1380` | Área sur DFW / Arlington |
| 5 | `595683041645428735` | `55` | `1,817.8` | `329.6` | `28.4518` | `-81.3319` | Orlando (MCO) |
| 6 | `595673249119993855` | `53` | `3,070.7` | `334.0` | `27.8684` | `-82.6143` | Tampa Bay (TPA) |
| 7 | `595207709024845823` | `51` | `1,116.8` | `235.0` | `32.7983` | `-117.1639` | San Diego (SAN) |
| 8 | `595682500479549439` | `51` | `1,192.0` | `333.9` | `26.2210` | `-80.2316` | Broward / Fort Lauderdale norte |
| 9 | `595683067415232511` | `47` | `3,473.8` | `408.5` | `28.7827` | `-81.1584` | Sanford / norte de Orlando |
| 10 | `595157646886043647` | `39` | `3,272.2` | `305.3` | `32.6519` | `-96.7579` | Dallas sur |

---

## 4. Verificación adicional local

- `uv run pytest`: `3 passed in 8.30s`.
