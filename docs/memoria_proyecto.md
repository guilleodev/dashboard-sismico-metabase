# Memoria del proyecto: Dashboard con Metabase

## 1. Resumen

Segunda versión del dashboard del [Dashboard Sísmico](https://github.com/guilleodev/dashboard-sismico): en vez de código Python y Jupyter, un cuadro de mandos construido con **Metabase** desde el navegador, sobre la misma base PostgreSQL de AWS (18.302 terremotos del histórico USGS 2025). Metabase corre en un contenedor Docker en el equipo local y llega a la base por un túnel SSH, con un usuario de solo lectura. Es un complemento: no modifica ni sustituye al proyecto original.

**Resultado:** un panel de 8 visualizaciones, un modelo (una vista de Metabase) con los eventos unidos a su país y un agente de IA (Claude Code, por MCP) que crea preguntas en Metabase con permisos acotados.

| Fase | Contenido | Estado |
|---|---|---|
| 1 | Metabase en Docker con su base interna | Completada |
| 2 | Consultas del panel y del modelo | Completada |
| 3 | Documentación, arranque, conexión por túnel y seguridad | Completada |
| 4 | Agente de IA con el MCP integrado de Metabase | Completada |

## 2. Arquitectura

```text
 Equipo local (Docker)                                   AWS (EC2)
 ─────────────────────                                   ─────────
 Metabase  127.0.0.1:3000 ──── túnel SSH (-L 15432) ───► PostgreSQL (127.0.0.1:5432)
 metabase-db (base interna)     vía host.docker.internal        usuario dashboard_ro (solo lectura)
      ▲
      │ MCP sobre HTTP + OAuth
 Claude Code (agente)
```

Principios de diseño:
- **Superficie mínima:** Metabase solo escucha en `127.0.0.1`; en AWS solo está abierto el puerto 22, y solo desde una IP.
- **Mínimo privilegio:** la base se lee con un usuario de solo lectura, y el agente solo escribe en su propia colección.
- **Reproducibilidad:** versión de Metabase fijada, configuración en archivos versionados y secretos fuera del repositorio.

## 3. Fase 1 · Metabase en Docker

- `compose.yaml` con dos servicios: `metabase` (`metabase/metabase:v0.65.7.4`, memoria de la JVM limitada a 1 GB) y `metabase-db` (PostgreSQL 17 con *healthcheck*) para guardar usuarios, preguntas, modelos y paneles.
- Metabase se publica solo en `127.0.0.1:3000`; la base interna no tiene puerto publicado y usa un volumen persistente.
- La contraseña de la base interna y la clave de cifrado salen de un `.env` no versionado (`.env.example` es la plantilla).

**Verificación.** Configuración válida (`docker compose config`), contenedores sanos y Metabase respondiendo en el puerto 3000.

## 4. Fase 2 · Datos, preguntas y modelo

**Conexión.** Metabase se conecta a la base `observatorio` de AWS a través del túnel (`host.docker.internal:15432`) con `dashboard_ro`, que solo tiene `SELECT` sobre `historico.evento` y `geo.pais`. La contraseña se introduce en Metabase y no se guarda en ningún archivo. Se comprobó que `SELECT count(*)` devuelve 18.302 y que un `CREATE TABLE` es rechazado.

**Panel «Observatorio Sísmico»** (consultas en `sql/preguntas.sql`):

| Visualización | Tipo |
|---|---|
| Terremotos totales, magnitud media, magnitud máxima, profundidad media | Número |
| Terremotos por día | Línea |
| Top 10 países | Barras |
| Histograma de magnitudes | Barras |
| Mayores terremotos | Tabla |

**Modelo «Eventos con país»** (`sql/modelo_eventos_con_pais.sql`): `evento` unido a `pais` con un `LEFT JOIN` y columnas con nombres claros. Sobre él se pueden hacer preguntas con clics, sin SQL. Un modelo es una vista **de Metabase**, no de PostgreSQL: no crea nada en la base, por lo que funciona con un usuario de solo lectura, pero otras herramientas no lo ven.

## 5. Fase 3 · Documentación y seguridad

El `README.md` recoge la arquitectura, el arranque, cómo conectar la base de AWS, el contenido del panel, los requisitos y las reglas de seguridad. El repositorio no contiene datos, claves ni contraseñas, y antes de publicarlo se auditó que no hubiera IPs, contraseñas ni rutas personales.

## 6. Fase 4 · Agente de IA con MCP

**Objetivo.** Que un agente cree preguntas y paneles en Metabase a partir de órdenes en lenguaje natural, con permisos limitados.

**Decisión.** Se usó el **servidor MCP integrado de Metabase** (`/api/metabase-mcp`) con **OAuth**: el agente actúa con los permisos del usuario con el que se inicia sesión en el navegador, así que no hay clave de API que guardar. Requiere `MB_SITE_URL` en el `compose.yaml`.

**Conexión.** Registro en Claude Code (queda en la configuración local de Claude, fuera del repositorio) y autenticación una vez con `/mcp`:

```powershell
claude mcp add --transport http metabase http://localhost:3000/api/metabase-mcp
```

**Usuario restringido.** Grupo y usuario `agente`, con permisos acotados:

| Elemento | Permiso |
|---|---|
| Base de datos de AWS (solo lectura) | Constructor de consultas y SQL nativo, solo para el grupo `Agente` |
| Colección `Agente` | Administrar, solo para el grupo `Agente` |
| Colección del panel y `Examples` | Sin acceso para `Agente` y «Todos los usuarios» |
| «Todos los usuarios» | Sin acceso a las bases de datos (los permisos de los grupos se suman) |

**Verificación.** El agente se identificó como el usuario restringido, no vio el panel principal y no pudo leer `Examples`.

**Prueba.** Se le pidió crear «Terremotos por mes» en su colección. El agente exploró la estructura, probó una consulta que falló por usar `magnitude` (la columna es `mag`), consultó `information_schema` para ver los nombres reales, corrigió la consulta (12 filas, una por mes) y la guardó como gráfico de líneas. Cada paso pidió confirmación en Claude Code. La consulta está en `sql/agente_terremotos_por_mes.sql`.

**Resultado:** julio de 2025 es el mes de mayor actividad, con 2.684 terremotos (réplicas del terremoto de Kamchatka); la magnitud media se mantiene entre 4,45 y 4,55.

## 7. Seguridad

| Capa | Mecanismo |
|---|---|
| Red de AWS | Grupo de seguridad con solo el puerto 22, solo desde una IP; PostgreSQL en `127.0.0.1` |
| Acceso a Metabase | Solo `127.0.0.1:3000`; sin túneles públicos |
| Datos | Usuario de solo lectura con `SELECT` en dos tablas |
| Secretos | `.env` fuera del repositorio; contraseña de la base tecleada en Metabase |
| Agente | Usuario limitado a su colección; sin acceso a datos para «Todos los usuarios» |
| Autenticación del agente | OAuth en el navegador, sin claves de API en archivos |
| Confirmación | Claude Code pide permiso antes de cada acción en Metabase |

## 8. Incidencias y soluciones

| Incidencia | Causa | Solución |
|---|---|---|
| El túnel no se abría desde PowerShell | PowerShell no ejecuta scripts `.sh` | Lanzarlo con Git Bash |
| No existía `dashboard_ro` en la base local | Solo existe en AWS | Usar la base de AWS por el túnel |
| El indicador solo mostraba un valor | «Número» muestra la primera columna | Una pregunta por indicador |
| No salía la opción «Modelo» al guardar | La versión no la ofrece con SQL | Guardar como pregunta y convertirla en modelo |
| El histograma no se veía como barras | Visualización elegida por Metabase | Forzar «Barras» y agrupar con `floor(mag)` |
| El agente heredaba acceso a datos y a `Examples` | Los permisos de los grupos se suman | Quitar el acceso al grupo «Todos los usuarios» |
| El agente falló al usar `magnitude` | La columna se llama `mag` | Consultó `information_schema` y corrigió la consulta |

## 9. Estructura del repositorio

| Ruta | Contenido |
|---|---|
| `compose.yaml` | Metabase y su base interna |
| `.env.example` | Plantilla de variables, sin valores |
| `sql/` | Consultas del panel, del modelo y de la pregunta creada por el agente |
| `docs/memoria_proyecto.md` | Esta memoria |
| `README.md` | Arranque, conexión, agente MCP y reglas de seguridad |

## 10. Conclusiones

El proyecto muestra dos maneras de llegar al mismo dashboard: con código (Jupyter) y con una herramienta de cuadros de mando (Metabase), y añade un agente de IA que crea contenido con permisos acotados. Las decisiones clave fueron mantener el acceso a los datos en solo lectura, no exponer nada fuera del equipo local, y limitar al agente con permisos de Metabase en lugar de fiarse únicamente de las instrucciones que se le dan.

**Limitaciones.** El histórico es un catálogo de magnitud ≥ 4; solo parte de los eventos tiene país asignado; Metabase necesita el túnel y la instancia de AWS encendidos para consultar datos; y el servidor MCP integrado no permite restringir herramientas individuales en la versión abierta, por lo que el control se hace por permisos de usuario.
