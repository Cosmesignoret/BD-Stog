-- ================================================================
-- BDY1103 - Taller de Base de Datos | EFT | Caso STOG
-- 04: package PKG_VENTAS (elementos públicos y privados)
-- ================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE pkg_ventas
IS
    -- Tipos públicos: así otros bloques y aplicaciones pueden armar un carrito
    TYPE t_item IS RECORD (
        id_producto producto.id_producto%TYPE,
        cantidad    detalle_venta.cantidad%TYPE
    );
    TYPE t_carrito IS VARRAY(10) OF t_item;

    PROCEDURE registrar_venta (
        p_id_usuario  IN NUMBER,
        p_id_empleado IN NUMBER,
        p_id_producto IN NUMBER,
        p_cantidad    IN NUMBER,
        p_metodo_pago IN VARCHAR2
    );

    PROCEDURE registrar_venta_carrito (
        p_id_usuario  IN NUMBER,
        p_id_empleado IN NUMBER,
        p_carrito     IN t_carrito,
        p_metodo_pago IN VARCHAR2
    );

    FUNCTION obtener_total_venta (p_id_venta IN NUMBER) RETURN NUMBER;

    FUNCTION total_gastado_usuario (p_id_usuario IN NUMBER) RETURN NUMBER;

    PROCEDURE mostrar_resumen_usuario (p_id_usuario IN NUMBER);
