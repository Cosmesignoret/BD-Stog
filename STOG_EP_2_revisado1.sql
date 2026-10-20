-- ================================================================
-- BDY1103 - TALLER DE BASE DE DATOS
-- EVALUACIÓN PARCIAL 2
-- CASO STOG - TIENDA DE VIDEOJUEGOS
-- ARCHIVO 2: SOLUCIÓN INTEGRAL PL/SQL (VERSIÓN OPTIMIZADA Y AUDITADA)
-- Ejecutar DESPUÉS de STOG_EP2_creacion_y_datos.sql
-- ================================================================
--
-- ================================================================
-- REGISTRO DE CONTROL DE CAMBIOS Y MEJORAS REALIZADAS:
-- ================================================================
-- 1. LIMPIEZA DE TEXTOS Y COMENTARIOS:
--    - Se ajustó la ortografía y acentuación en los encabezados y salidas
--      de DBMS_OUTPUT.
--
-- 2. CONTROL DE COMPILACIÓN EN ORACLE:
--    - Se incorporó la directiva "SHOW ERRORS;" tras cada comando 
--      CREATE OR REPLACE (/), garantizando que Oracle reporte de inmediato 
--      cualquier advertencia o error de compilación en el diccionario.
--
-- 3. ESTANDARIZACIÓN DE FORMATO Y SANGRÍA:
--    - Se aplicó sangría uniforme (4 espacios) en bloques BEGIN...END,
--      consultas SQL, estructuras condicionales (IF/CASE) y bucles (LOOP).
--    - Se alinearon las columnas e instrucciones DML/DDL para facilitar
--      la revisión y mantenibilidad del código.
--
-- 4. INTEGRIDAD TRANSACCIONAL Y VALIDACIONES:
--    - Se mantuvieron intactas todas las reglas de negocio (RN1 a RN8),
--      los puntos de restauración (SAVEPOINT inicio_venta), los controles
--      de rollback y el manejo de excepciones personalizadas (-20010 a -20051).
-- ================================================================

SET SERVEROUTPUT ON;

-- ================================================================
-- PARTE A - PROCEDIMIENTOS ALMACENADOS (IE2.1.1 / IE2.1.2)
-- ================================================================

-- ----------------------------------------------------------------
-- A1. PROCEDIMIENTO SIN PARÁMETROS: sp_stock_bajo
-- Propósito:
--   Recorrer masivamente el catálogo de productos e inventarios de STOG
--   y mostrar aquellos cuyo stock actual es menor o igual al stock mínimo.
-- Justificación:
--   No requiere parámetros porque la regla de stock crítico
--   (cantidad <= stock_minimo) es transversal y evalúa todo el catálogo.
-- Control de cambios:
--   - Se removieron comentarios informales en la descripción.
--   - Se agregó SHOW ERRORS tras la compilación.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_stock_bajo
IS
    v_encontrados NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== PRODUCTOS CON STOCK BAJO O CRÍTICO EN STOG ===');

    FOR r IN (
        SELECT p.id_producto,
               p.nombre,
               p.plataforma,
               i.cantidad     AS stock_actual,
               i.stock_minimo,
               s.nombre       AS sede
        FROM   producto p
        JOIN   inventario i ON i.id_inventario = p.id_inventario
        JOIN   sede s       ON s.id_sede       = i.id_sede
        WHERE  i.cantidad <= i.stock_minimo
        ORDER BY p.id_producto
    ) LOOP
        v_encontrados := v_encontrados + 1;
        DBMS_OUTPUT.PUT_LINE(
            'ID ' || r.id_producto || ' - ' || r.nombre ||
            ' (' || r.plataforma || ')' ||
            ' | Stock: ' || r.stock_actual ||
            ' | Mínimo: ' || r.stock_minimo ||
            ' | Sede: ' || r.sede
        );
    END LOOP;

    IF v_encontrados = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No existen productos con stock bajo.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Total productos en alerta: ' || v_encontrados);
    END IF;
END sp_stock_bajo;
/
SHOW ERRORS;

