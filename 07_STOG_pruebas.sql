-- ================================================================
-- BDY1103 - Taller de Base de Datos | EFT | Caso STOG
-- 07: pruebas y evidencias (ejecutar después de 01 a 06)
-- ================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- P1. Procedimiento sin parámetros
BEGIN
    sp_stock_bajo;
END;
/

SELECT a.id_alerta, s.nombre AS sede, p.nombre AS producto,
       a.stock_actual, a.stock_minimo, a.reposicion_sugerida
FROM   alerta_stock a
JOIN   inventario i ON i.id_inventario = a.id_inventario
JOIN   producto p   ON p.id_producto   = i.id_producto
JOIN   sede s       ON s.id_sede       = i.id_sede
ORDER BY a.id_alerta;

-- P2. Procedimiento con parámetros (categoría con datos, otra con promoción y una inexistente)
BEGIN
    sp_reporte_categoria(1);
    sp_reporte_categoria(5);
    sp_reporte_categoria(99);
END;
/

-- Procedimiento invocado desde una sentencia SQL
CALL sp_reporte_categoria(2);

-- P3. Funciones usadas en SQL sobre todo el catálogo
SELECT p.id_producto,
       p.nombre,
       p.precio                                       AS precio_lista,
       fn_calcular_total_con_descuento(p.id_producto, 1) AS precio_final,
       fn_stock_total_producto(p.id_producto)         AS stock_total
FROM   producto p
ORDER BY p.id_producto;

SELECT fn_total_venta(5002)    AS total_venta_5002,
       fn_total_general_ventas AS total_general
FROM   dual;

-- P4. Funciones usadas dentro de PL/SQL, incluida su excepción
BEGIN
    DBMS_OUTPUT.PUT_LINE('Total venta 5005 : $' || fn_total_venta(5005));
    DBMS_OUTPUT.PUT_LINE('Total general    : $' || fn_total_general_ventas);
    DBMS_OUTPUT.PUT_LINE('Total venta 1    : $' || fn_total_venta(1));
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Error controlado: ' || SQLERRM);
END;
/

-- P5. Package: venta simple y venta con carrito (VARRAY de RECORD)
DECLARE
    v_carrito pkg_ventas.t_carrito := pkg_ventas.t_carrito();
BEGIN
    pkg_ventas.mostrar_resumen_usuario(1);
    pkg_ventas.registrar_venta(1, 1, 1, 2, 'DEBITO');
    pkg_ventas.mostrar_resumen_usuario(1);

    v_carrito.EXTEND(2);
    v_carrito(1).id_producto := 5;
    v_carrito(1).cantidad    := 1;
    v_carrito(2).id_producto := 8;
    v_carrito(2).cantidad    := 1;
    pkg_ventas.registrar_venta_carrito(2, 3, v_carrito, 'credito');
    pkg_ventas.mostrar_resumen_usuario(2);
END;
/
COMMIT;

-- P6. Reglas de negocio y excepciones del package (cada caso debe fallar con su error)
DECLARE
    v_carrito pkg_ventas.t_carrito := pkg_ventas.t_carrito();

    PROCEDURE probar (p_caso VARCHAR2, p_usuario NUMBER, p_empleado NUMBER,
                      p_producto NUMBER, p_cantidad NUMBER, p_metodo VARCHAR2) IS
    BEGIN
        pkg_ventas.registrar_venta(p_usuario, p_empleado, p_producto, p_cantidad, p_metodo);
        DBMS_OUTPUT.PUT_LINE(RPAD(p_caso, 32) || ' -> NO ESPERADO: la venta se registro');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(RPAD(p_caso, 32) || ' -> ' || SQLERRM);
    END probar;
BEGIN
    probar('Cliente inexistente',          999, 1,   1, 1,  'DEBITO');
    probar('Empleado inexistente',         1,   999, 1, 1,  'DEBITO');
    probar('Cantidad invalida',            3,   1,   1, 0,  'DEBITO');
    probar('Stock insuficiente',           3,   3,   4, 10, 'DEBITO');
    probar('Producto no vendido en sede',  3,   4,   5, 1,  'DEBITO');
    probar('Metodo de pago invalido',      3,   1,   1, 1,  'CRIPTO');

    -- Límite diario: tres compras válidas y la cuarta se rechaza
    FOR i IN 1 .. 3 LOOP
        pkg_ventas.registrar_venta(6, 2, 6, 1, 'EFECTIVO');
    END LOOP;
    probar('Cuarta compra del dia',        6,   2,   6, 1,  'EFECTIVO');

    -- Carrito con producto repetido
    v_carrito.EXTEND(2);
    v_carrito(1).id_producto := 1;
    v_carrito(1).cantidad    := 1;
    v_carrito(2).id_producto := 1;
    v_carrito(2).cantidad    := 1;
    BEGIN
        pkg_ventas.registrar_venta_carrito(4, 1, v_carrito, 'DEBITO');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(RPAD('Carrito con producto repetido', 32) || ' -> ' || SQLERRM);
    END;

    -- Carrito vacío
    v_carrito.DELETE;
    BEGIN
        pkg_ventas.registrar_venta_carrito(4, 1, v_carrito, 'DEBITO');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(RPAD('Carrito vacio', 32) || ' -> ' || SQLERRM);
    END;
END;
/
COMMIT;

-- P7. Ventas registradas hoy por el package y su detalle
SELECT v.id_venta, v.fecha_venta, v.id_usuario, v.id_empleado, v.metodo_pago, v.total,
       d.id_producto, d.cantidad, d.precio_unitario, d.subtotal
FROM   venta v
JOIN   detalle_venta d ON d.id_venta = v.id_venta
WHERE  v.fecha_venta >= TRUNC(SYSDATE)
ORDER BY v.id_venta, d.id_detalle;

-- P8. Trigger de sentencia: un UPDATE de 3 filas genera UNA sola fila de auditoría
UPDATE venta SET metodo_pago = metodo_pago WHERE id_venta IN (5001, 5002, 5003);
COMMIT;

SELECT * FROM auditoria_ventas ORDER BY id_auditoria;

-- P9. Trigger de fila: reponer el stock crítico genera UNA fila de auditoría por inventario
UPDATE inventario SET cantidad = cantidad + 10 WHERE cantidad <= stock_minimo;
COMMIT;

SELECT a.id_auditoria, p.nombre AS producto, s.nombre AS sede,
       a.stock_anterior, a.stock_nuevo, a.movimiento, a.fecha_cambio
FROM   auditoria_stock a
JOIN   inventario i ON i.id_inventario = a.id_inventario
JOIN   producto p   ON p.id_producto   = i.id_producto
JOIN   sede s       ON s.id_sede       = i.id_sede
ORDER BY a.id_auditoria;

-- P10. Funciones públicas del package usadas desde SQL
SELECT pkg_ventas.total_gastado_usuario(1) AS gastado_cliente_1,
       pkg_ventas.total_gastado_usuario(6) AS gastado_cliente_6,
       pkg_ventas.obtener_total_venta(5020) AS total_venta_5020,
       fn_total_general_ventas             AS total_general
FROM   dual;
