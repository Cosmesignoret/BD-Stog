-- ================================================================
-- BDY1103 - TALLER DE BASE DE DATOS
-- EVALUACION PARCIAL 2
-- CASO STOG - TIENDA DE VIDEOJUEGOS
-- ARCHIVO 2: SOLUCION INTEGRAL EP2
-- Ejecutar DESPUES de STOG_EP2_creacion_y_datos.sql
-- ================================================================

SET SERVEROUTPUT ON;

-- ================================================================
-- PARTE A - PROCEDIMIENTOS ALMACENADOS (IE2.1.1 / IE2.1.2)
-- ================================================================

-- ----------------------------------------------------------------
-- A1. PROCEDIMIENTO SIN PARAMETROS: sp_stock_bajo
-- Proposito:
--   Recorrer masivamente el catalogo de productos e inventarios de STOG miau
--   y mostrar aquellos cuyo stock actual es menor o igual al stock minimo.
-- Justificacion:
--   No requiere parametros porque la regla de stock critico
--   (cantidad <= stock_minimo) es transversal y evalua todo el catalogo miau.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_stock_bajo
IS
    v_encontrados NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== PRODUCTOS CON STOCK BAJO O CRITICO EN STOG ===');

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
            ' | Minimo: ' || r.stock_minimo ||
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

-- ----------------------------------------------------------------
-- A2. PROCEDIMIENTO CON PARAMETROS: sp_reporte_categoria
-- Proposito:
--   Mostrar todos los productos pertenecientes a una categoria especifica
--   junto con su precio, stock disponible y sede.
-- Justificacion:
--   Requiere el parametro p_id_categoria para filtrar dinamicamente el
--   conjunto de datos segun la necesidad del usuario o programa que lo invoca miau.
-- ----------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_reporte_categoria (
    p_id_categoria IN NUMBER
)
IS
    v_nombre_categoria categoria.nombre%TYPE;
    v_encontrados      NUMBER := 0;
BEGIN
    IF p_id_categoria IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Error: debe proporcionar un ID de categoria valido.');
        RETURN;
    END IF;

    SELECT nombre
    INTO   v_nombre_categoria
    FROM   categoria
    WHERE  id_categoria = p_id_categoria;

    DBMS_OUTPUT.PUT_LINE(
        '=== REPORTE DE CATEGORIA ' || p_id_categoria ||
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
        DBMS_OUTPUT.PUT_LINE('La categoria existe pero no posee productos registrados.');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('La categoria indicada (' || p_id_categoria || ') no existe.');
END sp_reporte_categoria;
/


-- ================================================================
-- PARTE B - FUNCIONES ALMACENADAS (IE2.1.3 / IE2.1.4)
-- ================================================================

-- ----------------------------------------------------------------
-- B1. FUNCION CON PARAMETROS: fn_calcular_total_con_descuento
-- Proposito:
--   Calcular el total de una linea de venta para un producto y cantidad,
--   aplicando automaticamente el porcentaje de descuento si el producto
--   posee una promocion vigente a la fecha actual.
-- Justificacion:
--   Devuelve un valor escalar (NUMBER) reutilizable tanto en consultas SQL
--   masivas sobre el catalogo como dentro de programas PL/SQL.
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
            'La cantidad debe ser un numero entero mayor a cero.'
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

        IF TRUNC(SYSDATE) >= TRUNC(v_inicio)
           AND (v_fin IS NULL OR TRUNC(SYSDATE) <= TRUNC(v_fin)) THEN
            v_descuento := ROUND(v_subtotal * (v_porcentaje / 100), 2);
        END IF;
    END IF;

    v_total := v_subtotal - v_descuento;
    RETURN ROUND(v_total, 2);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20051,
            'No existe el producto o la promocion indicada.'
        );
END fn_calcular_total_con_descuento;
/

-- ----------------------------------------------------------------
-- B2. FUNCION CON PARAMETRO: fn_total_venta
-- Proposito:
--   Obtener el monto total registrado para una venta especifica miau.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_total_venta (
    p_id_venta IN NUMBER
)
RETURN NUMBER
IS
    v_total venta.total%TYPE;
