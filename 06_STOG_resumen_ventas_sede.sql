-- ================================================================
-- BDY1103 - Taller de Base de Datos | EFT | Caso STOG
-- 06: bloque anónimo - resumen mensual de ventas por sede y categoría
--     RECORD, VARRAY, cursores con y sin parámetros, loops anidados
--     y excepciones predefinidas y de usuario
-- ================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    c_anio   CONSTANT NUMBER := 2026;
    c_mes    CONSTANT NUMBER := 11;
    v_inicio DATE := TO_DATE(c_anio || '-' || LPAD(c_mes, 2, '0') || '-01', 'YYYY-MM-DD');
    v_fin    DATE := ADD_MONTHS(TO_DATE(c_anio || '-' || LPAD(c_mes, 2, '0') || '-01', 'YYYY-MM-DD'), 1);

    -- VARRAY con las categorías del catálogo (máximo 5)
    TYPE t_categoria IS RECORD (
        id_categoria categoria.id_categoria%TYPE,
        nombre       categoria.nombre%TYPE
    );
    TYPE t_categorias IS VARRAY(5) OF t_categoria;
    v_categorias t_categorias := t_categorias();

    -- RECORD que acumula lo vendido de una categoría en una sede
    TYPE t_resumen IS RECORD (
        unidades     NUMBER,
        monto        NUMBER,
        mas_vendido  producto.nombre%TYPE,
        unidades_top NUMBER
    );
    r_res t_resumen;

    -- Cursores sin parámetros
    CURSOR c_categorias IS
        SELECT id_categoria, nombre FROM categoria ORDER BY id_categoria;

    CURSOR c_sedes IS
        SELECT id_sede, nombre FROM sede ORDER BY id_sede;

    -- Cursor complejo con parámetros: productos vendidos de una categoría, en una sede y período
    CURSOR c_ventas_categoria (p_id_sede NUMBER, p_id_categoria NUMBER, p_inicio DATE, p_fin DATE) IS
        SELECT p.nombre, SUM(d.cantidad) AS unidades, SUM(d.subtotal) AS monto
        FROM   venta v
        JOIN   empleado e      ON e.id_empleado = v.id_empleado
        JOIN   detalle_venta d ON d.id_venta    = v.id_venta
        JOIN   producto p      ON p.id_producto = d.id_producto
        WHERE  e.id_sede      = p_id_sede
        AND    p.id_categoria = p_id_categoria
        AND    v.fecha_venta >= p_inicio
        AND    v.fecha_venta <  p_fin
        GROUP BY p.nombre
        ORDER BY SUM(d.cantidad) DESC, p.nombre;

    v_total_sede       NUMBER;
    v_total_tienda     NUMBER := 0;
    v_pct              NUMBER;
    v_sedes_procesadas PLS_INTEGER := 0;
    e_sede_sin_ventas  EXCEPTION;
