# ADR-002: Deduplicación con AUTO CDC (SCD Tipo 1) y Materialized Views en Gold

- **Estado:** Aceptado
- **Fecha:** 2026-12-22
- **Ticket relacionado:** SKY-021

## Contexto

En la API de **OpenSky Network** (`/api/states/all`), una aeronave repite el mismo `position_ts` en snapshots consecutivos cuando no ha emitido una nueva posición ADS-B. Esto introduce duplicados lógicos por `(icao24, position_ts)` en `skylake.silver.flight_positions_valid`.

Además, en **Lakeflow Spark Declarative Pipelines**, una tabla de destino alimentada por `AUTO CDC` recibe operaciones de actualización (`UPDATE`/`MERGE`) sobre registros existentes, por lo que **no es una tabla *append-only***.

## Decisión

1. **Deduplicación en Silver con `AUTO CDC` SCD Tipo 1:**
   - Se define `skylake.silver.flight_positions` mediante `CREATE FLOW flight_positions_dedup AS AUTO CDC INTO skylake.silver.flight_positions`.
   - Clave primaria lógica: `KEYS (icao24, position_ts)`.
   - Criterio de ordenamiento: `SEQUENCE BY snapshot_ts` (conservando la observación del snapshot más reciente).
   - Estrategia: `STORED AS SCD TYPE 1`.
2. **Lectura en Gold mediante Materialized Views:**
   - Las tablas analíticas de la capa Gold (`skylake.gold.*`) que lean desde `skylake.silver.flight_positions` (o `skylake.silver.dim_aircraft_scd2`) se implementarán como **Materialized Views** (`CREATE OR REFRESH MATERIALIZED VIEW`) con lectura batch, **no** como `STREAMING TABLE`.

## Alternativas descartadas

1. **Usar `dropDuplicates` con *watermark* en una streaming table:**
   - *Motivo de descarte:* `dropDuplicates` conserva la primera aparición (no necesariamente la del `snapshot_ts` más reciente) y requiere gestionar estado de streaming con ventanas de *watermark* para evitar crecimiento indefinido.
2. **Leer `skylake.silver.flight_positions` como `STREAM(...)` desde Gold:**
   - *Motivo de descarte:* Una streaming table no admite lecturas incrementales sobre una fuente no *append-only* alimentada por `AUTO CDC` sin opciones especiales que pierden consistencia frente a actualizaciones previas. Las Materialized Views en Databricks Serverless resuelven este caso de forma nativa y declarativa.

## Consecuencias

- **Positivas:**
  - Cero duplicados garantizados por `(icao24, position_ts)` conservando siempre el snapshot más reciente.
  - Manejo declarativo de datos tardíos y fuera de orden gracias a `SEQUENCE BY snapshot_ts`.
  - Modelo Gold limpio y consistente con Materialized Views (incluyendo agregaciones, joins con `dim_aircraft_scd2` y Liquid Clustering).
- **Negativas / Trade-offs:**
  - `skylake.silver.flight_positions` no puede consumirse como streaming source aguas abajo en este pipeline.
