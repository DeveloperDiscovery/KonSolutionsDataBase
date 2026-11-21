/* ============================================================================
   140_RUTA_QUITAR_DUPLICADOS_ENSAMBLE.sql
   En la ruta indicada (por defecto RT0000086) que ya tiene ENSAMBLE DE POLO (script 139), quita las filas viejas que el ensamble reemplaza:
   los subprocesos de COSTURA ARMADO DE PIEZAS (ARMDO), PEGADO DE CUELLO Y PUNOS (PEGAD) y CIERRES Y OJALES (CIERR) con sus filas de adentro,
   pero SOLO cuando son filas viejas (tipo de operacion, sin operacion del catalogo). Si un subproceso tiene operaciones del catalogo
   (por ejemplo las del propio ensamble) NO se toca. Tambien borra las precedencias de las filas quitadas.
   Nota: esas filas viejas se guardan en INGENIERIA.VW_RUTAS_NODOS con COD_TIPO_OPERACION_PRODUCCION (ARMPZ, PGCLL, OJALB)
   y sin operaciones hijas. Las operaciones del catalogo (las del ensamble) estan en la tabla hija PRODUCCION_RUTAS_ESTRUCTURA_OPERACIONES.
   Es idempotente (si no hay nada que quitar, no hace nada). Requiere los scripts 122 y 141. Hacer copia de seguridad antes.
   ============================================================================ */
SET NOCOUNT ON;
IF OBJECT_ID(N'INGENIERIA.VW_RUTAS_NODOS') IS NULL THROW 50596, N'Falta el script 141 (tabla hija de operaciones de la ruta): correlo primero y despues este.', 1;
DECLARE @RUTA NVARCHAR(100) = N'RT0000086';
IF NOT EXISTS (SELECT 1 FROM INGENIERIA.PRODUCCION_RUTAS WHERE COD_RUTA_PRODUCCION = @RUTA) THROW 50597, N'La ruta indicada no existe.', 1;
DECLARE @ENS NVARCHAR(10) = (SELECT TOP 1 COD_OPERACION FROM INGENIERIA.OPERACIONES WHERE DES_OPERACION = N'ENSAMBLE DE POLO');
IF @ENS IS NULL OR NOT EXISTS (SELECT 1 FROM INGENIERIA.VW_RUTAS_NODOS WHERE COD_RUTA_PRODUCCION = @RUTA AND COD_OPERACION = @ENS)
    THROW 50598, N'La ruta todavia no tiene ENSAMBLE DE POLO: corre antes el script 139. No se quito nada.', 1;
CREATE TABLE #Q (NUM INT PRIMARY KEY, DES NVARCHAR(100) COLLATE DATABASE_DEFAULT);
INSERT #Q (NUM, DES)
SELECT s.NUM_ESTRUCTURA_RUTA_PROCESO, s.COD_SUB_PROCESO
FROM INGENIERIA.VW_RUTAS_NODOS s
JOIN INGENIERIA.VW_RUTAS_NODOS p ON p.COD_RUTA_PRODUCCION = s.COD_RUTA_PRODUCCION AND p.NUM_ESTRUCTURA_RUTA_PROCESO = s.NUM_ESTRUCTURA_RUTA_PROCESO_PADRE
WHERE s.COD_RUTA_PRODUCCION = @RUTA AND s.FLG_SUB_PROCESO = 1 AND p.FLG_PROCESO = 1 AND p.COD_PROCESO = N'COSTU' AND s.COD_SUB_PROCESO IN (N'ARMDO', N'PEGAD', N'CIERR')
  AND NOT EXISTS (   -- ningun descendiente con operacion del catalogo
        SELECT 1 FROM INGENIERIA.VW_RUTAS_NODOS h
        WHERE h.COD_RUTA_PRODUCCION = s.COD_RUTA_PRODUCCION AND h.COD_OPERACION IS NOT NULL AND h.NUM_ESTRUCTURA_RUTA_PROCESO_PADRE = s.NUM_ESTRUCTURA_RUTA_PROCESO);
DECLARE @N INT, @T INT = 0, @CNT INT;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT NUM FROM #Q ORDER BY NUM;
OPEN cur; FETCH NEXT FROM cur INTO @N;
WHILE @@FETCH_STATUS = 0
BEGIN
    CREATE TABLE #R (CAN INT);
    INSERT #R EXEC dbo.PROC_INGENIERIA_RUTAS_OPERACIONES_QUITAR @COD_RUTA_PRODUCCION = @RUTA, @NUM_ESTRUCTURA_RUTA_PROCESO = @N;
    SELECT @CNT = CAN FROM #R; DROP TABLE #R;
    SET @T += @CNT;
    FETCH NEXT FROM cur INTO @N;
END
CLOSE cur; DEALLOCATE cur;
DECLARE @NS INT = (SELECT COUNT(*) FROM #Q);
PRINT N'Filas viejas quitadas de ' + @RUTA + N': ' + CAST(@T AS NVARCHAR(10)) + N' (' + CAST(@NS AS NVARCHAR(10)) + N' subproceso(s))';
DECLARE @TOT DECIMAL(18,3) = (SELECT VAL_SAM_TOTAL FROM INGENIERIA.FN_RUTAS_RESUMEN(@RUTA) WHERE COD_RUTA_PRODUCCION = @RUTA);
PRINT N'Minutos estandar por unidad de la ruta: ' + CAST(@TOT AS NVARCHAR(30));
DROP TABLE #Q;
GO
