CREATE OR REFRESH MATERIALIZED VIEW skylake.gold.fact_flight_positions
COMMENT 'Observaciones de posicion por aeronave.'
CLUSTER BY (position_date, icao24)
AS SELECT
  p.icao24,
  p.callsign,
  p.origin_country,
  p.position_ts,
  CAST(p.position_ts AS DATE)           AS position_date,
  date_trunc('HOUR', p.position_ts)     AS position_hour,
  p.latitude,
  p.longitude,
  p.baro_altitude_m,
  p.geo_altitude_m,
  p.velocity_ms,
  p.true_track_deg,
  p.vertical_rate_ms,
  p.on_ground,
  p.squawk,
  h3_longlatash3(p.longitude, p.latitude, 4) AS h3_r4
FROM skylake.silver.flight_positions p;

CREATE OR REFRESH MATERIALIZED VIEW skylake.gold.dim_aircraft
COMMENT 'Dimension de aeronaves con historial de vigencia (SCD Tipo 2).'
AS SELECT
  icao24,
  registration,
  manufacturer_name,
  model,
  operator_name,
  country,
  __START_AT        AS valid_from,
  __END_AT          AS valid_to,
  (__END_AT IS NULL) AS is_current
FROM skylake.silver.dim_aircraft_scd2;

CREATE OR REFRESH MATERIALIZED VIEW skylake.gold.dim_country
COMMENT 'Dimension de paises de origen de las aeronaves.'
AS SELECT DISTINCT
  origin_country AS country_name
FROM skylake.silver.flight_positions
WHERE origin_country IS NOT NULL;

CREATE OR REFRESH MATERIALIZED VIEW skylake.gold.dim_time
COMMENT 'Dimension horaria de calendario (2026-11-01 a 2027-12-31).'
AS SELECT
  h                       AS hour_ts,
  CAST(h AS DATE)         AS date,
  hour(h)                 AS hour_of_day,
  dayofweek(h)            AS day_of_week,
  dayofweek(h) IN (1, 7)  AS is_weekend
FROM (
  SELECT explode(
    sequence(
      to_timestamp('2026-11-01'),
      to_timestamp('2027-12-31'),
      INTERVAL 1 HOUR
    )
  ) AS h
);

CREATE OR REFRESH MATERIALIZED VIEW skylake.gold.traffic_density_h3
COMMENT 'Densidad de trafico por hexagono H3 (resolucion 4) y hora.'
CLUSTER BY (position_hour)
AS SELECT
  h3_r4                  AS h3_cell,
  position_hour,
  count(DISTINCT icao24) AS aircraft_count,
  count(*)               AS observations,
  avg(baro_altitude_m)   AS avg_altitude_m,
  avg(velocity_ms)       AS avg_velocity_ms,
  avg(latitude)          AS center_lat,
  avg(longitude)         AS center_lon
FROM skylake.gold.fact_flight_positions
WHERE on_ground = false AND h3_r4 IS NOT NULL
GROUP BY h3_r4, position_hour;

CREATE OR REFRESH MATERIALIZED VIEW skylake.gold.country_hourly_metrics
COMMENT 'Metricas horarias por pais de origen.'
CLUSTER BY (position_hour)
AS SELECT
  origin_country,
  position_hour,
  count(DISTINCT icao24) AS active_aircraft,
  avg(velocity_ms) * 3.6 AS avg_speed_kmh,
  avg(baro_altitude_m)   AS avg_altitude_m,
  count_if(on_ground)    AS observations_on_ground,
  count(*)               AS observations
FROM skylake.gold.fact_flight_positions
WHERE origin_country IS NOT NULL
GROUP BY origin_country, position_hour;

CREATE OR REFRESH MATERIALIZED VIEW skylake.gold.flight_anomalies
COMMENT 'Anomalias heuristicas por reglas: descenso brusco y squawk de emergencia.'
AS
SELECT
  icao24,
  callsign,
  origin_country,
  position_ts,
  latitude,
  longitude,
  baro_altitude_m,
  vertical_rate_ms,
  squawk,
  'descenso_brusco' AS anomaly_type
FROM skylake.gold.fact_flight_positions
WHERE on_ground = false AND baro_altitude_m > 3000 AND vertical_rate_ms < -20
UNION ALL
SELECT
  icao24,
  callsign,
  origin_country,
  position_ts,
  latitude,
  longitude,
  baro_altitude_m,
  vertical_rate_ms,
  squawk,
  CASE squawk
    WHEN '7500' THEN 'squawk_7500_secuestro'
    WHEN '7600' THEN 'squawk_7600_falla_radio'
    WHEN '7700' THEN 'squawk_7700_emergencia'
  END AS anomaly_type
FROM skylake.gold.fact_flight_positions
WHERE squawk IN ('7500', '7600', '7700');
