# Evidencia: SKY-030 (Modelo dimensional en Gold)

- **Fecha:** 2026-12-26
- **Ticket:** `SKY-030` (#20)
- **Rama:** `feat/SKY-030-gold-dimensional-model`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo nuevo:** `src/pipelines/03_gold.sql` (descubierto automáticamente por el glob `src/pipelines/**`)
- **Update ID:** `5cc3c6aa-bec8-447f-86d5-f6a3b3848ec0` (`COMPLETED`, 1 m 20 s)
- **Vistas materializadas creadas:**
  - `skylake.gold.fact_flight_positions` (`CLUSTER BY (position_date, icao24)`, incluye `h3_longlatash3(longitude, latitude, 4) AS h3_r4`)
  - `skylake.gold.dim_aircraft`
  - `skylake.gold.dim_country`
  - `skylake.gold.dim_time`

---

## 2. Conteos y cobertura espacial H3

Consultas ejecutadas en `Serverless Starter Warehouse` (`63341ef5085658f5`):

```sql
SELECT 'fact_flight_positions' AS tabla, count(*) AS filas FROM skylake.gold.fact_flight_positions
UNION ALL SELECT 'dim_aircraft', count(*) FROM skylake.gold.dim_aircraft
UNION ALL SELECT 'dim_country', count(*) FROM skylake.gold.dim_country
UNION ALL SELECT 'dim_time', count(*) FROM skylake.gold.dim_time;
```

| Tabla (`skylake.gold.*`) | Filas |
|---|---:|
| `fact_flight_positions` | `196,460` |
| `dim_aircraft` | `616,698` |
| `dim_country` | `91` |
| `dim_time` | `10,201` |

Cobertura de `h3_longlatash3(..., 4)` en `fact_flight_positions`:
- `total = 196,460`, `with_h3_r4 = 196,460` (**100 % poblado**), `distinct_h3_cells = 6,332`.

---

## 3. Consulta analítica de ejemplo (hecho + 3 dimensiones)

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

Muestra (top 5 filas devueltas):

| `date` | `hour_of_day` | `is_weekend` | `country_name` | `operator_name` | `observations` | `unique_aircraft` | `avg_speed_kmh` |
|---|---:|---|---|---|---:|---:|---:|
| `2026-12-11` | `17` | `false` | `United States` | `Sin operador` | `1,754` | `1,754` | `410.4` |
| `2026-11-13` | `18` | `false` | `United States` | `Sin operador` | `1,724` | `1,724` | `426.7` |
| `2026-12-18` | `19` | `false` | `United States` | `Sin operador` | `1,718` | `1,718` | `453.3` |
| `2026-12-26` | `18` | `true` | `United States` | `Sin operador` | `1,653` | `1,653` | `523.1` |
| `2026-12-16` | `18` | `false` | `United States` | `Sin operador` | `1,639` | `1,639` | `430.5` |

---

## 4. Documentación relacionada

- Diagrama y grano del modelo: [`docs/model.md`](../model.md)
- Hallazgo sobre soporte nativo de H3 en Free Edition serverless: [`docs/free-edition-findings.md`](../free-edition-findings.md)
- Pruebas unitarias locales (`uv run pytest`): `3 passed in 3.70s`.
