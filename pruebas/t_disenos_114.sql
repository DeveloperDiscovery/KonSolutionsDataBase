-- Pruebas del script 114 (la lectura de Disenos trae la descripcion del grupo y de la familia).
-- Solo LEE: no crea ni modifica datos. Requiere haber ejecutado antes el 114.
SET NOCOUNT ON;
IF OBJECT_ID('tempdb..##T114') IS NOT NULL DROP TABLE ##T114;
CREATE TABLE ##T114 (ok BIT, msg NVARCHAR(300));
GO
CREATE OR ALTER PROCEDURE dbo.t114_ok @cond BIT, @msg NVARCHAR(300) AS
BEGIN INSERT ##T114 VALUES (ISNULL(@cond,0), @msg); IF ISNULL(@cond,0)=0 PRINT 'FALLA: ' + @msg; END
GO
-- las lecturas se capturan con INSERT ... EXEC en tablas armadas con las columnas reales del procedimiento
DECLARE @cols NVARCHAR(MAX) = (SELECT STRING_AGG(CAST(QUOTENAME(name) + N' ' + system_type_name + N' NULL' AS NVARCHAR(MAX)), N', ') WITHIN GROUP (ORDER BY column_ordinal)
                                FROM sys.dm_exec_describe_first_result_set(N'EXEC dbo.PROC_INGENIERIA_DISENOS_SHOWALL', NULL, 0));
DROP TABLE IF EXISTS tempdb.dbo.t114_all; DROP TABLE IF EXISTS tempdb.dbo.t114_srch; DROP TABLE IF EXISTS tempdb.dbo.t114_id;
EXEC(N'CREATE TABLE tempdb.dbo.t114_all (' + @cols + N')');
EXEC(N'CREATE TABLE tempdb.dbo.t114_srch (' + @cols + N')');
EXEC(N'CREATE TABLE tempdb.dbo.t114_id (' + @cols + N')');
INSERT tempdb.dbo.t114_all EXEC dbo.PROC_INGENIERIA_DISENOS_SHOWALL;
INSERT tempdb.dbo.t114_srch EXEC dbo.PROC_INGENIERIA_DISENOS_SEARCH @SEARCH = N'';
DECLARE @cod NVARCHAR(40) = (SELECT TOP 1 COD_DISENO FROM INGENIERIA.DISENOS ORDER BY COD_DISENO DESC);
INSERT tempdb.dbo.t114_id EXEC dbo.PROC_INGENIERIA_DISENOS_SHOWBYID @COD_DISENO = @cod;
GO
DECLARE @b BIT, @tot INT = (SELECT COUNT(*) FROM INGENIERIA.DISENOS);
SET @b = CASE WHEN COL_LENGTH('tempdb.dbo.t114_all', 'DES_GRUPO_PRODUCTO') IS NOT NULL AND COL_LENGTH('tempdb.dbo.t114_all', 'DES_FAMILIA_PRODUCTO') IS NOT NULL AND COL_LENGTH('tempdb.dbo.t114_all', 'DES_SUB_FAMILIA_PRODUCTO') IS NOT NULL THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SHOWALL devuelve las descripciones de grupo, familia y sub familia';
SET @b = CASE WHEN (SELECT COUNT(*) FROM tempdb.dbo.t114_all) = @tot THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SHOWALL: una fila por diseno (los LEFT JOIN no pierden ni repiten disenos)';
SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_all n LEFT JOIN ESTANDAR.GRUPOS_PRODUCTO g ON g.COD_GRUPO_PRODUCTO = n.COD_GRUPO_PRODUCTO COLLATE DATABASE_DEFAULT
                               WHERE ISNULL(n.DES_GRUPO_PRODUCTO COLLATE DATABASE_DEFAULT, N'~') <> ISNULL(g.DES_GRUPO_PRODUCTO, N'~')) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SHOWALL: la descripcion del grupo es la del catalogo en todos los disenos';
SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_all n LEFT JOIN ESTANDAR.FAMILIAS_PRODUCTO f ON f.COD_GRUPO_PRODUCTO = n.COD_GRUPO_PRODUCTO COLLATE DATABASE_DEFAULT AND f.COD_FAMILIA_PRODUCTO = n.COD_FAMILIA_PRODUCTO COLLATE DATABASE_DEFAULT
                               WHERE ISNULL(n.DES_FAMILIA_PRODUCTO COLLATE DATABASE_DEFAULT, N'~') <> ISNULL(f.DES_FAMILIA_PRODUCTO, N'~')) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SHOWALL: la descripcion de la familia es la del catalogo (grupo + familia) en todos los disenos';
SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_all n LEFT JOIN ESTANDAR.SUB_FAMILIAS_PRODUCTO s ON s.COD_GRUPO_PRODUCTO = n.COD_GRUPO_PRODUCTO COLLATE DATABASE_DEFAULT AND s.COD_FAMILIA_PRODUCTO = n.COD_FAMILIA_PRODUCTO COLLATE DATABASE_DEFAULT AND s.COD_SUB_FAMILIA_PRODUCTO = n.COD_SUB_FAMILIA_PRODUCTO COLLATE DATABASE_DEFAULT
                               WHERE ISNULL(n.DES_SUB_FAMILIA_PRODUCTO COLLATE DATABASE_DEFAULT, N'~') <> ISNULL(s.DES_SUB_FAMILIA_PRODUCTO, N'~')) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SHOWALL: la descripcion de la sub familia sigue siendo la del catalogo';
SET @b = CASE WHEN (SELECT COUNT(*) FROM tempdb.dbo.t114_srch) = @tot AND NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_srch WHERE DES_GRUPO_PRODUCTO IS NULL OR DES_FAMILIA_PRODUCTO IS NULL) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SEARCH (texto vacio): todos los disenos, con descripcion de grupo y de familia';
SET @b = CASE WHEN (SELECT COUNT(*) FROM tempdb.dbo.t114_id) = 1 AND NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_id WHERE DES_GRUPO_PRODUCTO IS NULL OR DES_FAMILIA_PRODUCTO IS NULL OR DES_SUB_FAMILIA_PRODUCTO IS NULL) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SHOWBYID: un solo diseno, con descripcion de grupo, familia y sub familia';
DECLARE @cod2 NVARCHAR(40) = (SELECT TOP 1 COD_DISENO FROM INGENIERIA.DISENOS ORDER BY COD_DISENO DESC), @n INT;
DELETE tempdb.dbo.t114_id; INSERT tempdb.dbo.t114_id EXEC dbo.PROC_INGENIERIA_DISENOS_SHOWBYID @COD_DISENO = N'NO_EXISTE_114';
SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_id) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SHOWBYID de un diseno que no existe: sin filas';
DELETE tempdb.dbo.t114_srch; INSERT tempdb.dbo.t114_srch EXEC dbo.PROC_INGENIERIA_DISENOS_SEARCH @SEARCH = N'ZZZ_NO_EXISTE_114';
SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_srch) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SEARCH de un texto que no existe: sin filas (el filtro sigue igual)';
DELETE tempdb.dbo.t114_srch; INSERT tempdb.dbo.t114_srch EXEC dbo.PROC_INGENIERIA_DISENOS_SEARCH @SEARCH = @cod2;
SET @b = CASE WHEN EXISTS (SELECT 1 FROM tempdb.dbo.t114_srch WHERE COD_DISENO = @cod2) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SEARCH por el codigo de un diseno lo encuentra';
DECLARE @grp NVARCHAR(5) = (SELECT TOP 1 COD_GRUPO_PRODUCTO FROM INGENIERIA.DISENOS WHERE COD_DISENO = @cod2);
DELETE tempdb.dbo.t114_srch; INSERT tempdb.dbo.t114_srch EXEC dbo.PROC_INGENIERIA_DISENOS_SEARCH @SEARCH = @grp;
SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM INGENIERIA.DISENOS d WHERE d.COD_GRUPO_PRODUCTO = @grp AND NOT EXISTS (SELECT 1 FROM tempdb.dbo.t114_srch s WHERE s.COD_DISENO = d.COD_DISENO COLLATE DATABASE_DEFAULT)) THEN 1 ELSE 0 END;
EXEC dbo.t114_ok @b, N'SEARCH por el codigo de un grupo trae todos los disenos de ese grupo (la busqueda filtra como antes)';
DROP TABLE tempdb.dbo.t114_all; DROP TABLE tempdb.dbo.t114_srch; DROP TABLE tempdb.dbo.t114_id;
SELECT CASE WHEN SUM(CASE WHEN ok = 0 THEN 1 ELSE 0 END) = 0 THEN 'OK' ELSE 'HAY FALLAS' END AS resultado, COUNT(*) AS casos, SUM(CASE WHEN ok = 0 THEN 1 ELSE 0 END) AS fallas FROM ##T114;
DROP TABLE ##T114; DROP PROCEDURE dbo.t114_ok;
