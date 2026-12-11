-- ================================================================
-- BDY1103 - Taller de Base de Datos | EFT | Caso STOG
-- 03: procedimientos almacenados
-- ================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Sin parámetros: revisa todo el inventario y registra en ALERTA_STOCK cada fila en stock crítico
CREATE OR REPLACE PROCEDURE sp_stock_bajo
IS
    CURSOR c_criticos IS
        SELECT i.id_inventario, p.nombre AS producto, s.nombre AS sede,
               i.cantidad, i.stock_minimo, i.capacidad_maxima
        FROM   inventario i
        JOIN   producto p ON p.id_producto = i.id_producto
        JOIN   sede s     ON s.id_sede     = i.id_sede
        WHERE  i.cantidad <= i.stock_minimo
        ORDER BY s.id_sede, p.id_producto;

    r_critico    c_criticos%ROWTYPE;
    v_reposicion NUMBER;
    v_total      PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== ALERTAS DE STOCK CRITICO STOG ===');
    OPEN c_criticos;
    LOOP
        FETCH c_criticos INTO r_critico;
        EXIT WHEN c_criticos%NOTFOUND;

        -- Repone hasta 3 veces el mínimo, sin pasar la capacidad de la sede
        v_reposicion := LEAST(NVL(r_critico.capacidad_maxima, r_critico.stock_minimo * 3),
                              r_critico.stock_minimo * 3) - r_critico.cantidad;

        INSERT INTO alerta_stock (id_alerta, id_inventario, stock_actual, stock_minimo,
                                  reposicion_sugerida, fecha_alerta)
        VALUES (seq_alerta.NEXTVAL, r_critico.id_inventario, r_critico.cantidad,
                r_critico.stock_minimo, v_reposicion, SYSDATE);

        v_total := v_total + 1;
        DBMS_OUTPUT.PUT_LINE(RPAD(r_critico.sede, 22) || RPAD(r_critico.producto, 30) ||
                             ' Stock: ' || r_critico.cantidad || '/' || r_critico.stock_minimo ||
                             ' | Reponer: ' || v_reposicion);
    END LOOP;
    CLOSE c_criticos;

    DBMS_OUTPUT.PUT_LINE('Alertas registradas: ' || v_total);
END sp_stock_bajo;
/
SHOW ERRORS

-- Con parámetros: ficha de una categoría con precio final y stock total por producto
CREATE OR REPLACE PROCEDURE sp_reporte_categoria (
    p_id_categoria IN NUMBER
)
IS
    CURSOR c_productos (p_categoria NUMBER) IS
        SELECT id_producto, nombre, plataforma, precio
        FROM   producto
        WHERE  id_categoria = p_categoria
        ORDER BY id_producto;

    v_nombre_categoria categoria.nombre%TYPE;
    v_encontrados      PLS_INTEGER := 0;
    e_categoria_vacia  EXCEPTION;
BEGIN
    SELECT nombre INTO v_nombre_categoria FROM categoria WHERE id_categoria = p_id_categoria;

    DBMS_OUTPUT.PUT_LINE('=== CATEGORIA ' || p_id_categoria || ': ' || v_nombre_categoria || ' ===');
    FOR r IN c_productos(p_id_categoria) LOOP
        v_encontrados := v_encontrados + 1;
        -- Reutiliza las dos funciones almacenadas
        DBMS_OUTPUT.PUT_LINE(RPAD(r.nombre, 30) || ' [' || r.plataforma || ']' ||
                             ' | Lista: $' || r.precio ||
                             ' | Precio final: $' || fn_calcular_total_con_descuento(r.id_producto, 1) ||
                             ' | Stock total: ' || fn_stock_total_producto(r.id_producto));
    END LOOP;

    IF v_encontrados = 0 THEN
        RAISE e_categoria_vacia;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('La categoria ' || p_id_categoria || ' no existe.');
    WHEN e_categoria_vacia THEN
        DBMS_OUTPUT.PUT_LINE('La categoria existe, pero no tiene productos.');
END sp_reporte_categoria;
/
SHOW ERRORS
