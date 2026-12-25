CREATE OR REFRESH STREAMING TABLE skylake.silver.flight_positions_typed
COMMENT 'Estados de OpenSky explotados y tipados. Incluye registros invalidos.'
AS SELECT
  s[0]                                     AS icao24,
  trim(s[1])                               AS callsign,
  s[2]                                     AS origin_country,
  to_timestamp(try_cast(r.time AS BIGINT)) AS snapshot_ts,
  to_timestamp(try_cast(s[3]   AS BIGINT)) AS position_ts,
  to_timestamp(try_cast(s[4]   AS BIGINT)) AS last_contact_ts,
  try_cast(s[5]  AS DOUBLE)                AS longitude,
  try_cast(s[6]  AS DOUBLE)                AS latitude,
  try_cast(s[7]  AS DOUBLE)                AS baro_altitude_m,
  try_cast(s[8]  AS BOOLEAN)               AS on_ground,
  try_cast(s[9]  AS DOUBLE)                AS velocity_ms,
  try_cast(s[10] AS DOUBLE)                AS true_track_deg,
  try_cast(s[11] AS DOUBLE)                AS vertical_rate_ms,
  try_cast(s[13] AS DOUBLE)                AS geo_altitude_m,
  s[14]                                    AS squawk,
  try_cast(s[15] AS BOOLEAN)               AS spi,
  try_cast(s[16] AS INT)                   AS position_source,
  try_cast(s[17] AS INT)                   AS category,
  r._source_file,
  r._ingested_at
FROM STREAM(skylake.bronze.flight_states_raw) AS r
LATERAL VIEW explode(r.states) e AS s;

CREATE OR REFRESH STREAMING TABLE skylake.silver.flight_positions_valid (
  CONSTRAINT icao24_presente EXPECT (icao24 IS NOT NULL AND length(icao24) = 6) ON VIOLATION DROP ROW,
  CONSTRAINT snapshot_presente EXPECT (snapshot_ts IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT posicion_presente EXPECT (position_ts IS NOT NULL AND latitude IS NOT NULL AND longitude IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT latitud_valida EXPECT (latitude BETWEEN -90 AND 90) ON VIOLATION DROP ROW,
  CONSTRAINT longitud_valida EXPECT (longitude BETWEEN -180 AND 180) ON VIOLATION DROP ROW,
  CONSTRAINT velocidad_plausible EXPECT (velocity_ms IS NULL OR velocity_ms < 400),
  CONSTRAINT altitud_plausible EXPECT (baro_altitude_m IS NULL OR baro_altitude_m BETWEEN -500 AND 20000)
)
COMMENT 'Posiciones que superan las reglas de calidad declarativas.'
AS SELECT * FROM STREAM(skylake.silver.flight_positions_typed);

CREATE OR REFRESH STREAMING TABLE skylake.silver.flight_positions
COMMENT 'Posiciones validas y sin duplicados (clave: icao24 + position_ts).';

CREATE FLOW flight_positions_dedup AS AUTO CDC INTO skylake.silver.flight_positions
FROM STREAM(skylake.silver.flight_positions_valid)
KEYS (icao24, position_ts)
SEQUENCE BY snapshot_ts
STORED AS SCD TYPE 1;

CREATE OR REFRESH STREAMING TABLE skylake.silver.rejected_records
COMMENT 'Registros que no superan las reglas de calidad estructurales, con el motivo de rechazo.'
AS SELECT
  *,
  CASE
    WHEN icao24 IS NULL OR length(icao24) <> 6 THEN 'icao24_invalido'
    WHEN snapshot_ts IS NULL THEN 'snapshot_nulo'
    WHEN latitude IS NULL OR longitude IS NULL OR position_ts IS NULL THEN 'sin_posicion'
    WHEN latitude NOT BETWEEN -90 AND 90 THEN 'latitud_fuera_de_rango'
    WHEN longitude NOT BETWEEN -180 AND 180 THEN 'longitud_fuera_de_rango'
  END AS reject_reason
FROM STREAM(skylake.silver.flight_positions_typed)
WHERE icao24 IS NULL OR length(icao24) <> 6
   OR snapshot_ts IS NULL
   OR latitude IS NULL OR longitude IS NULL OR position_ts IS NULL
   OR latitude NOT BETWEEN -90 AND 90
   OR longitude NOT BETWEEN -180 AND 180;

CREATE OR REFRESH STREAMING TABLE skylake.silver.aircraft_staging
COMMENT 'Staging limpio del catalogo de aeronaves con fecha de snapshot extraida del nombre de archivo.'
AS SELECT
  lower(trim(icao24)) AS icao24,
  registration,
  manufacturer_name,
  model,
  operator_name,
  country,
  to_date(concat(regexp_extract(_source_file, 'aircraft_([0-9]{4}_[0-9]{2})', 1), '_01'), 'yyyy_MM_dd') AS snapshot_date
FROM STREAM(skylake.bronze.aircraft_db)
WHERE icao24 IS NOT NULL;

CREATE OR REFRESH STREAMING TABLE skylake.silver.dim_aircraft_scd2
COMMENT 'Aeronaves con historial de cambios (SCD Tipo 2).';

CREATE FLOW aircraft_scd2 AS AUTO CDC INTO skylake.silver.dim_aircraft_scd2
FROM STREAM(skylake.silver.aircraft_staging)
KEYS (icao24)
SEQUENCE BY snapshot_date
COLUMNS * EXCEPT (snapshot_date)
STORED AS SCD TYPE 2;
