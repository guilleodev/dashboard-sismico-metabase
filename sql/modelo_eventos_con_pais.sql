-- Modelo de Metabase "Eventos con país" (la "vista personalizada").
-- Vive en Metabase, no en PostgreSQL: dashboard_ro no necesita escritura.
-- Se usa LEFT JOIN para no perder los eventos sin país (mar, océanos).
SELECT e.event_id            AS id,
       e.event_time          AS fecha,
       e.mag                 AS magnitud,
       e.depth_km            AS profundidad_km,
       e.place               AS lugar,
       e.latitude            AS latitud,
       e.longitude           AS longitud,
       p.nombre_es           AS pais,
       p.continente          AS continente,
       p.subregion           AS subregion
FROM historico.evento e
LEFT JOIN geo.pais p USING (country_id);
