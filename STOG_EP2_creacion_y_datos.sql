-- ================================================================
-- BDY1103 - TALLER DE BASE DE DATOS
-- EVALUACION PARCIAL 2
-- CASO STOG - TIENDA DE VIDEOJUEGOS
-- ARCHIVO 1: CREACION DE ESQUEMA, TABLAS, SECUENCIAS Y DATOS
-- ================================================================

-- ================================================================
-- 1. CREAR USUARIO / ESQUEMA (EJECUTAR COMO SYSTEM SI APLICA)
-- ================================================================
/*
ALTER SESSION SET "_ORACLE_SCRIPT"=TRUE;
CREATE USER BDY1103_EP2 IDENTIFIED BY "BDY1103_EP2"
DEFAULT TABLESPACE "USERS"
TEMPORARY TABLESPACE "TEMP";
ALTER USER BDY1103_EP2 QUOTA UNLIMITED ON USERS;
GRANT CREATE SESSION TO BDY1103_EP2;
GRANT "RESOURCE" TO BDY1103_EP2;
ALTER USER BDY1103_EP2 DEFAULT ROLE "RESOURCE";
*/

-- ================================================================
-- 2. LIMPIEZA OPCIONAL (SI SE RE-EJECUTA EN EL MISMO ESQUEMA)
-- ================================================================
BEGIN EXECUTE IMMEDIATE 'DROP TABLE auditoria_ventas CASCADE CONSTRAINTS'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE auditoria_stock CASCADE CONSTRAINTS';  EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE detalle_venta CASCADE CONSTRAINTS';    EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE venta CASCADE CONSTRAINTS';            EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE producto CASCADE CONSTRAINTS';         EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE inventario CASCADE CONSTRAINTS';       EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE promocion CASCADE CONSTRAINTS';        EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE categoria CASCADE CONSTRAINTS';        EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE desarrolladora CASCADE CONSTRAINTS';   EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE proveedor CASCADE CONSTRAINTS';        EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE usuario CASCADE CONSTRAINTS';          EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE empleado CASCADE CONSTRAINTS';         EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE sede CASCADE CONSTRAINTS';             EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE comuna CASCADE CONSTRAINTS';           EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE region CASCADE CONSTRAINTS';           EXCEPTION WHEN OTHERS THEN NULL; END;
/

BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE seq_venta';         EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE seq_detalle_venta'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE seq_auditoria';     EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE seq_aud_venta';     EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- ================================================================
-- 3. CREACION DE TABLAS
-- ================================================================

-- REGION
CREATE TABLE region (
    id_region      NUMBER(10)     CONSTRAINT pk_region PRIMARY KEY,
    nombre         VARCHAR2(100)  NOT NULL
);

-- COMUNA
CREATE TABLE comuna (
    id_comuna      NUMBER(10)     CONSTRAINT pk_comuna PRIMARY KEY,
    nombre         VARCHAR2(100)  NOT NULL,
    id_region      NUMBER(10)     NOT NULL,
    CONSTRAINT fk_comuna_region FOREIGN KEY (id_region)
        REFERENCES region(id_region)
);

-- SEDE
CREATE TABLE sede (
    id_sede        NUMBER(10)     CONSTRAINT pk_sede PRIMARY KEY,
    nombre         VARCHAR2(100)  NOT NULL,
    direccion      VARCHAR2(200)  NOT NULL,
    id_comuna      NUMBER(10)     NOT NULL,
    CONSTRAINT fk_sede_comuna FOREIGN KEY (id_comuna)
        REFERENCES comuna(id_comuna)
);

-- EMPLEADO
CREATE TABLE empleado (
    id_empleado    NUMBER(10)     CONSTRAINT pk_empleado PRIMARY KEY,
    rut            VARCHAR2(12)   NOT NULL,
    nombre         VARCHAR2(50)   NOT NULL,
    apellido       VARCHAR2(50)   NOT NULL,
    id_sede        NUMBER(10)     NOT NULL,
    CONSTRAINT fk_empleado_sede FOREIGN KEY (id_sede)
        REFERENCES sede(id_sede),
    CONSTRAINT uq_empleado_rut UNIQUE (rut)
);

-- USUARIO (cliente)
CREATE TABLE usuario (
    id_usuario         NUMBER(10)     CONSTRAINT pk_usuario PRIMARY KEY,
    rut                VARCHAR2(12)   NOT NULL,
    primer_nombre      VARCHAR2(50)   NOT NULL,
    apellido_paterno   VARCHAR2(50)   NOT NULL,
    apellido_materno   VARCHAR2(50),
    fecha_nacimiento   DATE,
    direccion          VARCHAR2(200),
    CONSTRAINT uq_usuario_rut UNIQUE (rut)
);