BEGIN
    SELECT total
    INTO   v_total
    FROM   venta
    WHERE  id_venta = p_id_venta;

    RETURN v_total;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20031, 'La venta indicada no existe.');
END fn_total_venta;
/

-- ----------------------------------------------------------------
-- B3. FUNCION SIN PARAMETROS: fn_total_general_ventas
-- Proposito:
--   Devolver el monto total acumulado de todas las ventas registradas en STOG.
-- Justificacion:
--   No requiere parametros porque consolida el total global de ventas
--   de toda la tienda, permitiendo su uso en SELECT y bloques PL/SQL.
-- ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_total_general_ventas
RETURN NUMBER
IS
    v_total NUMBER;
BEGIN
    SELECT NVL(SUM(total), 0)
    INTO   v_total
    FROM   venta;

    RETURN v_total;
END fn_total_general_ventas;
/


-- ================================================================
-- PARTE C - PACKAGE DE VENTAS CON ELEMENTOS PUBLICOS Y PRIVADOS
--           (IE2.2.1 / IE2.2.2)
-- ================================================================
-- Arquitectura de PKG_VENTAS:
--   PUBLICOS (en PACKAGE specification):
--     * registrar_venta(...)
--     * obtener_total_venta(...)
--     * total_gastado_usuario(...)
--     * mostrar_resumen_usuario(...)
--   PRIVADOS (encapsulados solo en PACKAGE BODY):
--     * validar_usuario_empleado(...)
--     * validar_limite_diario(...)
--     * validar_stock(...)
--     * fn_precio_producto(...)
--     * fn_descuento_promocion(...)
-- ================================================================

-- C1. ESPECIFICACION DEL PACKAGE (INTERFAZ PUBLICA)
CREATE OR REPLACE PACKAGE pkg_ventas
IS
    -- Registra una venta completa validando reglas de negocio y descontando stock
    PROCEDURE registrar_venta (
        p_id_usuario  IN NUMBER,
        p_id_empleado IN NUMBER,
        p_id_producto IN NUMBER,
        p_cantidad    IN NUMBER,
        p_metodo_pago IN VARCHAR2
    );

    -- Obtiene el total de una venta especifica
    FUNCTION obtener_total_venta (
        p_id_venta IN NUMBER
    ) RETURN NUMBER;

    -- Calcula el monto total gastado historicamente por un usuario
    FUNCTION total_gastado_usuario (
        p_id_usuario IN NUMBER
    ) RETURN NUMBER;

    -- Muestra el resumen integral de un usuario (usando RECORD completo)
    PROCEDURE mostrar_resumen_usuario (
        p_id_usuario IN NUMBER
    );
END pkg_ventas;
/

