# Dashboard Metabase

Segunda forma de hacer el dashboard del [Dashboard Sísmico](https://github.com/guilleodev/dashboard-sismico): en vez de código Python y Jupyter, un cuadro de mandos construido con **Metabase** desde el navegador, sobre la misma base PostgreSQL de AWS (18.302 terremotos del histórico USGS 2025).

Es un extra: no modifica ni sustituye el proyecto original.

## Cómo está montado

```
Tu PC (Docker)                                   AWS (EC2)
┌────────────────────────┐  túnel SSH -L        ┌───────────────────┐
│ Metabase  127.0.0.1:3000│ ───────────────────► │ PostgreSQL        │
│ metabase-db (interna)  │  host.docker.internal │ (127.0.0.1:5432)  │
└────────────────────────┘        :15432         └───────────────────┘
```

| Pieza | Para qué sirve |
|---|---|
| **Metabase** (`metabase/metabase:v0.65.7.4`) | La herramienta de cuadros de mando. Solo accesible desde tu PC (`127.0.0.1:3000`). Memoria de la JVM limitada a 1 GB. |
| **metabase-db** (PostgreSQL 17) | Base interna de Metabase: usuarios, preguntas, modelos y paneles. Sin puerto publicado. Volumen `metabase_db_data`. |
| **Túnel SSH** | El "bastión": el puerto 22 de la EC2 sigue abierto solo a tu IP y PostgreSQL solo escucha en `127.0.0.1` del servidor. Se abre con `scripts/conectar.sh` del repositorio Dashboard-Sismico (este proyecto no lo duplica). |
| **dashboard_ro** | Usuario PostgreSQL de **solo lectura** con `SELECT` solo sobre `historico.evento` y `geo.pais`. Metabase no puede escribir en los datos. |

## Arranque

1. Copia `.env.example` a `.env` y rellena las dos variables con valores aleatorios (`.env` no se sube a git).
2. Levanta Metabase:

   ```powershell
   docker compose up -d
   ```

3. Abre `http://localhost:3000`. La primera vez, el asistente pide crear el administrador.

## Conectar los datos sísmicos

1. Enciende la EC2 del Learner Lab y apunta su IP pública (cambia en cada arranque).
2. Abre el túnel desde Git Bash (no desde PowerShell, que no ejecuta `.sh`):

   ```powershell
   & "C:\Program Files\Git\bin\bash.exe" ./scripts/conectar.sh <IP_PUBLICA>
   ```

   Ejecútalo desde la carpeta del repositorio Dashboard-Sismico (clonado aparte). Deja la terminal abierta.
3. En Metabase: Administración → Bases de datos → Añadir base de datos:

   | Campo | Valor |
   |---|---|
   | Tipo | PostgreSQL |
   | Host | `host.docker.internal` |
   | Puerto | `15432` |
   | Base de datos | `observatorio` |
   | Usuario | `dashboard_ro` |
   | Contraseña | la de `DASHBOARD_RO_PASSWORD` del `.env` del servidor (se teclea en Metabase; no se guarda en ningún archivo) |

   Deja **Data actions** desactivado.

## Qué contiene

- **Panel "Observatorio Sísmico"**: cuatro indicadores (total, magnitud media, magnitud máxima, profundidad media), terremotos por día, histograma de magnitudes, top 10 países y tabla de mayores terremotos.
- **Modelo "Eventos con país"** (la "vista personalizada"): `evento` unido a `pais` con columnas claras. Sobre él se hacen preguntas con clics, sin SQL (por ejemplo, terremotos por continente).
- Las consultas están en [`sql/`](sql/) como referencia. El contenido real vive en la base interna de Metabase.

Un modelo es una vista **de Metabase**, no de PostgreSQL: no crea nada en la base, así que funciona con un usuario de solo lectura, pero otras herramientas (el cuaderno) no la ven.

## Parar y conservar los datos

```powershell
docker compose down      # para los contenedores; el panel se conserva
docker compose down -v   # CUIDADO: borra también el volumen y todo lo creado en Metabase
```

Sin el túnel abierto y la EC2 encendida, el panel muestra error de conexión, pero las preguntas siguen guardadas.

## Requisitos

- Docker Desktop (Compose v2).
- Un servidor con la base `observatorio` ya desplegada y el usuario `dashboard_ro`, tal como se describe en Dashboard-Sismico.
- La clave SSH de acceso a ese servidor.

Este repositorio no contiene datos, claves ni contraseñas: el `.env` real y la clave `.pem` se quedan solo en tu equipo.

## Reglas de seguridad

- No se toca el proyecto original ni la seguridad de AWS (puerto 22 solo a tu IP, servicios en `127.0.0.1`).
- `dashboard_ro` es solo lectura; no se le da escritura.
- Metabase publicado solo en `127.0.0.1`. No se usa ngrok ni se publica nada en una URL pública.

## Pendiente

- MCP con un agente de IA para crear preguntas y paneles (opcional).
