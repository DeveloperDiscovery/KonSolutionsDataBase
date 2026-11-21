/* ============================================================================
   138_RUTAS_COLUMNAS_COSTO.sql
   Deja preparada la ruta de operaciones (la copia que se asigna a cada diseno/version, y tambien las matrices) para guardar mas adelante
   los tarifarios (costos). Solo agrega columnas NULL, con tipos de usuario (UDT); NO calcula ni cambia nada todavia:
     COD_MONEDA          moneda de la tarifa
     VAL_TARIFA_MINUTO   tarifa por minuto de esta fila (cuando se defina el tarifario)
     VAL_COSTO_UNITARIO  costo de esta fila por unidad de producto (SAM x veces x tarifa), lo calculara el tarifario
     FEC_TARIFA          fecha de la tarifa aplicada
   Idempotente. Ejecutar en la base destino. Sin cambios de logica: los procedimientos existentes siguen igual (las columnas quedan vacias).
   ============================================================================ */
SET NOCOUNT ON;
IF COL_LENGTH('INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA', 'COD_MONEDA') IS NULL
    ALTER TABLE INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA ADD COD_MONEDA COD_MONEDA NULL;
IF COL_LENGTH('INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA', 'VAL_TARIFA_MINUTO') IS NULL
    ALTER TABLE INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA ADD VAL_TARIFA_MINUTO VAL_DECIMAL NULL;
IF COL_LENGTH('INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA', 'VAL_COSTO_UNITARIO') IS NULL
    ALTER TABLE INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA ADD VAL_COSTO_UNITARIO VAL_DECIMAL NULL;
IF COL_LENGTH('INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA', 'FEC_TARIFA') IS NULL
    ALTER TABLE INGENIERIA.PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA ADD FEC_TARIFA FEC_DATE NULL;
GO
PRINT '138: columnas de costo listas en PRODUCCION_RUTAS_OPERACIONES_ESTRUCTURA';
GO