-- C2. CUERPO DEL PACKAGE (IMPLEMENTACION PUBLICA Y CONSTRUCTORES PRIVADOS)
CREATE OR REPLACE PACKAGE BODY pkg_ventas
IS
    -- ============================================================
    -- SUBPROGRAMAS PRIVADOS (NO VISIBLES FUERA DEL PACKAGE)
    -- ============================================================

    -- PRIVADO 1: Validar existencia de usuario y empleado (RN1)
    PROCEDURE validar_usuario_empleado (
        p_id_usuario  IN NUMBER,
        p_id_empleado IN NUMBER
    )
    IS
        v_dummy_usuario  usuario.id_usuario%TYPE;
        v_dummy_empleado empleado.id_empleado%TYPE;
    BEGIN
        BEGIN
            SELECT id_usuario
            INTO   v_dummy_usuario
            FROM   usuario
            WHERE  id_usuario = p_id_usuario;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20010, 'El usuario (cliente) indicado no existe.');
        END;

        BEGIN
            SELECT id_empleado
            INTO   v_dummy_empleado
            FROM   empleado
            WHERE  id_empleado = p_id_empleado;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20011, 'El empleado vendedor indicado no existe.');
        END;
    END validar_usuario_empleado;

    -- PRIVADO 2: Validar limite de maximo 3 compras diarias por usuario (RN2)
    PROCEDURE validar_limite_diario (
        p_id_usuario IN NUMBER
    )
    IS
        v_compras_hoy NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO   v_compras_hoy
        FROM   venta
        WHERE  id_usuario         = p_id_usuario
        AND    TRUNC(fecha_venta) = TRUNC(SYSDATE);

        IF v_compras_hoy >= 3 THEN
            RAISE_APPLICATION_ERROR(
                -20012,
                'El usuario ya alcanzo el limite maximo de 3 compras en el dia.'
            );
        END IF;
    END validar_limite_diario;

    -- PRIVADO 3: Validar cantidad entera positiva y stock suficiente en inventario (RN3, RN4)
    PROCEDURE validar_stock (
        p_id_producto   IN  NUMBER,
        p_cantidad      IN  NUMBER,
        p_id_inventario OUT NUMBER
    )
    IS
        v_stock inventario.cantidad%TYPE;
    BEGIN
        IF p_cantidad IS NULL OR p_cantidad <= 0 OR p_cantidad <> TRUNC(p_cantidad) THEN
            RAISE_APPLICATION_ERROR(
                -20013,
                'La cantidad solicitada debe ser un numero entero mayor que cero.'
            );
        END IF;

        SELECT p.id_inventario, i.cantidad
        INTO   p_id_inventario, v_stock
        FROM   producto p
        JOIN   inventario i ON i.id_inventario = p.id_inventario
        WHERE  p.id_producto = p_id_producto;

        IF v_stock < p_cantidad THEN
            RAISE_APPLICATION_ERROR(
                -20014,
                'Stock insuficiente para realizar la venta (Disponible: ' || v_stock || ').'
            );
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20015, 'El producto indicado no existe.');
    END validar_stock;

    -- PRIVADO 4: Obtener precio base unitario del producto
    FUNCTION fn_precio_producto (
        p_id_producto IN NUMBER
    )
    RETURN NUMBER
    IS
        v_precio producto.precio%TYPE;
    BEGIN
        SELECT precio
        INTO   v_precio
        FROM   producto
        WHERE  id_producto = p_id_producto;

        RETURN v_precio;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20016, 'No fue posible obtener el precio del producto.');
    END fn_precio_producto;

    -- PRIVADO 5: Calcular monto de descuento segun promocion vigente del producto (RN5)
    FUNCTION fn_descuento_promocion (
        p_id_producto IN NUMBER,
        p_subtotal    IN NUMBER
    )
    RETURN NUMBER
    IS
        v_id_promo   producto.id_promocion%TYPE;
        v_porcentaje promocion.porcentaje%TYPE;
        v_inicio     promocion.fecha_inicio%TYPE;
        v_fin        promocion.fecha_fin%TYPE;
    BEGIN
        SELECT id_promocion
        INTO   v_id_promo
        FROM   producto
        WHERE  id_producto = p_id_producto;

        IF v_id_promo IS NULL THEN
            RETURN 0;
        END IF;

        SELECT porcentaje, fecha_inicio, fecha_fin
        INTO   v_porcentaje, v_inicio, v_fin
        FROM   promocion
        WHERE  id_promocion = v_id_promo;

        IF TRUNC(SYSDATE) >= TRUNC(v_inicio)
           AND (v_fin IS NULL OR TRUNC(SYSDATE) <= TRUNC(v_fin)) THEN
            RETURN ROUND(p_subtotal * (v_porcentaje / 100), 2);
        ELSE
            RETURN 0;
        END IF;
    END fn_descuento_promocion;

    -- ============================================================
    -- SUBPROGRAMAS PUBLICOS (EXPUESTOS EN LA ESPECIFICACION)
    -- ============================================================

    -- PUBLICO 1: Registrar venta integral
    PROCEDURE registrar_venta (
        p_id_usuario  IN NUMBER,
        p_id_empleado IN NUMBER,
        p_id_producto IN NUMBER,
        p_cantidad    IN NUMBER,
        p_metodo_pago IN VARCHAR2
    )
    IS
        v_id_inventario     inventario.id_inventario%TYPE;
        v_metodo_pago       venta.metodo_pago%TYPE;
        v_precio_base       NUMBER;
        v_subtotal_bruto    NUMBER;
        v_descuento         NUMBER;
        v_total_final       NUMBER;
        v_precio_unit_final NUMBER;
        v_id_venta          venta.id_venta%TYPE;
        v_id_detalle        detalle_venta.id_detalle%TYPE;
    BEGIN
        SAVEPOINT inicio_venta;

        -- 1. Validaciones internas mediante constructores privados y reglas de dominio
        validar_usuario_empleado(p_id_usuario, p_id_empleado);
        validar_limite_diario(p_id_usuario);
        validar_stock(p_id_producto, p_cantidad, v_id_inventario);

        IF p_metodo_pago IS NULL
           OR TRIM(UPPER(p_metodo_pago)) NOT IN ('EFECTIVO', 'DEBITO', 'CREDITO', 'TRANSFERENCIA') THEN
            RAISE_APPLICATION_ERROR(
                -20017,
                'Metodo de pago invalido. Valores permitidos: EFECTIVO, DEBITO, CREDITO, TRANSFERENCIA.'
            );
        END IF;
        v_metodo_pago := TRIM(UPPER(p_metodo_pago));

        -- 2. Calculo de importes usando funciones privadas y funcion almacenada
        v_precio_base       := fn_precio_producto(p_id_producto);
        v_subtotal_bruto    := v_precio_base * p_cantidad;
        v_descuento         := fn_descuento_promocion(p_id_producto, v_subtotal_bruto);
        v_total_final       := fn_calcular_total_con_descuento(p_id_producto, p_cantidad);
        v_precio_unit_final := ROUND(v_total_final / p_cantidad, 2);

        -- 3. Obtencion de correlativos de secuencia
        v_id_venta   := seq_venta.NEXTVAL;
        v_id_detalle := seq_detalle_venta.NEXTVAL;

        -- 4. Insercion de cabecera en VENTA (dispara trigger de sentencia)
        INSERT INTO venta (
            id_venta, fecha_venta, total, metodo_pago, id_usuario, id_empleado
        ) VALUES (
            v_id_venta, TRUNC(SYSDATE), v_total_final, v_metodo_pago, p_id_usuario, p_id_empleado
        );

        -- 5. Insercion de linea en DETALLE_VENTA
        INSERT INTO detalle_venta (
            id_detalle, cantidad, precio_unitario, subtotal, id_venta, id_producto
        ) VALUES (
            v_id_detalle, p_cantidad, v_precio_unit_final, v_total_final, v_id_venta, p_id_producto
        );

        -- 6. Descuento de stock en INVENTARIO (dispara trigger de fila)
        UPDATE inventario
        SET    cantidad = cantidad - p_cantidad
        WHERE  id_inventario = v_id_inventario;

        DBMS_OUTPUT.PUT_LINE('=== VENTA REGISTRADA CORRECTAMENTE EN STOG ===');
        DBMS_OUTPUT.PUT_LINE('ID Venta       : ' || v_id_venta);
        DBMS_OUTPUT.PUT_LINE('Usuario ID     : ' || p_id_usuario || ' | Empleado ID: ' || p_id_empleado);
        DBMS_OUTPUT.PUT_LINE('Producto ID    : ' || p_id_producto || ' | Cantidad: ' || p_cantidad);
        DBMS_OUTPUT.PUT_LINE('Subtotal Bruto : $' || v_subtotal_bruto);
        DBMS_OUTPUT.PUT_LINE('Descuento Promo: $' || v_descuento);
        DBMS_OUTPUT.PUT_LINE('Total Final    : $' || v_total_final);

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO inicio_venta;
            RAISE;
    END registrar_venta;

    -- PUBLICO 2: Obtener total de una venta reutilizando la funcion almacenada
    FUNCTION obtener_total_venta (
        p_id_venta IN NUMBER
    )
    RETURN NUMBER
    IS
    BEGIN
        RETURN fn_total_venta(p_id_venta);
    END obtener_total_venta;

    -- PUBLICO 3: Calcular total gastado por un usuario
    FUNCTION total_gastado_usuario (
        p_id_usuario IN NUMBER
    )
    RETURN NUMBER
    IS
        v_total NUMBER := 0;

        CURSOR c_ventas_usuario IS
            SELECT total
            FROM   venta
            WHERE  id_usuario = p_id_usuario;
    BEGIN
        FOR r IN c_ventas_usuario LOOP
            v_total := v_total + r.total;
        END LOOP;

        RETURN v_total;
    END total_gastado_usuario;

    -- PUBLICO 4: Mostrar resumen del usuario integrando RECORD completo
    PROCEDURE mostrar_resumen_usuario (
        p_id_usuario IN NUMBER
    )
    IS
        TYPE t_resumen_usuario IS RECORD (
            id_usuario         usuario.id_usuario%TYPE,
            nombre             usuario.primer_nombre%TYPE,
            apellido           usuario.apellido_paterno%TYPE,
            compras_realizadas NUMBER,
            monto_total        NUMBER
        );

        v_resumen t_resumen_usuario;
    BEGIN
        SELECT u.id_usuario,
               u.primer_nombre,
               u.apellido_paterno,
               (SELECT COUNT(*) FROM venta v WHERE v.id_usuario = u.id_usuario)
        INTO   v_resumen.id_usuario,
               v_resumen.nombre,
               v_resumen.apellido,
               v_resumen.compras_realizadas
        FROM   usuario u
        WHERE  u.id_usuario = p_id_usuario;

        v_resumen.monto_total := total_gastado_usuario(p_id_usuario);

        DBMS_OUTPUT.PUT_LINE('--- RESUMEN DEL USUARIO (PACKAGE) ---');
        DBMS_OUTPUT.PUT_LINE('ID Usuario         : ' || v_resumen.id_usuario);
        DBMS_OUTPUT.PUT_LINE('Nombre Completo    : ' || v_resumen.nombre || ' ' || v_resumen.apellido);
        DBMS_OUTPUT.PUT_LINE('Compras Realizadas : ' || v_resumen.compras_realizadas);
        DBMS_OUTPUT.PUT_LINE('Monto Total Gastado: $' || v_resumen.monto_total);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('El usuario indicado no existe.');
    END mostrar_resumen_usuario;

