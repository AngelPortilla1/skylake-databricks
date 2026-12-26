-- Checks de calidad de datos para la capa Silver (SKY-025).
-- Contrato: cada consulta debe devolver 0 filas.

-- 1) Duplicados en posiciones deduplicadas (clave: icao24 + position_ts)
SELECT icao24, position_ts
FROM skylake.silver.flight_positions
GROUP BY 1, 2
HAVING count(*) > 1;

-- 2) Coordenadas fuera de rango valido
SELECT *
FROM skylake.silver.flight_positions
WHERE latitude NOT BETWEEN -90 AND 90
   OR longitude NOT BETWEEN -180 AND 180;

-- 3) Aeronaves con mas de una version vigente en SCD Tipo 2
SELECT icao24
FROM skylake.silver.dim_aircraft_scd2
WHERE __END_AT IS NULL
GROUP BY icao24
HAVING count(*) > 1;
