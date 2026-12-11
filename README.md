# STOG — Evaluación Final Transversal (BDY1103 Taller de Base de Datos)

Solución integral del caso **STOG — Tienda de Videojuegos**: lógica de negocio en **Oracle PL/SQL** y catálogo/ventas en **MongoDB** con una aplicación web CRUD.

## Estructura del proyecto

```
STOG_oracle_EFT/
├── 00_STOG_ejecutar_todo.sql          Ejecuta toda la solución Oracle en orden
├── 01_STOG_creacion_y_datos.sql       17 tablas, secuencias y datos de prueba
├── 02_STOG_funciones.sql              4 funciones almacenadas
├── 03_STOG_procedimientos.sql         2 procedimientos almacenados
├── 04_STOG_pkg_ventas.sql             Package PKG_VENTAS (público y privado)
├── 05_STOG_triggers.sql               2 triggers (sentencia y fila)
├── 06_STOG_resumen_ventas_sede.sql    Bloque anónimo: RECORD, VARRAY, cursores, 3 loops, excepciones
├── 07_STOG_pruebas.sql                10 pruebas de validación
├── Documentos/
│   ├── STOG_Informe_EFT_Final.docx    Informe de la evaluación
│   └── STOG_Presentacion_EFT_Final.pptx   Presentación para la defensa
└── mongodb/
    ├── docker-compose.yml             Contenedor MongoDB 7 (mongodb-clase, puerto 27017)
    ├── STOG_EFT_mongosh.js            Script mongosh: 3 colecciones y todas las operaciones CRUD
    └── app_crud_stog/                 App web Node.js + Express + MongoDB
```

## Parte 1: Oracle PL/SQL

**Requisitos:** Oracle Database con SQL Developer (o SQL*Plus).

1. **Crear el usuario (una sola vez).** Conectado como `SYSTEM`, ejecutar el bloque comentado al inicio de `01_STOG_creacion_y_datos.sql`:
   ```sql
   ALTER SESSION SET "_ORACLE_SCRIPT"=TRUE;
   CREATE USER STOG_EFT IDENTIFIED BY "STOG_EFT"
   DEFAULT TABLESPACE "USERS" TEMPORARY TABLESPACE "TEMP";
   ALTER USER STOG_EFT QUOTA UNLIMITED ON USERS;
   GRANT CREATE SESSION, RESOURCE, CREATE VIEW TO STOG_EFT;
   ```
2. **Conectarse como `STOG_EFT`** (clave `STOG_EFT`).
3. **Ejecutar todo:** abrir `00_STOG_ejecutar_todo.sql` y presionar **F5** (Ejecutar script). En SQL*Plus: `@00_STOG_ejecutar_todo.sql`.
4. **Ver los resultados:** abrir el panel **DBMS Output** (Ver > DBMS Output) y revisar las tablas `ALERTA_STOCK`, `AUDITORIA_VENTAS`, `AUDITORIA_STOCK` y `RESUMEN_VENTAS_SEDE`.

El script `01` elimina y recrea los objetos, por lo que se puede ejecutar varias veces. También se puede correr cada archivo por separado, siempre en el orden numérico (las funciones deben existir antes que los procedimientos y el package).

### Qué contiene cada script

| Script | Contenido |
|---|---|
| `02_...funciones` | `fn_calcular_total_con_descuento`, `fn_total_venta`, `fn_total_general_ventas`, `fn_stock_total_producto` |
| `03_...procedimientos` | `sp_stock_bajo` (sin parámetros, procesamiento masivo), `sp_reporte_categoria` (con parámetro) |
| `04_...pkg_ventas` | `PKG_VENTAS`: venta simple y con carrito (VARRAY de RECORD), validaciones privadas, transacción con SAVEPOINT |
| `05_...triggers` | `trg_auditoria_ventas_stmt` (sentencia) y `trg_auditar_stock` (fila) |
| `06_...resumen_ventas_sede` | Resumen de noviembre de 2026 por sede y categoría con tres loops anidados y cursor con parámetros |
| `07_...pruebas` | Pruebas de funciones, procedimientos, package, reglas de negocio y triggers |

## Parte 2: MongoDB y aplicación web CRUD

**Requisitos:** Docker, Node.js 18 o superior y (opcional) `mongosh`.

1. **Levantar MongoDB** (desde la carpeta `mongodb/`):
   ```bash
   docker compose up -d
   ```
   Si el contenedor ya existía: `docker start mongodb-clase`.
2. **Probar el script en mongosh** (opcional, útil para capturas):
   ```bash
   mongosh --file STOG_EFT_mongosh.js
   ```
   Crea la base `stog_nosql` con las colecciones `productos`, `clientes` y `ventas` y ejecuta las operaciones CRUD (`insertMany`, `insertOne`, `find`, `$set`, `$inc`, `$push`, `$pull`, cancelación lógica y `deleteOne`).
3. **Iniciar la aplicación web:**
   ```bash
   cd app_crud_stog
   npm install
   npm start
   ```
   Abrir **http://localhost:3000**. Si MongoDB aún no está encendido, la app inicia en modo respaldo en memoria y permite pulsar **Reconectar** cuando se encienda.

**Configuración opcional.** Por defecto la app usa `mongodb://127.0.0.1:27017` y la base `stog_nosql`, así que no necesita archivo `.env`. Para usar otra conexión (por ejemplo MongoDB Atlas), copiar `.env.example` como `.env` dentro de `app_crud_stog/` y cambiar `MONGODB_URI`.

## API REST de la aplicación

| Operación | Rutas |
|---|---|
| Create | `POST /api/productos`, `/api/clientes`, `/api/ventas` |
| Read | `GET /api/productos`, `/api/clientes`, `/api/ventas` |
| Update | `PUT /api/productos/:codigo`, `PATCH /api/productos/:codigo/stock`, `PATCH /api/productos/:codigo/etiquetas`, `PATCH /api/ventas/:venta_id/estado` |
| Delete | `DELETE /api/productos/:codigo`, `/api/clientes/:cliente_id`, `/api/ventas/:venta_id` |

## Integrantes
Vicente Curitol · Juan Salgado · Luis San Martín · Lucas Pérez · Ayline Sandoval — Sección 004D, profesor Erwin Aguilera Segura.




comandos:

docker run -d --name oracle-stog -p 1522:1521 -e ORACLE_PASSWORD=Stog2026 -e APP_USER=STOG_EFT -e APP_USER_PASSWORD=STOG_EFT -v oracle-stog-data:/opt/oracle/oradata gvenzl/oracle-free:slim

docker logs -f oracle-stog

docker compose up -d

docker cp STOG_EFT_mongosh.js mongodb-clase:/tmp/
docker exec -it mongodb-clase mongosh --file /tmp/STOG_EFT_mongosh.js