END pkg_ventas;
/


-- ================================================================
-- PARTE D - TRIGGERS A NIVEL DE SENTENCIA Y DE FILA (IE2.3.1 / IE2.3.2)
-- ================================================================

-- ----------------------------------------------------------------
-- D1. TRIGGER A NIVEL DE SENTENCIA: trg_auditoria_ventas_stmt
-- Proposito:
--   Registrar en AUDITORIA_VENTAS cada operacion DML (INSERT, UPDATE o DELETE)
--   ejecutada sobre la tabla VENTA.
-- Justificacion:
--   Se define a nivel de sentencia (sin FOR EACH ROW) porque audita el evento
--   global ocurrido sobre la tabla VENTA una vez por sentencia ejecutada.
-- ----------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_auditoria_ventas_stmt
AFTER INSERT OR UPDATE OR DELETE
ON venta
BEGIN
    IF INSERTING THEN
        INSERT INTO auditoria_ventas (
            id_auditoria, operacion, fecha_operacion, usuario_bd
        ) VALUES (
            seq_aud_venta.NEXTVAL, 'INSERT', SYSDATE, USER
        );
    ELSIF UPDATING THEN
        INSERT INTO auditoria_ventas (
            id_auditoria, operacion, fecha_operacion, usuario_bd
        ) VALUES (
            seq_aud_venta.NEXTVAL, 'UPDATE', SYSDATE, USER
        );
    ELSIF DELETING THEN
        INSERT INTO auditoria_ventas (
            id_auditoria, operacion, fecha_operacion, usuario_bd
        ) VALUES (
            seq_aud_venta.NEXTVAL, 'DELETE', SYSDATE, USER
        );
    END IF;