-- PROVEEDOR
CREATE TABLE proveedor (
    id_proveedor   NUMBER(10)     CONSTRAINT pk_proveedor PRIMARY KEY,
    rut            VARCHAR2(12)   NOT NULL,
    nombre         VARCHAR2(100)  NOT NULL,
    telefono       VARCHAR2(15)   NOT NULL,
    CONSTRAINT uq_proveedor_rut UNIQUE (rut)
);

-- DESARROLLADORA
CREATE TABLE desarrolladora (
    id_desarrolladora  NUMBER(10)     CONSTRAINT pk_desarrolladora PRIMARY KEY,
    nombre             VARCHAR2(100)  NOT NULL
);

-- CATEGORIA
CREATE TABLE categoria (
    id_categoria   NUMBER(10)     CONSTRAINT pk_categoria PRIMARY KEY,
    nombre         VARCHAR2(50)   NOT NULL
);

-- PROMOCION
CREATE TABLE promocion (
    id_promocion   NUMBER(10)     CONSTRAINT pk_promocion PRIMARY KEY,
    descripcion    VARCHAR2(200)  NOT NULL,
    porcentaje     NUMBER(5,2)    NOT NULL,
    fecha_inicio   DATE           NOT NULL,
    fecha_fin      DATE,
    CONSTRAINT ck_promocion_pct CHECK (porcentaje BETWEEN 0 AND 100)
);

-- INVENTARIO (controla stock disponible, minimo y capacidad por sede)
CREATE TABLE inventario (
    id_inventario      NUMBER(10)  CONSTRAINT pk_inventario PRIMARY KEY,
    stock_minimo       NUMBER(8)   NOT NULL,
    capacidad_maxima   NUMBER(8),
    id_sede            NUMBER(10)  NOT NULL,
    cantidad           NUMBER(8)   NOT NULL,
    CONSTRAINT fk_inventario_sede FOREIGN KEY (id_sede)
        REFERENCES sede(id_sede),
    CONSTRAINT ck_inventario_cant CHECK (cantidad >= 0)
);

-- PRODUCTO (sin columna cantidad redundante; el stock reside en INVENTARIO)
CREATE TABLE producto (
    id_producto        NUMBER(10)     CONSTRAINT pk_producto PRIMARY KEY,
    nombre             VARCHAR2(100)  NOT NULL,
    precio             NUMBER(10,2)   NOT NULL,
    tipo               VARCHAR2(20)   NOT NULL,
    plataforma         VARCHAR2(50),
    id_categoria       NUMBER(10)     NOT NULL,
    id_desarrolladora  NUMBER(10)     NOT NULL,
    id_proveedor       NUMBER(10)     NOT NULL,
    id_inventario      NUMBER(10)     NOT NULL,
    id_promocion       NUMBER(10),
    CONSTRAINT fk_producto_categoria FOREIGN KEY (id_categoria)
        REFERENCES categoria(id_categoria),
    CONSTRAINT fk_producto_desarrolladora FOREIGN KEY (id_desarrolladora)
        REFERENCES desarrolladora(id_desarrolladora),
    CONSTRAINT fk_producto_proveedor FOREIGN KEY (id_proveedor)
        REFERENCES proveedor(id_proveedor),
    CONSTRAINT fk_producto_inventario FOREIGN KEY (id_inventario)
        REFERENCES inventario(id_inventario),
    CONSTRAINT fk_producto_promocion FOREIGN KEY (id_promocion)
        REFERENCES promocion(id_promocion),
    CONSTRAINT ck_producto_precio CHECK (precio >= 0)
);

-- VENTA
CREATE TABLE venta (
    id_venta       NUMBER(10)     CONSTRAINT pk_venta PRIMARY KEY,
    fecha_venta    DATE           NOT NULL,
    total          NUMBER(12,2)   NOT NULL,
    metodo_pago    VARCHAR2(50)   NOT NULL,
    id_usuario     NUMBER(10)     NOT NULL,
    id_empleado    NUMBER(10)     NOT NULL,
    CONSTRAINT fk_venta_usuario FOREIGN KEY (id_usuario)
        REFERENCES usuario(id_usuario),
    CONSTRAINT fk_venta_empleado FOREIGN KEY (id_empleado)
        REFERENCES empleado(id_empleado),
    CONSTRAINT ck_venta_metodo CHECK (metodo_pago IN ('EFECTIVO','DEBITO','CREDITO','TRANSFERENCIA'))
);

