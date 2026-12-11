-- ================================================================
-- BDY1103 - Taller de Base de Datos | EFT | Caso STOG
-- 05: triggers de sentencia y de fila
-- ================================================================

-- Nivel de sentencia: una fila de auditoría por cada INSERT/UPDATE/DELETE sobre VENTA
CREATE OR REPLACE TRIGGER trg_auditoria_ventas_stmt
AFTER INSERT OR UPDATE OR DELETE ON venta
DECLARE
    v_operacion auditoria_ventas.operacion%TYPE;
BEGIN
    IF INSERTING THEN
        v_operacion := 'INSERT';
    ELSIF UPDATING THEN
        v_operacion := 'UPDATE';
    ELSE
        v_operacion := 'DELETE';
    END IF;

    INSERT INTO auditoria_ventas (id_auditoria, operacion, fecha_operacion, usuario_bd)
    VALUES (seq_aud_venta.NEXTVAL, v_operacion, SYSDATE, USER);
END trg_auditoria_ventas_stmt;
/
SHOW ERRORS

-- Nivel de fila: guarda el stock anterior y nuevo de cada inventario modificado
CREATE OR REPLACE TRIGGER trg_auditar_stock
AFTER UPDATE OF cantidad ON inventario
FOR EACH ROW
WHEN (NEW.cantidad <> OLD.cantidad)
BEGIN
    INSERT INTO auditoria_stock (id_auditoria, id_inventario, stock_anterior, stock_nuevo,
                                 movimiento, fecha_cambio, usuario_bd)
    VALUES (seq_auditoria.NEXTVAL, :NEW.id_inventario, :OLD.cantidad, :NEW.cantidad,
            CASE WHEN :NEW.cantidad < :OLD.cantidad THEN 'SALIDA' ELSE 'ENTRADA' END,
            SYSDATE, USER);
END trg_auditar_stock;
/
SHOW ERRORS
