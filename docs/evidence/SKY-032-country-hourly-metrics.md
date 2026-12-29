# Evidencia: SKY-032 (Métricas por país y hora en Gold)

- **Fecha:** 2026-12-28
- **Ticket:** `SKY-032` (#22)
- **Rama:** `feat/SKY-032-country-hourly-metrics`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/03_gold.sql`
- **Update ID:** `9b04e6e1-7e2d-42d0-a4db-e77c8ebf1bb9` (`COMPLETED`, 1 m 32 s)
- **Vista materializada creada:** `skylake.gold.country_hourly_metrics` (`CLUSTER BY (position_hour)`)

---

## 2. Validación de unicidad y cuadre con `fact_flight_positions`

Consulta ejecutada en `Serverless Starter Warehouse` (`63341ef5085658f5`):

```sql
SELECT
  count(*) AS total_rows,
  count(DISTINCT origin_country) AS distinct_countries,
  count(DISTINCT position_hour) AS distinct_hours,
  sum(observations) AS metrics_observations,
  (SELECT count(*) FROM skylake.gold.fact_flight_positions WHERE origin_country IS NOT NULL) AS fact_observations,
  sum(observations) - (SELECT count(*) FROM skylake.gold.fact_flight_positions WHERE origin_country IS NOT NULL) AS diff,
  (SELECT count(*) FROM (
    SELECT origin_country, position_hour
    FROM skylake.gold.country_hourly_metrics
    GROUP BY 1, 2
    HAVING count(*) > 1
  )) AS duplicate_keys
FROM skylake.gold.country_hourly_metrics;
```

| Métrica | Valor |
|---|---:|
| `total_rows` | `4,102` |
| `distinct_countries` | `94` |
| `distinct_hours` | `174` |
| `metrics_observations` | `213,016` |
| `fact_observations` | `213,016` |
| **`diff`** | **`0`** |
| **`duplicate_keys`** | **`0`** |

---

## 3. Top 10 países por observaciones acumuladas

| # | `origin_country` | `active_hours` | `total_observations` | `on_ground_observations` | `avg_speed_kmh` | `avg_altitude_m` |
|---:|---|---:|---:|---:|---:|---:|
| 1 | `United States` | `166` | `157,784` | `14,579` | `542.9` | `6,116.9` |
| 2 | `Brazil` | `152` | `17,455` | `823` | `640.6` | `7,541.6` |
| 3 | `Mexico` | `153` | `11,930` | `945` | `647.2` | `8,315.0` |
| 4 | `Chile` | `153` | `6,033` | `735` | `641.8` | `8,045.2` |
| 5 | `Canada` | `151` | `4,365` | `267` | `736.5` | `9,513.2` |
| 6 | `Colombia` | `151` | `2,723` | `958` | `358.9` | `6,389.0` |
| 7 | `Panama` | `150` | `2,627` | `243` | `701.0` | `8,939.8` |
| 8 | `Argentina` | `151` | `2,578` | `220` | `613.1` | `7,705.8` |
| 9 | `Spain` | `144` | `1,054` | `80` | `760.6` | `9,874.4` |
| 10 | `Costa Rica` | `90` | `685` | `142` | `182.5` | `1,684.7` |

---

## 4. Verificación adicional local

- `uv run pytest`: `3 passed in 4.04s`.