END pkg_ventas;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_ventas
IS
    -- Línea ya validada y calculada, lista para insertar
    TYPE t_linea IS RECORD (
        id_producto   producto.id_producto%TYPE,
        id_inventario inventario.id_inventario%TYPE,
        cantidad      detalle_venta.cantidad%TYPE,
        precio_unit   detalle_venta.precio_unitario%TYPE,
        subtotal      detalle_venta.subtotal%TYPE
    );
    TYPE t_lineas IS VARRAY(10) OF t_linea;

    -- Violación de un CHECK (ORA-02290), por ejemplo stock negativo
    e_check_violado EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_check_violado, -2290);

    -- ============== PRIVADOS ==============

    -- RN1: cliente y vendedor deben existir
    PROCEDURE validar_usuario_empleado (p_id_usuario IN NUMBER, p_id_empleado IN NUMBER)
    IS
        v_aux NUMBER;
    BEGIN
        BEGIN
            SELECT id_usuario INTO v_aux FROM usuario WHERE id_usuario = p_id_usuario;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20010, 'El cliente ' || p_id_usuario || ' no existe.');
        END;
        BEGIN
            SELECT id_empleado INTO v_aux FROM empleado WHERE id_empleado = p_id_empleado;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20011, 'El empleado ' || p_id_empleado || ' no existe.');
        END;
    END validar_usuario_empleado;

    -- RN2: máximo 3 compras por cliente en el día
    PROCEDURE validar_limite_diario (p_id_usuario IN NUMBER)
    IS
        v_compras_hoy NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_compras_hoy
        FROM   venta
        WHERE  id_usuario = p_id_usuario
        AND    fecha_venta >= TRUNC(SYSDATE) AND fecha_venta < TRUNC(SYSDATE) + 1;

        IF v_compras_hoy >= 3 THEN
            RAISE_APPLICATION_ERROR(-20012, 'El cliente ya alcanzo el limite de 3 compras en el dia.');
        END IF;
    END validar_limite_diario;

    -- La venta descuenta stock de la sede donde trabaja el vendedor
    FUNCTION fn_sede_empleado (p_id_empleado IN NUMBER) RETURN NUMBER
    IS
        v_id_sede empleado.id_sede%TYPE;
    BEGIN
        SELECT id_sede INTO v_id_sede FROM empleado WHERE id_empleado = p_id_empleado;
        RETURN v_id_sede;
    END fn_sede_empleado;

    -- RN3 y RN4: cantidad válida y stock suficiente en esa sede
    PROCEDURE validar_stock (
        p_id_producto   IN  NUMBER,
        p_id_sede       IN  NUMBER,
        p_cantidad      IN  NUMBER,
        p_id_inventario OUT NUMBER
    )
    IS
        v_stock inventario.cantidad%TYPE;
    BEGIN
        IF p_cantidad IS NULL OR p_cantidad <= 0 OR p_cantidad <> TRUNC(p_cantidad) THEN
            RAISE_APPLICATION_ERROR(-20013, 'La cantidad debe ser un numero entero mayor que cero.');
        END IF;

        SELECT id_inventario, cantidad
        INTO   p_id_inventario, v_stock
        FROM   inventario
        WHERE  id_producto = p_id_producto
        AND    id_sede     = p_id_sede;

        IF v_stock < p_cantidad THEN
            RAISE_APPLICATION_ERROR(-20014, 'Stock insuficiente del producto ' || p_id_producto ||
                                            ' en la sede (disponible: ' || v_stock || ').');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20015, 'El producto ' || p_id_producto || ' no existe o no se vende en la sede ' || p_id_sede || '.');
    END validar_stock;

    FUNCTION fn_precio_producto (p_id_producto IN NUMBER) RETURN NUMBER
    IS
        v_precio producto.precio%TYPE;
    BEGIN
        SELECT precio INTO v_precio FROM producto WHERE id_producto = p_id_producto;
        RETURN v_precio;
    END fn_precio_producto;

    -- ============== PÚBLICOS ==============

    PROCEDURE registrar_venta_carrito (
        p_id_usuario  IN NUMBER,
        p_id_empleado IN NUMBER,
        p_carrito     IN t_carrito,
        p_metodo_pago IN VARCHAR2
    )
    IS
        v_lineas      t_lineas := t_lineas();
        v_id_sede     sede.id_sede%TYPE;
        v_metodo      venta.metodo_pago%TYPE := UPPER(TRIM(p_metodo_pago));
        v_id_venta    venta.id_venta%TYPE;
        v_bruto       NUMBER;
        v_total_bruto NUMBER := 0;
        v_total_final NUMBER := 0;
    BEGIN
        SAVEPOINT inicio_venta;

        validar_usuario_empleado(p_id_usuario, p_id_empleado);
        validar_limite_diario(p_id_usuario);

        IF v_metodo IS NULL OR v_metodo NOT IN ('EFECTIVO', 'DEBITO', 'CREDITO', 'TRANSFERENCIA') THEN
            RAISE_APPLICATION_ERROR(-20017, 'Metodo de pago invalido: ' || p_metodo_pago || '.');
        END IF;

        IF p_carrito IS NULL OR p_carrito.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20019, 'El carrito esta vacio.');
        END IF;

        v_id_sede := fn_sede_empleado(p_id_empleado);

        -- Primera pasada: valida y calcula cada ítem antes de escribir nada
        FOR i IN 1 .. p_carrito.COUNT LOOP
            FOR j IN 1 .. i - 1 LOOP
                IF p_carrito(j).id_producto = p_carrito(i).id_producto THEN
                    RAISE_APPLICATION_ERROR(-20018, 'El producto ' || p_carrito(i).id_producto ||
                                                    ' esta repetido en el carrito.');
                END IF;
            END LOOP;

            v_lineas.EXTEND;
            v_lineas(i).id_producto := p_carrito(i).id_producto;
            v_lineas(i).cantidad    := p_carrito(i).cantidad;
            validar_stock(p_carrito(i).id_producto, v_id_sede, p_carrito(i).cantidad,
                          v_lineas(i).id_inventario);

            v_bruto                 := fn_precio_producto(p_carrito(i).id_producto) * p_carrito(i).cantidad;
            v_lineas(i).subtotal    := fn_calcular_total_con_descuento(p_carrito(i).id_producto,
                                                                       p_carrito(i).cantidad);
            v_lineas(i).precio_unit := ROUND(v_lineas(i).subtotal / p_carrito(i).cantidad);
            v_total_bruto           := v_total_bruto + v_bruto;
            v_total_final           := v_total_final + v_lineas(i).subtotal;
        END LOOP;

        -- Segunda pasada: cabecera (trigger de sentencia), detalle y stock (trigger de fila)
        v_id_venta := seq_venta.NEXTVAL;
        INSERT INTO venta (id_venta, fecha_venta, total, metodo_pago, id_usuario, id_empleado)
        VALUES (v_id_venta, SYSDATE, v_total_final, v_metodo, p_id_usuario, p_id_empleado);

        FOR i IN 1 .. v_lineas.COUNT LOOP
            INSERT INTO detalle_venta (id_detalle, cantidad, precio_unitario, subtotal, id_venta, id_producto)
            VALUES (seq_detalle_venta.NEXTVAL, v_lineas(i).cantidad, v_lineas(i).precio_unit,
                    v_lineas(i).subtotal, v_id_venta, v_lineas(i).id_producto);

            UPDATE inventario
            SET    cantidad = cantidad - v_lineas(i).cantidad
            WHERE  id_inventario = v_lineas(i).id_inventario;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Venta ' || v_id_venta || ' registrada | Sede ' || v_id_sede ||
                             ' | Items: ' || v_lineas.COUNT ||
                             ' | Bruto: $' || v_total_bruto ||
                             ' | Descuento: $' || (v_total_bruto - v_total_final) ||
                             ' | Total: $' || v_total_final);
    EXCEPTION
        WHEN e_check_violado THEN
            ROLLBACK TO inicio_venta;
            RAISE_APPLICATION_ERROR(-20020, 'La venta dejaria stock negativo; se deshizo completa.');
        WHEN OTHERS THEN
            ROLLBACK TO inicio_venta;
            RAISE;
    END registrar_venta_carrito;

    -- Venta de un solo producto: reutiliza el carrito con un ítem
    PROCEDURE registrar_venta (
        p_id_usuario  IN NUMBER,
        p_id_empleado IN NUMBER,
        p_id_producto IN NUMBER,
        p_cantidad    IN NUMBER,
        p_metodo_pago IN VARCHAR2
    )
    IS
        v_carrito t_carrito := t_carrito();
    BEGIN
        v_carrito.EXTEND;
        v_carrito(1).id_producto := p_id_producto;
        v_carrito(1).cantidad    := p_cantidad;
        registrar_venta_carrito(p_id_usuario, p_id_empleado, v_carrito, p_metodo_pago);
    END registrar_venta;

    FUNCTION obtener_total_venta (p_id_venta IN NUMBER) RETURN NUMBER
    IS
    BEGIN
        RETURN fn_total_venta(p_id_venta);
    END obtener_total_venta;

    FUNCTION total_gastado_usuario (p_id_usuario IN NUMBER) RETURN NUMBER
    IS
        CURSOR c_ventas_usuario (p_usuario NUMBER) IS
            SELECT total FROM venta WHERE id_usuario = p_usuario;
        v_total NUMBER := 0;
    BEGIN
        FOR r IN c_ventas_usuario(p_id_usuario) LOOP
            v_total := v_total + r.total;
        END LOOP;
        RETURN v_total;
    END total_gastado_usuario;

    PROCEDURE mostrar_resumen_usuario (p_id_usuario IN NUMBER)
    IS
        TYPE t_resumen IS RECORD (
            id_usuario usuario.id_usuario%TYPE,
            nombre     VARCHAR2(101),
            compras    NUMBER,
            monto      NUMBER
        );
        v_resumen t_resumen;
    BEGIN
        SELECT u.id_usuario, u.primer_nombre || ' ' || u.apellido_paterno, COUNT(v.id_venta)
        INTO   v_resumen.id_usuario, v_resumen.nombre, v_resumen.compras
        FROM   usuario u
        LEFT JOIN venta v ON v.id_usuario = u.id_usuario
        WHERE  u.id_usuario = p_id_usuario
        GROUP BY u.id_usuario, u.primer_nombre, u.apellido_paterno;

        v_resumen.monto := total_gastado_usuario(p_id_usuario);

        DBMS_OUTPUT.PUT_LINE('Cliente ' || v_resumen.id_usuario || ' - ' || v_resumen.nombre ||
                             ' | Compras: ' || v_resumen.compras ||
                             ' | Total gastado: $' || v_resumen.monto);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('El cliente ' || p_id_usuario || ' no existe.');
    END mostrar_resumen_usuario;

END pkg_ventas;
/
SHOW ERRORS