BEGIN
    -- Carga del VARRAY (si hubiera más de 5 categorías salta SUBSCRIPT_OUTSIDE_LIMIT)
    FOR r_cat IN c_categorias LOOP
        v_categorias.EXTEND;
        v_categorias(v_categorias.COUNT).id_categoria := r_cat.id_categoria;
        v_categorias(v_categorias.COUNT).nombre       := r_cat.nombre;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('=== RESUMEN DE VENTAS ' || LPAD(c_mes, 2, '0') || '/' || c_anio ||
                         ' POR SEDE Y CATEGORIA ===');

    -- Loop 1: sedes
    FOR r_sede IN c_sedes LOOP
        BEGIN
            SELECT NVL(SUM(d.subtotal), 0)
            INTO   v_total_sede
            FROM   venta v
            JOIN   empleado e      ON e.id_empleado = v.id_empleado
            JOIN   detalle_venta d ON d.id_venta    = v.id_venta
            WHERE  e.id_sede = r_sede.id_sede
            AND    v.fecha_venta >= v_inicio
            AND    v.fecha_venta <  v_fin;

            IF v_total_sede = 0 THEN
                RAISE e_sede_sin_ventas;
            END IF;

            DBMS_OUTPUT.PUT_LINE(CHR(10) || r_sede.nombre || ' | Total: $' || v_total_sede);

            -- Loop 2: categorías del VARRAY
            FOR i IN 1 .. v_categorias.COUNT LOOP
                r_res.unidades     := 0;
                r_res.monto        := 0;
                r_res.mas_vendido  := NULL;
                r_res.unidades_top := 0;

                -- Loop 3: productos vendidos (cursor con parámetros)
                FOR r_venta IN c_ventas_categoria(r_sede.id_sede, v_categorias(i).id_categoria,
                                                  v_inicio, v_fin) LOOP
                    r_res.unidades := r_res.unidades + r_venta.unidades;
                    r_res.monto    := r_res.monto + r_venta.monto;
                    -- El cursor viene ordenado por unidades: la primera fila es el más vendido
                    IF r_res.mas_vendido IS NULL THEN
                        r_res.mas_vendido  := r_venta.nombre;
                        r_res.unidades_top := r_venta.unidades;
                    END IF;
                END LOOP;

                IF r_res.unidades > 0 THEN
                    v_pct := ROUND(r_res.monto / v_total_sede * 100, 2);

                    -- Si el período ya se procesó, la UNIQUE dispara DUP_VAL_ON_INDEX y se actualiza
                    BEGIN
                        INSERT INTO resumen_ventas_sede (id_resumen, anio, mes, id_sede, id_categoria,
                                                         unidades, monto, participacion_pct, fecha_proceso)
                        VALUES (seq_resumen.NEXTVAL, c_anio, c_mes, r_sede.id_sede, v_categorias(i).id_categoria,
                                r_res.unidades, r_res.monto, v_pct, SYSDATE);
                    EXCEPTION
                        WHEN DUP_VAL_ON_INDEX THEN
                            UPDATE resumen_ventas_sede
                            SET    unidades = r_res.unidades, monto = r_res.monto,
                                   participacion_pct = v_pct, fecha_proceso = SYSDATE
                            WHERE  anio = c_anio AND mes = c_mes
                            AND    id_sede = r_sede.id_sede
                            AND    id_categoria = v_categorias(i).id_categoria;
                    END;

                    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_categorias(i).nombre, 11) ||
                                         ' Unid: ' || LPAD(r_res.unidades, 3) ||
                                         ' | $' || LPAD(r_res.monto, 8) ||
                                         ' | ' || LPAD(TO_CHAR(v_pct, 'FM990.00'), 6) || '%' ||
                                         ' | Top: ' || r_res.mas_vendido || ' (' || r_res.unidades_top || ')');
                END IF;
            END LOOP;

            v_total_tienda     := v_total_tienda + v_total_sede;
            v_sedes_procesadas := v_sedes_procesadas + 1;
        EXCEPTION
            WHEN e_sede_sin_ventas THEN
                DBMS_OUTPUT.PUT_LINE(CHR(10) || r_sede.nombre || ': sin ventas en el periodo, no se genera resumen.');
        END;
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Sedes procesadas: ' || v_sedes_procesadas ||
                         ' | Total STOG del periodo: $' || v_total_tienda);
EXCEPTION
    WHEN SUBSCRIPT_OUTSIDE_LIMIT THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Error: hay mas categorias que la capacidad del VARRAY (5).');
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Error inesperado: ' || SQLERRM);
        RAISE;
END;
/

-- Resultado guardado
SELECT r.anio, r.mes, s.nombre AS sede, c.nombre AS categoria,
       r.unidades, r.monto, r.participacion_pct
FROM   resumen_ventas_sede r
JOIN   sede s      ON s.id_sede      = r.id_sede
JOIN   categoria c ON c.id_categoria = r.id_categoria
ORDER BY r.id_sede, r.id_categoria;
