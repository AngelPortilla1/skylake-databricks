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
