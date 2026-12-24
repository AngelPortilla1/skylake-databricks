# Evidencia: SKY-024 (Cuarentena con motivo de rechazo en Silver)

- **Fecha:** 2026-12-23
- **Ticket:** `SKY-024` (#17)
- **Rama:** `feat/SKY-024-rejected-records`
- **Estado:** Completado

---

## 1. Ejecución del pipeline

- **Pipeline:** `skylake_pipeline` (`49ab89d2-2564-486b-a75b-e9306d08bac2`)
- **Archivo:** `src/pipelines/02_silver.sql`
- **Update ID:** `77f4d18f-db5e-4710-8e5b-168f478d9239` (`COMPLETED`, 1 m 20 s)
- **Métricas incrementales del update (`event_log`):**
  - `skylake.bronze.flight_states_raw`: `4` archivos nuevos procesados.
  - `skylake.silver.flight_positions_typed`: `5,855` filas nuevas (`182,655` acumuladas).
  - `skylake.silver.flight_positions_valid`: `5,855` filas nuevas (`dropped_records = 0`).
  - `skylake.silver.rejected_records`: `0` filas rechazadas (lectura completa del stream histórico de `flight_positions_typed`).

---

## 2. Esquema verificado (`skylake.silver.rejected_records`)

Verificado con `databricks experimental aitools tools discover-schema skylake.silver.rejected_records`: conserva las 20 columnas tipadas de `flight_positions_typed` más `reject_reason` (`string`).

---

## 3. Cuadre de conteos y distribución por motivo de rechazo

Consultas ejecutadas sobre `Serverless Starter Warehouse`:

```sql
SELECT reject_reason, count(*) AS n
FROM skylake.silver.rejected_records
GROUP BY reject_reason
ORDER BY n DESC;
```

- **Resultado:** `0` filas.

```sql
SELECT
  (SELECT count(*) FROM skylake.silver.flight_positions_typed) AS typed_rows,
  (SELECT count(*) FROM skylake.silver.flight_positions_valid) AS valid_rows,
  (SELECT count(*) FROM skylake.silver.rejected_records) AS rejected_rows,
  (SELECT count(*) FROM skylake.silver.rejected_records WHERE reject_reason IS NULL) AS null_reason_rows,
  (SELECT count(*) FROM skylake.silver.flight_positions_typed)
    - ((SELECT count(*) FROM skylake.silver.flight_positions_valid)
       + (SELECT count(*) FROM skylake.silver.rejected_records)) AS diff;
```

| Métrica | Valor |
|---|---:|
| `typed_rows` (`skylake.silver.flight_positions_typed`) | `182,655` |
| `valid_rows` (`skylake.silver.flight_positions_valid`) | `182,655` |
| `rejected_rows` (`skylake.silver.rejected_records`) | `0` |
| `null_reason_rows` (`reject_reason IS NULL`) | `0` |
| **`diff` (`typed - (valid + rejected)`)** | **`0`** |

---

## 4. Validación unitaria de las 5 reglas de `reject_reason` en Databricks SQL

Para comprobar que las cinco ramas del `CASE` y el filtro `WHERE` clasifican todos los motivos sin contaminar las tablas append-only de producción con filas sintéticas, se ejecutó la expresión exacta sobre un lote de casos borde en Databricks SQL:

```sql
WITH test_cases (case_id, icao24, snapshot_ts, position_ts, latitude, longitude) AS (
  VALUES
    ('1_valid',     'a1b2c3', TIMESTAMP '2026-12-23 00:00:00', TIMESTAMP '2026-12-23 00:00:00',   4.7110, -74.0721),
    ('2_bad_icao',  'abc',    TIMESTAMP '2026-12-23 00:00:00', TIMESTAMP '2026-12-23 00:00:00',   4.7110, -74.0721),
    ('3_null_snap', 'a1b2c3', CAST(NULL AS TIMESTAMP),         TIMESTAMP '2026-12-23 00:00:00',   4.7110, -74.0721),
    ('4_no_pos',    'a1b2c3', TIMESTAMP '2026-12-23 00:00:00', CAST(NULL AS TIMESTAMP),          CAST(NULL AS DOUBLE), CAST(NULL AS DOUBLE)),
    ('5_bad_lat',   'a1b2c3', TIMESTAMP '2026-12-23 00:00:00', TIMESTAMP '2026-12-23 00:00:00', -95.0000, -74.0721),
    ('6_bad_lon',   'a1b2c3', TIMESTAMP '2026-12-23 00:00:00', TIMESTAMP '2026-12-23 00:00:00',   4.7110, 185.0000)
)
SELECT
  case_id,
  CASE
    WHEN icao24 IS NULL OR length(icao24) <> 6 THEN 'icao24_invalido'
    WHEN snapshot_ts IS NULL THEN 'snapshot_nulo'
    WHEN latitude IS NULL OR longitude IS NULL OR position_ts IS NULL THEN 'sin_posicion'
    WHEN latitude NOT BETWEEN -90 AND 90 THEN 'latitud_fuera_de_rango'
    WHEN longitude NOT BETWEEN -180 AND 180 THEN 'longitud_fuera_de_rango'
  END AS reject_reason
FROM test_cases
WHERE icao24 IS NULL OR length(icao24) <> 6
   OR snapshot_ts IS NULL
   OR latitude IS NULL OR longitude IS NULL OR position_ts IS NULL
   OR latitude NOT BETWEEN -90 AND 90
   OR longitude NOT BETWEEN -180 AND 180
ORDER BY case_id;
```

| `case_id` | `reject_reason` |
|---|---|
| `2_bad_icao` | `icao24_invalido` |
| `3_null_snap` | `snapshot_nulo` |
| `4_no_pos` | `sin_posicion` |
| `5_bad_lat` | `latitud_fuera_de_rango` |
| `6_bad_lon` | `longitud_fuera_de_rango` |

*(El caso `1_valid` queda excluido por el `WHERE`, confirmando partición disjunta entre `flight_positions_valid` y `rejected_records`).*

---

## 5. Análisis del dato real y documentación relacionada

- **¿Por qué `sin_posicion = 0` en nuestros snapshots reales?** En una consulta global sin filtros a `/api/states/all`, OpenSky devuelve miles de transpondedores Mode-S activos que aún no reportan coordenadas GPS (`latitude`, `longitude` y `time_position` en `null`). Sin embargo, como en `src/ingestion/opensky_to_volume.py` consultamos con *bounding box* sobre América Latina (`lamin=-56, lomin=-120, lamax=33, lomax=-30`) para acotar créditos de OpenSky y cuota de compute en Free Edition, el servidor de OpenSky aplica un filtro espacial previo que descarta de origen cualquier vector sin latitud/longitud válidas. La tabla `rejected_records` actúa como red de seguridad ante JSON malformados, fallos de conversión (`try_cast`) o futuras cargas sin filtro espacial.
- **Documentación sincronizada:** [`docs/quality-rules.md`](../quality-rules.md) y [`docs/free-edition-findings.md`](../free-edition-findings.md).