-- DETALLE_VENTA
CREATE TABLE detalle_venta (
    id_detalle       NUMBER(10)    CONSTRAINT pk_detalle_venta PRIMARY KEY,
    cantidad         NUMBER(8)     NOT NULL,
    precio_unitario  NUMBER(10,2)  NOT NULL,
    subtotal         NUMBER(12,2)  NOT NULL,
    id_venta         NUMBER(10)    NOT NULL,
    id_producto      NUMBER(10)    NOT NULL,
    CONSTRAINT fk_detalle_venta FOREIGN KEY (id_venta)
        REFERENCES venta(id_venta),
    CONSTRAINT fk_detalle_producto FOREIGN KEY (id_producto)
        REFERENCES producto(id_producto),
    CONSTRAINT ck_detalle_cant CHECK (cantidad > 0)
);

-- AUDITORIA_STOCK (para Trigger a Nivel de Fila sobre INVENTARIO)
CREATE TABLE auditoria_stock (
    id_auditoria     NUMBER(10)     CONSTRAINT pk_auditoria_stock PRIMARY KEY,
    id_inventario    NUMBER(10)     NOT NULL,
    stock_anterior   NUMBER(8),
    stock_nuevo      NUMBER(8),
    fecha_cambio     DATE           NOT NULL,
    usuario_bd       VARCHAR2(50)   NOT NULL,
    CONSTRAINT fk_auditoria_inventario FOREIGN KEY (id_inventario)
        REFERENCES inventario(id_inventario)
);

-- AUDITORIA_VENTAS (para Trigger a Nivel de Sentencia sobre VENTA)
CREATE TABLE auditoria_ventas (
    id_auditoria     NUMBER(10)     CONSTRAINT pk_auditoria_ventas PRIMARY KEY,
    operacion        VARCHAR2(20)   NOT NULL,
    fecha_operacion  DATE           NOT NULL,
    usuario_bd       VARCHAR2(50)   NOT NULL
);

-- ================================================================
-- 4. SECUENCIAS
-- ================================================================
CREATE SEQUENCE seq_venta          START WITH 5010 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_detalle_venta  START WITH 9010 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_auditoria      START WITH 1    INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_aud_venta      START WITH 1    INCREMENT BY 1 NOCACHE;

-- ================================================================
-- 5. DATOS DE PRUEBA
-- ================================================================

-- REGION
INSERT INTO region VALUES (1, 'Metropolitana');
INSERT INTO region VALUES (2, 'Valparaiso');

-- COMUNA
INSERT INTO comuna VALUES (1, 'Santiago',     1);
INSERT INTO comuna VALUES (2, 'Providencia',  1);
INSERT INTO comuna VALUES (3, 'Vina del Mar', 2);

-- SEDE
INSERT INTO sede VALUES (1, 'STOG Santiago Centro', 'Av. Libertador 1234', 1);
INSERT INTO sede VALUES (2, 'STOG Providencia',     'Av. Providencia 4567', 2);
INSERT INTO sede VALUES (3, 'STOG Vina del Mar',    'Av. San Martin 890', 3);

-- EMPLEADO
INSERT INTO empleado VALUES (1, '11.111.111-1', 'Camila',  'Fuentes', 1);
INSERT INTO empleado VALUES (2, '12.222.222-2', 'Matias',  'Vergara', 1);
INSERT INTO empleado VALUES (3, '13.333.333-3', 'Josefa',  'Munoz',   2);
INSERT INTO empleado VALUES (4, '14.444.444-4', 'Ignacio', 'Bravo',   3);

-- USUARIO
INSERT INTO usuario VALUES (1, '20.111.111-1', 'Ana',    'Torres',  'Lopez', DATE '1998-04-12', 'Calle Uno 100');
INSERT INTO usuario VALUES (2, '20.222.222-2', 'Bruno',  'Diaz',    'Soto',  DATE '2001-08-23', 'Calle Dos 200');
INSERT INTO usuario VALUES (3, '20.333.333-3', 'Carla',  'Soto',    NULL,    DATE '1995-01-05', NULL);
INSERT INTO usuario VALUES (4, '20.444.444-4', 'Diego',  'Reyes',   'Perez', DATE '2003-11-30', 'Calle Cuatro 400');
INSERT INTO usuario VALUES (5, '20.555.555-5', 'Elena',  'Morales', 'Rojas', DATE '1999-06-18', 'Calle Cinco 500');