END trg_auditoria_ventas_stmt;
/

-- ----------------------------------------------------------------
-- D2. TRIGGER A NIVEL DE FILA: trg_auditar_stock
-- Proposito:
--   Registrar automaticamente en AUDITORIA_STOCK el stock anterior (:OLD)
--   y el stock nuevo (:NEW) cada vez que cambia la cantidad de un inventario.
-- Justificacion:
--   Se define a nivel de fila (FOR EACH ROW) porque requiere acceder a los
--   valores :OLD.cantidad y :NEW.cantidad de cada registro afectado.
-- ----------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_auditar_stock
AFTER UPDATE OF cantidad
ON inventario
FOR EACH ROW
BEGIN
    IF NVL(:OLD.cantidad, -1) <> NVL(:NEW.cantidad, -1) THEN
        INSERT INTO auditoria_stock (
            id_auditoria,
            id_inventario,
            stock_anterior,
            stock_nuevo,
            fecha_cambio,
            usuario_bd
        ) VALUES (
            seq_auditoria.NEXTVAL,
            :NEW.id_inventario,
            :OLD.cantidad,
            :NEW.cantidad,
            SYSDATE,
            USER
        );
    END IF;
END trg_auditar_stock;
/


-- ================================================================
-- PARTE E - PRUEBAS GUIADAS Y PRUEBA INTEGRAL
-- ================================================================

