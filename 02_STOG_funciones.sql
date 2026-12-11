-- ================================================================
-- BDY1103 - Taller de Base de Datos | EFT | Caso STOG
-- 02: funciones almacenadas
-- ================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Con parámetros: total de una línea de venta aplicando la promoción vigente
CREATE OR REPLACE FUNCTION fn_calcular_total_con_descuento (
    p_id_producto IN NUMBER,
    p_cantidad    IN NUMBER
) RETURN NUMBER
IS
    v_precio     producto.precio%TYPE;
    v_id_promo   producto.id_promocion%TYPE;
    v_porcentaje promocion.porcentaje%TYPE;
    v_inicio     promocion.fecha_inicio%TYPE;
    v_fin        promocion.fecha_fin%TYPE;
    v_subtotal   NUMBER;
    v_descuento  NUMBER := 0;
BEGIN
    IF p_cantidad IS NULL OR p_cantidad <= 0 OR p_cantidad <> TRUNC(p_cantidad) THEN
        RAISE_APPLICATION_ERROR(-20050, 'La cantidad debe ser un numero entero mayor a cero.');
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

        -- Solo descuenta si hoy está dentro de la vigencia (fecha_fin NULL = sin término)
        IF TRUNC(SYSDATE) >= v_inicio AND (v_fin IS NULL OR TRUNC(SYSDATE) <= v_fin) THEN
            v_descuento := ROUND(v_subtotal * v_porcentaje / 100);
        END IF;
    END IF;

    RETURN v_subtotal - v_descuento;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20051, 'No existe el producto ' || p_id_producto || '.');
END fn_calcular_total_con_descuento;
/
SHOW ERRORS

-- Con parámetros: total registrado de una venta
CREATE OR REPLACE FUNCTION fn_total_venta (
    p_id_venta IN NUMBER
) RETURN NUMBER
IS
    v_total venta.total%TYPE;
BEGIN
    SELECT total INTO v_total FROM venta WHERE id_venta = p_id_venta;
    RETURN v_total;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20031, 'La venta ' || p_id_venta || ' no existe.');
END fn_total_venta;
/
SHOW ERRORS

-- Sin parámetros: monto acumulado de todas las ventas de STOG
CREATE OR REPLACE FUNCTION fn_total_general_ventas
RETURN NUMBER
IS
    v_total NUMBER;
BEGIN
    SELECT NVL(SUM(total), 0) INTO v_total FROM venta;
    RETURN v_total;
END fn_total_general_ventas;
/
SHOW ERRORS

-- Con parámetros: stock total de un producto sumando todas las sedes
CREATE OR REPLACE FUNCTION fn_stock_total_producto (
    p_id_producto IN NUMBER
) RETURN NUMBER
IS
    v_stock NUMBER;
BEGIN
    SELECT NVL(SUM(cantidad), 0) INTO v_stock FROM inventario WHERE id_producto = p_id_producto;
    RETURN v_stock;
END fn_stock_total_producto;
/
SHOW ERRORS