-- PROVEEDOR
INSERT INTO proveedor VALUES (1, '76.111.111-1', 'Distribuidora GameHouse', '+56221111111');
INSERT INTO proveedor VALUES (2, '76.222.222-2', 'Importadora PixelPlay',   '+56222222222');
INSERT INTO proveedor VALUES (3, '76.333.333-3', 'ChileGames Import',       '+56223333333');

-- DESARROLLADORA
INSERT INTO desarrolladora VALUES (1, 'CD Projekt Red');
INSERT INTO desarrolladora VALUES (2, 'Nintendo');
INSERT INTO desarrolladora VALUES (3, 'FromSoftware');
INSERT INTO desarrolladora VALUES (4, 'Rockstar Games');
INSERT INTO desarrolladora VALUES (5, 'Valve');

-- CATEGORIA
INSERT INTO categoria VALUES (1, 'RPG');
INSERT INTO categoria VALUES (2, 'ACCION');
INSERT INTO categoria VALUES (3, 'DEPORTES');
INSERT INTO categoria VALUES (4, 'ACCESORIOS');
INSERT INTO categoria VALUES (5, 'CONSOLAS');

-- PROMOCION
-- Promo 1: vigente todo 2026 (10%)
-- Promo 2: expirada en septiembre 2026 (20%) para probar filtro de vigencia
-- Promo 3: vigente indefinidamente (fecha_fin NULL, 15%)
INSERT INTO promocion VALUES (1, 'Descuento lanzamiento', 10, DATE '2026-01-01', DATE '2026-12-31');
INSERT INTO promocion VALUES (2, 'Cyberday gamer',        20, DATE '2026-09-05', DATE '2026-09-12');
INSERT INTO promocion VALUES (3, 'Liquidacion consolas',  15, DATE '2026-01-01', NULL);

-- INVENTARIO
-- Inventario 2 (stock 5, min 5) e Inventario 4 (stock 2, min 3) estan en nivel de stock bajo (<= stock_minimo)
INSERT INTO inventario VALUES (1, 5,  200, 1, 40);
INSERT INTO inventario VALUES (2, 5,  200, 1, 5);
INSERT INTO inventario VALUES (3, 3,  100, 2, 25);
INSERT INTO inventario VALUES (4, 3,  100, 3, 2);
INSERT INTO inventario VALUES (5, 10, 300, 1, 60);

-- PRODUCTO (sin columna redundante cantidad)
INSERT INTO producto VALUES (1, 'The Witcher 3: Wild Hunt', 29990, 'JUEGO',     'PC',     1, 1, 1, 1, 1);
INSERT INTO producto VALUES (2, 'The Legend of Zelda: TOTK', 54990, 'JUEGO',    'SWITCH', 1, 2, 2, 2, NULL);
INSERT INTO producto VALUES (3, 'Elden Ring',                49990, 'JUEGO',    'PC',     1, 3, 1, 3, 2);
INSERT INTO producto VALUES (4, 'Red Dead Redemption 2',     39990, 'JUEGO',    'PS5',    2, 4, 3, 4, NULL);
INSERT INTO producto VALUES (5, 'Control DualSense',         59990, 'ACCESORIO','PS5',    4, 5, 2, 5, 3);

-- VENTA INICIAL
INSERT INTO venta VALUES (5001, DATE '2026-09-08', 29990, 'DEBITO',   1, 1);
INSERT INTO venta VALUES (5002, DATE '2026-09-09', 84980, 'CREDITO',  2, 2);
INSERT INTO venta VALUES (5003, DATE '2026-09-10', 49990, 'EFECTIVO', 3, 3);

-- DETALLE_VENTA INICIAL
INSERT INTO detalle_venta VALUES (9001, 1, 29990, 29990, 5001, 1);
INSERT INTO detalle_venta VALUES (9002, 1, 54990, 54990, 5002, 2);
INSERT INTO detalle_venta VALUES (9003, 1, 29990, 29990, 5002, 1);
INSERT INTO detalle_venta VALUES (9004, 1, 49990, 49990, 5003, 3);

COMMIT;

-- ================================================================
-- 6. VERIFICACION INICIAL DEL MODELO
-- ================================================================
SELECT p.id_producto,
       p.nombre,
       c.nombre AS categoria,
       p.precio,
       i.cantidad AS stock_actual,
       i.stock_minimo,
       s.nombre AS sede
FROM   producto p
JOIN   categoria c  ON c.id_categoria  = p.id_categoria
JOIN   inventario i ON i.id_inventario = p.id_inventario
JOIN   sede s       ON s.id_sede       = i.id_sede
ORDER BY p.id_producto;

