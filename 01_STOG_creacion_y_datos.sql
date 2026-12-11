-- ================================================================
-- BDY1103 - Taller de Base de Datos | EFT | Caso STOG
-- 01: tablas, secuencias y datos de prueba
-- ================================================================

-- Crear el esquema (ejecutar como SYSTEM, una sola vez)
/*
ALTER SESSION SET "_ORACLE_SCRIPT"=TRUE;
CREATE USER STOG_EFT IDENTIFIED BY "STOG_EFT"
DEFAULT TABLESPACE "USERS" TEMPORARY TABLESPACE "TEMP";
ALTER USER STOG_EFT QUOTA UNLIMITED ON USERS;
GRANT CREATE SESSION, RESOURCE, CREATE VIEW TO STOG_EFT;
*/

-- Limpieza para poder re-ejecutar el script
BEGIN
    FOR t IN (SELECT table_name FROM user_tables
              WHERE table_name IN ('RESUMEN_VENTAS_SEDE','ALERTA_STOCK','AUDITORIA_VENTAS','AUDITORIA_STOCK',
                                   'DETALLE_VENTA','VENTA','INVENTARIO','PRODUCTO','PROMOCION','CATEGORIA',
                                   'DESARROLLADORA','PROVEEDOR','USUARIO','EMPLEADO','SEDE','COMUNA','REGION')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS';
    END LOOP;
    FOR s IN (SELECT sequence_name FROM user_sequences
              WHERE sequence_name IN ('SEQ_VENTA','SEQ_DETALLE_VENTA','SEQ_AUDITORIA','SEQ_AUD_VENTA',
                                      'SEQ_ALERTA','SEQ_RESUMEN')) LOOP
        EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
    END LOOP;
END;
/

CREATE TABLE region (
    id_region  NUMBER(10)    CONSTRAINT pk_region PRIMARY KEY,
    nombre     VARCHAR2(100) NOT NULL
);

CREATE TABLE comuna (
    id_comuna  NUMBER(10)    CONSTRAINT pk_comuna PRIMARY KEY,
    nombre     VARCHAR2(100) NOT NULL,
    id_region  NUMBER(10)    NOT NULL CONSTRAINT fk_comuna_region REFERENCES region(id_region)
);

CREATE TABLE sede (
    id_sede    NUMBER(10)    CONSTRAINT pk_sede PRIMARY KEY,
    nombre     VARCHAR2(100) NOT NULL,
    direccion  VARCHAR2(200) NOT NULL,
    id_comuna  NUMBER(10)    NOT NULL CONSTRAINT fk_sede_comuna REFERENCES comuna(id_comuna)
);

CREATE TABLE empleado (
    id_empleado NUMBER(10)   CONSTRAINT pk_empleado PRIMARY KEY,
    rut         VARCHAR2(12) NOT NULL CONSTRAINT uq_empleado_rut UNIQUE,
    nombre      VARCHAR2(50) NOT NULL,
    apellido    VARCHAR2(50) NOT NULL,
    id_sede     NUMBER(10)   NOT NULL CONSTRAINT fk_empleado_sede REFERENCES sede(id_sede)
);

CREATE TABLE usuario (
    id_usuario       NUMBER(10)    CONSTRAINT pk_usuario PRIMARY KEY,
    rut              VARCHAR2(12)  NOT NULL CONSTRAINT uq_usuario_rut UNIQUE,
    primer_nombre    VARCHAR2(50)  NOT NULL,
    apellido_paterno VARCHAR2(50)  NOT NULL,
    apellido_materno VARCHAR2(50),
    fecha_nacimiento DATE,
    direccion        VARCHAR2(200)
);

CREATE TABLE proveedor (
    id_proveedor NUMBER(10)    CONSTRAINT pk_proveedor PRIMARY KEY,
    rut          VARCHAR2(12)  NOT NULL CONSTRAINT uq_proveedor_rut UNIQUE,
    nombre       VARCHAR2(100) NOT NULL,
    telefono     VARCHAR2(15)  NOT NULL
);

CREATE TABLE desarrolladora (
    id_desarrolladora NUMBER(10)    CONSTRAINT pk_desarrolladora PRIMARY KEY,
    nombre            VARCHAR2(100) NOT NULL
);

CREATE TABLE categoria (
    id_categoria NUMBER(10)   CONSTRAINT pk_categoria PRIMARY KEY,
    nombre       VARCHAR2(50) NOT NULL
);

CREATE TABLE promocion (
    id_promocion NUMBER(10)    CONSTRAINT pk_promocion PRIMARY KEY,
    descripcion  VARCHAR2(200) NOT NULL,
    porcentaje   NUMBER(5,2)   NOT NULL CONSTRAINT ck_promocion_pct CHECK (porcentaje BETWEEN 0 AND 100),
    fecha_inicio DATE          NOT NULL,
    fecha_fin    DATE
);

CREATE TABLE producto (
    id_producto       NUMBER(10)    CONSTRAINT pk_producto PRIMARY KEY,
    nombre            VARCHAR2(100) NOT NULL,
    precio            NUMBER(10)    NOT NULL CONSTRAINT ck_producto_precio CHECK (precio >= 0),
    tipo              VARCHAR2(20)  NOT NULL,
    plataforma        VARCHAR2(50),
    id_categoria      NUMBER(10)    NOT NULL CONSTRAINT fk_producto_categoria REFERENCES categoria(id_categoria),
    id_desarrolladora NUMBER(10)    NOT NULL CONSTRAINT fk_producto_desarrolladora REFERENCES desarrolladora(id_desarrolladora),
    id_proveedor      NUMBER(10)    NOT NULL CONSTRAINT fk_producto_proveedor REFERENCES proveedor(id_proveedor),
    id_promocion      NUMBER(10)    CONSTRAINT fk_producto_promocion REFERENCES promocion(id_promocion)
);

-- Corrección EP1/EP2: el stock es por producto y sede (antes PRODUCTO apuntaba a un único inventario)
CREATE TABLE inventario (
    id_inventario    NUMBER(10) CONSTRAINT pk_inventario PRIMARY KEY,
    id_producto      NUMBER(10) NOT NULL CONSTRAINT fk_inventario_producto REFERENCES producto(id_producto),
    id_sede          NUMBER(10) NOT NULL CONSTRAINT fk_inventario_sede REFERENCES sede(id_sede),
    cantidad         NUMBER(8)  NOT NULL CONSTRAINT ck_inventario_cant CHECK (cantidad >= 0),
    stock_minimo     NUMBER(8)  NOT NULL,
    capacidad_maxima NUMBER(8),
    CONSTRAINT uq_inventario_producto_sede UNIQUE (id_producto, id_sede)
);

CREATE TABLE venta (
    id_venta    NUMBER(10)   CONSTRAINT pk_venta PRIMARY KEY,
    fecha_venta DATE         NOT NULL,
    total       NUMBER(12)   NOT NULL,
    metodo_pago VARCHAR2(50) NOT NULL
        CONSTRAINT ck_venta_metodo CHECK (metodo_pago IN ('EFECTIVO','DEBITO','CREDITO','TRANSFERENCIA')),
    id_usuario  NUMBER(10)   NOT NULL CONSTRAINT fk_venta_usuario REFERENCES usuario(id_usuario),
    id_empleado NUMBER(10)   NOT NULL CONSTRAINT fk_venta_empleado REFERENCES empleado(id_empleado)
);

CREATE TABLE detalle_venta (
    id_detalle      NUMBER(10) CONSTRAINT pk_detalle_venta PRIMARY KEY,
    cantidad        NUMBER(8)  NOT NULL CONSTRAINT ck_detalle_cant CHECK (cantidad > 0),
    precio_unitario NUMBER(10) NOT NULL,
    subtotal        NUMBER(12) NOT NULL,
    id_venta        NUMBER(10) NOT NULL CONSTRAINT fk_detalle_venta REFERENCES venta(id_venta),
    id_producto     NUMBER(10) NOT NULL CONSTRAINT fk_detalle_producto REFERENCES producto(id_producto)
);

CREATE TABLE auditoria_stock (
    id_auditoria   NUMBER(10)   CONSTRAINT pk_auditoria_stock PRIMARY KEY,
    id_inventario  NUMBER(10)   NOT NULL CONSTRAINT fk_auditoria_inventario REFERENCES inventario(id_inventario),
    stock_anterior NUMBER(8),
    stock_nuevo    NUMBER(8),
    movimiento     VARCHAR2(10) NOT NULL,
    fecha_cambio   DATE         NOT NULL,
    usuario_bd     VARCHAR2(50) NOT NULL
);

CREATE TABLE auditoria_ventas (
    id_auditoria    NUMBER(10)   CONSTRAINT pk_auditoria_ventas PRIMARY KEY,
    operacion       VARCHAR2(20) NOT NULL,
    fecha_operacion DATE         NOT NULL,
    usuario_bd      VARCHAR2(50) NOT NULL
);

-- Resultado de sp_stock_bajo
CREATE TABLE alerta_stock (
    id_alerta        NUMBER(10) CONSTRAINT pk_alerta_stock PRIMARY KEY,
    id_inventario    NUMBER(10) NOT NULL CONSTRAINT fk_alerta_inventario REFERENCES inventario(id_inventario),
    stock_actual     NUMBER(8)  NOT NULL,
    stock_minimo     NUMBER(8)  NOT NULL,
    reposicion_sugerida NUMBER(8) NOT NULL,
    fecha_alerta     DATE       NOT NULL
);

-- Resultado del bloque de resumen mensual (archivo 06)
CREATE TABLE resumen_ventas_sede (
    id_resumen       NUMBER(10)  CONSTRAINT pk_resumen_ventas_sede PRIMARY KEY,
    anio             NUMBER(4)   NOT NULL,
    mes              NUMBER(2)   NOT NULL,
    id_sede          NUMBER(10)  NOT NULL CONSTRAINT fk_resumen_sede REFERENCES sede(id_sede),
    id_categoria     NUMBER(10)  NOT NULL CONSTRAINT fk_resumen_categoria REFERENCES categoria(id_categoria),
    unidades         NUMBER(8)   NOT NULL,
    monto            NUMBER(12)  NOT NULL,
    participacion_pct NUMBER(5,2) NOT NULL,
    fecha_proceso    DATE        NOT NULL,
    CONSTRAINT uq_resumen_periodo UNIQUE (anio, mes, id_sede, id_categoria)
);

CREATE SEQUENCE seq_venta         START WITH 5020 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_detalle_venta START WITH 9020 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_auditoria     START WITH 1    INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_aud_venta     START WITH 1    INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_alerta        START WITH 1    INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_resumen       START WITH 1    INCREMENT BY 1 NOCACHE;

-- ================================================================
-- DATOS DE PRUEBA
-- ================================================================
INSERT INTO region VALUES (1, 'Metropolitana');
INSERT INTO region VALUES (2, 'Valparaiso');

INSERT INTO comuna VALUES (1, 'Santiago',     1);
INSERT INTO comuna VALUES (2, 'Providencia',  1);
INSERT INTO comuna VALUES (3, 'Vina del Mar', 2);

INSERT INTO sede VALUES (1, 'STOG Santiago Centro', 'Av. Libertador 1234',  1);
INSERT INTO sede VALUES (2, 'STOG Providencia',     'Av. Providencia 4567', 2);
INSERT INTO sede VALUES (3, 'STOG Vina del Mar',    'Av. San Martin 890',   3);
INSERT INTO sede VALUES (4, 'STOG Tienda Online',   'Bodega central Quilicura', 1);

INSERT INTO empleado VALUES (1, '11.111.111-1', 'Camila',   'Fuentes', 1);
INSERT INTO empleado VALUES (2, '12.222.222-2', 'Matias',   'Vergara', 1);
INSERT INTO empleado VALUES (3, '13.333.333-3', 'Josefa',   'Munoz',   2);
INSERT INTO empleado VALUES (4, '14.444.444-4', 'Ignacio',  'Bravo',   3);
INSERT INTO empleado VALUES (5, '15.555.555-5', 'Fernanda', 'Rojas',   2);
INSERT INTO empleado VALUES (6, '16.666.666-6', 'Tomas',    'Araya',   3);

INSERT INTO usuario VALUES (1, '20.111.111-1', 'Ana',    'Torres',  'Lopez',  DATE '1998-04-12', 'Calle Uno 100');
INSERT INTO usuario VALUES (2, '20.222.222-2', 'Bruno',  'Diaz',    'Soto',   DATE '2001-08-23', 'Calle Dos 200');
INSERT INTO usuario VALUES (3, '20.333.333-3', 'Carla',  'Soto',    NULL,     DATE '1995-01-05', NULL);
INSERT INTO usuario VALUES (4, '20.444.444-4', 'Diego',  'Reyes',   'Perez',  DATE '2003-11-30', 'Calle Cuatro 400');
INSERT INTO usuario VALUES (5, '20.555.555-5', 'Elena',  'Morales', 'Rojas',  DATE '1999-06-18', 'Calle Cinco 500');
INSERT INTO usuario VALUES (6, '20.666.666-6', 'Felipe', 'Castro',  'Vidal',  DATE '2000-02-14', 'Calle Seis 600');
INSERT INTO usuario VALUES (7, '20.777.777-7', 'Gabriela','Nunez',  'Pinto',  DATE '1997-09-09', 'Calle Siete 700');
INSERT INTO usuario VALUES (8, '20.888.888-8', 'Hector', 'Vega',    NULL,     DATE '2002-12-01', NULL);

INSERT INTO proveedor VALUES (1, '76.111.111-1', 'Distribuidora GameHouse', '+56221111111');
INSERT INTO proveedor VALUES (2, '76.222.222-2', 'Importadora PixelPlay',   '+56222222222');
INSERT INTO proveedor VALUES (3, '76.333.333-3', 'ChileGames Import',       '+56223333333');

INSERT INTO desarrolladora VALUES (1, 'CD Projekt Red');
INSERT INTO desarrolladora VALUES (2, 'Nintendo');
INSERT INTO desarrolladora VALUES (3, 'FromSoftware');
INSERT INTO desarrolladora VALUES (4, 'Rockstar Games');
INSERT INTO desarrolladora VALUES (5, 'Sony Interactive Entertainment');
INSERT INTO desarrolladora VALUES (6, 'EA Sports');
INSERT INTO desarrolladora VALUES (7, '2K Games');
INSERT INTO desarrolladora VALUES (8, 'HyperX');

INSERT INTO categoria VALUES (1, 'RPG');
INSERT INTO categoria VALUES (2, 'ACCION');
INSERT INTO categoria VALUES (3, 'DEPORTES');
INSERT INTO categoria VALUES (4, 'ACCESORIOS');
INSERT INTO categoria VALUES (5, 'CONSOLAS');

-- Promo 2 ya expiró: sirve para probar el filtro de vigencia
INSERT INTO promocion VALUES (1, 'Descuento lanzamiento', 10, DATE '2026-01-01', DATE '2027-06-30');
INSERT INTO promocion VALUES (2, 'Cyberday gamer',        20, DATE '2026-09-05', DATE '2026-09-12');
INSERT INTO promocion VALUES (3, 'Liquidacion consolas',  15, DATE '2026-01-01', NULL);

INSERT INTO producto VALUES (1,  'The Witcher 3: Wild Hunt',  29990,  'JUEGO',     'PC',     1, 1, 1, 1);
INSERT INTO producto VALUES (2,  'The Legend of Zelda: TOTK', 54990,  'JUEGO',     'SWITCH', 1, 2, 2, NULL);
INSERT INTO producto VALUES (3,  'Elden Ring',                49990,  'JUEGO',     'PC',     1, 3, 1, 2);
INSERT INTO producto VALUES (4,  'Red Dead Redemption 2',     39990,  'JUEGO',     'PS5',    2, 4, 3, NULL);
INSERT INTO producto VALUES (5,  'Control DualSense',         59990,  'ACCESORIO', 'PS5',    4, 5, 2, 3);
INSERT INTO producto VALUES (6,  'Grand Theft Auto V',        24990,  'JUEGO',     'PS5',    2, 4, 3, 1);
INSERT INTO producto VALUES (7,  'EA Sports FC 26',           49990,  'JUEGO',     'PS5',    3, 6, 1, NULL);
INSERT INTO producto VALUES (8,  'NBA 2K26',                  44990,  'JUEGO',     'XBOX',   3, 7, 2, NULL);
INSERT INTO producto VALUES (9,  'PlayStation 5 Slim',        549990, 'CONSOLA',   'PS5',    5, 5, 3, 3);
INSERT INTO producto VALUES (10, 'Nintendo Switch OLED',      349990, 'CONSOLA',   'SWITCH', 5, 2, 2, NULL);
INSERT INTO producto VALUES (11, 'Audifonos HyperX Cloud II', 69990,  'ACCESORIO', 'PC',     4, 8, 1, NULL);

-- (id, producto, sede, cantidad, stock_minimo, capacidad). Filas 3, 7, 10, 14 y 17 quedan en stock crítico
INSERT INTO inventario VALUES (1,  1,  1, 40, 5,  200);
INSERT INTO inventario VALUES (2,  1,  2, 12, 4,  100);
INSERT INTO inventario VALUES (3,  2,  1, 5,  5,  200);
INSERT INTO inventario VALUES (4,  2,  3, 10, 3,  100);
INSERT INTO inventario VALUES (5,  3,  1, 25, 3,  100);
INSERT INTO inventario VALUES (6,  3,  3, 4,  3,  100);
INSERT INTO inventario VALUES (7,  4,  2, 2,  3,  100);
INSERT INTO inventario VALUES (8,  4,  3, 8,  3,  100);
INSERT INTO inventario VALUES (9,  5,  1, 60, 10, 300);
INSERT INTO inventario VALUES (10, 5,  2, 6,  8,  100);
INSERT INTO inventario VALUES (11, 6,  1, 30, 5,  150);
INSERT INTO inventario VALUES (12, 6,  3, 15, 5,  100);
INSERT INTO inventario VALUES (13, 7,  1, 20, 5,  100);
INSERT INTO inventario VALUES (14, 7,  2, 3,  4,  80);
INSERT INTO inventario VALUES (15, 8,  2, 9,  3,  80);
INSERT INTO inventario VALUES (16, 9,  1, 6,  2,  30);
INSERT INTO inventario VALUES (17, 9,  3, 1,  2,  20);
INSERT INTO inventario VALUES (18, 10, 2, 5,  2,  30);
INSERT INTO inventario VALUES (19, 11, 1, 14, 4,  60);
INSERT INTO inventario VALUES (20, 11, 3, 7,  3,  40);
INSERT INTO inventario VALUES (21, 1,  4, 50, 10, 300);
INSERT INTO inventario VALUES (22, 5,  4, 30, 10, 200);

-- Ventas históricas de noviembre 2026 (más una de octubre para probar el filtro de período)
INSERT INTO venta VALUES (5001, DATE '2026-11-03', 29990,  'DEBITO',        1, 1);
INSERT INTO venta VALUES (5002, DATE '2026-11-04', 84980,  'CREDITO',       2, 2);
INSERT INTO venta VALUES (5003, DATE '2026-11-05', 44990,  'EFECTIVO',      3, 3);
INSERT INTO venta VALUES (5004, DATE '2026-11-07', 49980,  'DEBITO',        4, 4);
INSERT INTO venta VALUES (5005, DATE '2026-11-10', 549990, 'CREDITO',       5, 1);
INSERT INTO venta VALUES (5006, DATE '2026-11-12', 109980, 'TRANSFERENCIA', 6, 5);
INSERT INTO venta VALUES (5007, DATE '2026-11-15', 54990,  'DEBITO',        1, 6);
INSERT INTO venta VALUES (5008, DATE '2026-11-18', 94980,  'CREDITO',       7, 2);
INSERT INTO venta VALUES (5009, DATE '2026-11-20', 349990, 'CREDITO',       8, 3);
INSERT INTO venta VALUES (5010, DATE '2026-11-22', 49990,  'EFECTIVO',      2, 4);
INSERT INTO venta VALUES (5011, DATE '2026-11-25', 99980,  'DEBITO',        4, 1);
INSERT INTO venta VALUES (5012, DATE '2026-11-28', 39990,  'DEBITO',        5, 5);
INSERT INTO venta VALUES (5013, DATE '2026-10-30', 29990,  'EFECTIVO',      3, 1);

INSERT INTO detalle_venta VALUES (9001, 1, 29990,  29990,  5001, 1);
INSERT INTO detalle_venta VALUES (9002, 1, 54990,  54990,  5002, 2);
INSERT INTO detalle_venta VALUES (9003, 1, 29990,  29990,  5002, 1);
INSERT INTO detalle_venta VALUES (9004, 1, 44990,  44990,  5003, 8);
INSERT INTO detalle_venta VALUES (9005, 2, 24990,  49980,  5004, 6);
INSERT INTO detalle_venta VALUES (9006, 1, 549990, 549990, 5005, 9);
INSERT INTO detalle_venta VALUES (9007, 1, 59990,  59990,  5006, 5);
INSERT INTO detalle_venta VALUES (9008, 1, 49990,  49990,  5006, 7);
INSERT INTO detalle_venta VALUES (9009, 1, 54990,  54990,  5007, 2);
INSERT INTO detalle_venta VALUES (9010, 1, 69990,  69990,  5008, 11);
INSERT INTO detalle_venta VALUES (9011, 1, 24990,  24990,  5008, 6);
INSERT INTO detalle_venta VALUES (9012, 1, 349990, 349990, 5009, 10);
INSERT INTO detalle_venta VALUES (9013, 1, 49990,  49990,  5010, 3);
INSERT INTO detalle_venta VALUES (9014, 2, 49990,  99980,  5011, 7);
INSERT INTO detalle_venta VALUES (9015, 1, 39990,  39990,  5012, 4);
INSERT INTO detalle_venta VALUES (9016, 1, 29990,  29990,  5013, 1);

COMMIT;

-- Verificación: stock de cada producto por sede
SELECT p.id_producto, p.nombre, s.nombre AS sede, i.cantidad, i.stock_minimo
FROM   inventario i
JOIN   producto p ON p.id_producto = i.id_producto
JOIN   sede s     ON s.id_sede     = i.id_sede
ORDER BY p.id_producto, s.id_sede;