-- E1. PRUEBA PROCEDIMIENTO SIN PARAMETROS (sp_stock_bajo)
BEGIN
    sp_stock_bajo;
END;
/

-- E2. PRUEBA PROCEDIMIENTO CON PARAMETROS (sp_reporte_categoria)
BEGIN
    sp_reporte_categoria(1);
END;
/

-- E3. PRUEBA DE FUNCIONES CON Y SIN PARAMETROS DESDE SENTENCIAS SQL
-- Funcion con parametros aplicada masivamente al catalogo de productos:
SELECT id_producto,
       nombre,
       precio AS precio_lista,
       fn_calcular_total_con_descuento(id_producto, 1) AS total_1_unidad_con_promo,
       fn_calcular_total_con_descuento(id_producto, 2) AS total_2_unidades_con_promo
FROM   producto
ORDER BY id_producto;

-- Funcion con parametro para una venta especifica y funcion sin parametros para el total general:
SELECT fn_total_venta(5001)        AS total_venta_5001,
       fn_total_general_ventas()   AS total_general_antes_nueva_venta
FROM   dual;

-- E4. PRUEBA DE FUNCIONES DESDE UN BLOQUE PL/SQL
DECLARE
    v_total_5001    NUMBER;
    v_total_general NUMBER;
BEGIN
    v_total_5001    := fn_total_venta(5001);
    v_total_general := fn_total_general_ventas();

    DBMS_OUTPUT.PUT_LINE('--- PRUEBA FUNCIONES EN PL/SQL ---');
    DBMS_OUTPUT.PUT_LINE('Total venta 5001          : $' || v_total_5001);
    DBMS_OUTPUT.PUT_LINE('Total general acumulado   : $' || v_total_general);
END;
/

