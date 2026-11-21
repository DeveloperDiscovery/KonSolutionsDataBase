/* ============================================================================
   143_CLASES_OPERACION_TIPO_ESTADO.sql
   Asigna el "tipo de estado relacionado" a las clases de operacion que lo tienen vacio (ESTANDAR.CLASES_OPERACION.COD_TIPO_ESTADO_RELACIONADO).
   Se toma el tipo de estado que ya usan los tipos de operacion de cada clase (los mas representativos):
     CMPRS  COMPRAS DE BIENES Y SERVICIOS            -> 326 COMPRA LOCAL DE BIENES        (lo usan 9 de sus 13 tipos)
     CTZBN  COTIZACION DE VENTA DE BIENES Y SERVICIOS -> 40  COTIZACIONES                  (sus 4 tipos)
     ORDCM  ORDENES DE COMPRA DE BIENES Y SERVICIOS   -> 10  ORDENES DE COMPRA             (el tipo de ordenes locales de bienes)
     PEDBN  PEDIDOS DE VENTA DE BIENES Y SERVICIOS    -> 43  PEDIDOS DE VENTA LOCAL        (el tipo de pedido local de bienes)
     PRFRM  PROFORMA DE COMPRA DE BIENES Y SERVICIOS  -> 41  PROFORMAS DE COMPRA DE BIENES (el tipo de proforma local de bienes)
   NO se asigna VNTAS (VENTAS DE BIENES Y SERVICIOS): no tiene tipos de operacion ni existe un tipo de estado de ventas; creelo en Estados y luego asignalo en la clase.
   Solo toca las clases que estan vacias (no pisa las que ya tienen uno, como PRCEP) y solo si el tipo de estado existe. Repetible. Cambialos desde el dialogo de la clase si prefieres otro.
   ============================================================================ */
SET NOCOUNT ON;
DECLARE @m TABLE (cl NVARCHAR(10), te INT);
INSERT @m VALUES (N'CMPRS', 326), (N'CTZBN', 40), (N'ORDCM', 10), (N'PEDBN', 43), (N'PRFRM', 41);
UPDATE c SET COD_TIPO_ESTADO_RELACIONADO = m.te, COD_USUARIO_ACTUALIZACION = N'SCRIPT143', COD_ESTACION_ACTUALIZACION = N'SCRIPT143', FEC_ACTUALIZACION = GETDATE()
FROM ESTANDAR.CLASES_OPERACION c JOIN @m m ON m.cl = c.COD_CLASE_OPERACION
WHERE c.COD_TIPO_ESTADO_RELACIONADO IS NULL AND EXISTS (SELECT 1 FROM ESTANDAR.TIPOS_ESTADOS te WHERE te.COD_TIPO_ESTADO = m.te);
DECLARE @n INT = @@ROWCOUNT;
PRINT N'143: clases de operacion con tipo de estado relacionado asignado: ' + CAST(@n AS NVARCHAR(10));
DECLARE @v INT = (SELECT COUNT(*) FROM ESTANDAR.CLASES_OPERACION WHERE COD_TIPO_ESTADO_RELACIONADO IS NULL);
PRINT N'Clases que siguen sin tipo de estado relacionado: ' + CAST(@v AS NVARCHAR(10)) + N' (VNTAS: no hay un tipo de estado de ventas)';
GO
