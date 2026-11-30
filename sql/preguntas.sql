-- Consultas guardadas en Metabase (colección personal) que forman el panel
-- "Observatorio Sísmico". Son de solo lectura: se ejecutan con dashboard_ro.
-- Referencia: el contenido real vive en la base interna de Metabase.

-- Terremotos totales (visualización: Número)
SELECT count(*) AS terremotos FROM historico.evento;

-- Magnitud media (Número)
SELECT round(avg(mag), 2) AS magnitud_media FROM historico.evento;

-- Magnitud máxima (Número)
SELECT max(mag) AS magnitud_maxima FROM historico.evento;

-- Profundidad media (km) (Número)
SELECT round(avg(depth_km), 1) AS profundidad_media_km FROM historico.evento;

-- Terremotos por día (Línea)
SELECT date_trunc('day', event_time)::date AS dia, count(*) AS terremotos
FROM historico.evento
GROUP BY 1
ORDER BY 1;

-- Top 10 países (Barras)
SELECT p.nombre_es AS pais, count(*) AS terremotos
FROM historico.evento e
JOIN geo.pais p USING (country_id)
GROUP BY 1
ORDER BY 2 DESC
LIMIT 10;

-- Histograma de magnitudes (Barras)
SELECT floor(mag)::int AS magnitud, count(*) AS terremotos
FROM historico.evento
WHERE mag IS NOT NULL
GROUP BY 1
ORDER BY 1;

-- Mayores terremotos (Tabla)
SELECT event_time, mag, depth_km, place
FROM historico.evento
WHERE mag IS NOT NULL
ORDER BY mag DESC
LIMIT 15;