-- E5. PRUEBA INTEGRAL EXITOSA MEDIANTE EL PACKAGE (pkg_ventas)
-- Contexto de la prueba:
--   * Usuario 1 (Ana Torres) existe y tiene 1 venta historica ($29.990).
--   * Empleado 1 (Camila Fuentes) existe.
--   * Producto 1 (The Witcher 3: Wild Hunt) cuesta $29.990, tiene Promo 1 vigente (10%)
--     y posee stock inicial de 40 unidades en el inventario 1.
--   * Se compran 2 unidades con metodo 'DEBITO':
--       Subtotal bruto = $59.980
--       Descuento 10%  = $5.998
--       Total final    = $53.982
--       Nuevo stock    = 38 unidades
--   * Al insertar en VENTA se dispara trg_auditoria_ventas_stmt (nivel sentencia).
--   * Al descontar en INVENTARIO se dispara trg_auditar_stock (nivel fila).
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- RESUMEN DEL USUARIO 1 ANTES DE LA VENTA ---');
    pkg_ventas.mostrar_resumen_usuario(1);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- EJECUTANDO REGISTRO DE VENTA EN PACKAGE ---');
    pkg_ventas.registrar_venta(
        p_id_usuario  => 1,
        p_id_empleado => 1,
        p_id_producto => 1,
        p_cantidad    => 2,
        p_metodo_pago => 'DEBITO'
    );

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- RESUMEN DEL USUARIO 1 DESPUES DE LA VENTA ---');
    pkg_ventas.mostrar_resumen_usuario(1);
END;
/

COMMIT;

-- E6. CONSULTAS DE EVIDENCIA POST-EJECUCION (100% ALINEADAS CON EL USUARIO 1 Y PRODUCTO 1)
-- 1) Verificar ventas del usuario 1 (debe aparecer la venta 5001 y la nueva venta 5010 por $53.982)
SELECT * FROM venta WHERE id_usuario = 1 ORDER BY id_venta;

-- 2) Verificar detalle de venta registrado (debe aparecer el detalle 9010 con cantidad 2 y subtotal $53.982)
SELECT * FROM detalle_venta WHERE id_venta = 5010 ORDER BY id_detalle;

-- 3) Verificar actualizacion de stock del producto 1 (debe bajar de 40 a 38)
SELECT p.id_producto,
       p.nombre,
       i.id_inventario,
       i.cantidad AS stock_actual
FROM   producto p
JOIN   inventario i ON i.id_inventario = p.id_inventario
WHERE  p.id_producto = 1;

-- 4) Verificar Trigger a Nivel de Sentencia en AUDITORIA_VENTAS (operacion INSERT)
SELECT * FROM auditoria_ventas ORDER BY id_auditoria;

-- 5) Verificar Trigger a Nivel de Fila en AUDITORIA_STOCK (stock_anterior = 40, stock_nuevo = 38)
SELECT * FROM auditoria_stock ORDER BY id_auditoria;

-- 6) Verificar funciones publicas del Package y funcion sin parametros desde SQL
SELECT pkg_ventas.obtener_total_venta(5010)    AS total_venta_5010_pkg,
       pkg_ventas.total_gastado_usuario(1)     AS total_gastado_usuario_1,
       fn_total_general_ventas()               AS nuevo_total_general_tienda
FROM   dual;


-- ================================================================
-- E7. PRUEBAS DE EXCEPCIONES Y REGLAS DE NEGOCIO (EJECUTAR UNA A LA VEZ)
-- ================================================================

-- Caso Error 1: Usuario no existe (Error -20010)
-- BEGIN pkg_ventas.registrar_venta(999, 1, 1, 1, 'DEBITO'); END;
-- /

-- Caso Error 2: Empleado no existe (Error -20011)
-- BEGIN pkg_ventas.registrar_venta(1, 999, 1, 1, 'DEBITO'); END;
-- /

-- Caso Error 3: Cantidad invalida <= 0, decimal o NULL (Error -20013)
-- BEGIN pkg_ventas.registrar_venta(1, 1, 1, 0, 'DEBITO'); END;
-- /

-- Caso Error 4: Stock insuficiente (Producto 4 tiene stock 2, se piden 10 -> Error -20014)
-- BEGIN pkg_ventas.registrar_venta(1, 1, 4, 10, 'DEBITO'); END;
-- /

-- Caso Error 5: Metodo de pago invalido (Error -20017)
-- BEGIN pkg_ventas.registrar_venta(1, 1, 1, 1, 'CRIPTO'); END;
-- /
