-- Pregunta "Terremotos por mes", creada por el agente (Claude Code vía MCP)
-- en la colección "Agente". Gráfico de líneas: mes (X) y num_terremotos (Y).
SELECT
  date_trunc('month', event_time) AS mes,
  COUNT(*)                        AS num_terremotos,
  AVG(mag)                        AS magnitud_media
FROM historico.evento
GROUP BY date_trunc('month', event_time)
ORDER BY mes;