-- ----------------------------------------------------------------
-- A2. PROCEDIMIENTO CON PARÁMETROS: sp_reporte_categoria
-- Propósito:
--   Mostrar todos los productos pertenecientes a una categoría específica
--   junto con su precio, stock disponible y sede.
-- Justificación:
--   Requiere el parámetro p_id_categoria para filtrar dinámicamente el
--   conjunto de datos según la necesidad del usuario o programa que lo invoca.
-- Control de cambios:
--   - Se depuraron los comentarios del encabezado.
--   - Se incorporó SHOW ERRORS para validación de compilación.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_reporte_categoria (
    p_id_categoria IN NUMBER
)
IS
    v_nombre_categoria categoria.nombre%TYPE;
    v_encontrados      NUMBER := 0;
BEGIN
    IF p_id_categoria IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Error: debe proporcionar un ID de categoría válido.');
        RETURN;
    END IF;

    SELECT nombre
    INTO   v_nombre_categoria
    FROM   categoria
    WHERE  id_categoria = p_id_categoria;

    DBMS_OUTPUT.PUT_LINE(
        '=== REPORTE DE CATEGORÍA ' || p_id_categoria ||
        ' (' || v_nombre_categoria || ') ==='
    );

    FOR r IN (
        SELECT p.id_producto,
               p.nombre,
               p.plataforma,
               p.precio,
               i.cantidad AS stock,
               s.nombre   AS sede
        FROM   producto p
        JOIN   inventario i ON i.id_inventario = p.id_inventario
        JOIN   sede s       ON s.id_sede       = i.id_sede
        WHERE  p.id_categoria = p_id_categoria
        ORDER BY p.id_producto
    ) LOOP
        v_encontrados := v_encontrados + 1;
        DBMS_OUTPUT.PUT_LINE(
            'ID ' || r.id_producto || ' - ' || r.nombre ||
            ' [' || r.plataforma || ']' ||
            ' | Precio: $' || r.precio ||
            ' | Stock: ' || r.stock ||
            ' | Sede: ' || r.sede
        );
    END LOOP;

    IF v_encontrados = 0 THEN
        DBMS_OUTPUT.PUT_LINE('La categoría existe pero no posee productos registrados.');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('La categoría indicada (' || p_id_categoria || ') no existe.');
END sp_reporte_categoria;
/
SHOW ERRORS;


-- ================================================================
-- PARTE B - FUNCIONES ALMACENADAS (IE2.1.3 / IE2.1.4)
-- ================================================================

-- ----------------------------------------------------------------
-- B1. FUNCIÓN CON PARÁMETROS: fn_calcular_total_con_descuento
-- Propósito:
--   Calcular el total de una línea de venta para un producto y cantidad,
--   aplicando automáticamente el porcentaje de descuento si el producto
--   posee una promoción vigente a la fecha actual.
-- Justificación:
--   Devuelve un valor escalar (NUMBER) reutilizable tanto en consultas SQL
--   masivas sobre el catálogo como dentro de programas PL/SQL.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_calcular_total_con_descuento (
    p_id_producto IN NUMBER,
    p_cantidad    IN NUMBER
)
RETURN NUMBER
IS
    v_precio     producto.precio%TYPE;
    v_id_promo   producto.id_promocion%TYPE;
    v_porcentaje promocion.porcentaje%TYPE;
    v_inicio     promocion.fecha_inicio%TYPE;
    v_fin        promocion.fecha_fin%TYPE;
    v_subtotal   NUMBER;
    v_descuento  NUMBER := 0;
    v_total      NUMBER;
BEGIN
    IF p_cantidad IS NULL OR p_cantidad <= 0 OR p_cantidad <> TRUNC(p_cantidad) THEN
        RAISE_APPLICATION_ERROR(
            -20050,
            'La cantidad debe ser un número entero mayor a cero.'
        );
    END IF;

    SELECT precio, id_promocion
    INTO   v_precio, v_id_promo
    FROM   producto
    WHERE  id_producto = p_id_producto;

    v_subtotal := v_precio * p_cantidad;

    IF v_id_promo IS NOT NULL THEN
        SELECT porcentaje, fecha_inicio, fecha_fin
        INTO   v_porcentaje, v_inicio, v_fin
        FROM   promocion
        WHERE  id_promocion = v_id_promo;

        IF TRUNC(SYSDATE) >= TRUNC(v_