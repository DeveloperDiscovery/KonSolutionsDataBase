-- Pruebas del script 116 (PROC_SEGURIDAD_OPCIONES_MOVE: mover una opcion con botones, permisos, flujos y reportes).
-- Cada movimiento se hace dentro de una transaccion que se DESHACE al final: no deja cambios. Aun asi, correr en una COPIA de la base.
-- Usa la opcion 030500 de la aplicacion 00030 (con su subarbol 03050000) si existe, y la carpeta 0300 de la aplicacion 00050 como destino.
SET NOCOUNT ON;
IF OBJECT_ID('tempdb..##T116') IS NOT NULL DROP TABLE ##T116;
CREATE TABLE ##T116 (ok BIT, msg NVARCHAR(300));
GO
CREATE OR ALTER PROCEDURE dbo.t116_ok @cond BIT, @msg NVARCHAR(300) AS
BEGIN INSERT ##T116 VALUES (ISNULL(@cond,0), @msg); IF ISNULL(@cond,0)=0 PRINT 'FALLA: ' + @msg; END
GO
-- filas de las tablas dependientes que llevan una clave (aplicacion, opcion) dada: cuenta por tabla (ESTANDAR.APLICACIONES_OPCIONES_AREAS no existe en todas las instalaciones y no se cuenta)
CREATE OR ALTER FUNCTION dbo.t116_dep (@app NVARCHAR(10), @op NVARCHAR(30)) RETURNS TABLE AS RETURN
SELECT N'AOB' T, COUNT(*) N FROM SEGURIDAD.APLICACIONES_OPCIONES_BOTONES WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'RUO', COUNT(*) FROM SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'RUOB', COUNT(*) FROM SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'FAV', COUNT(*) FROM SEGURIDAD.USUARIOS_APLICACIONES_OPCIONES_FAVORITOS WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'OPE', COUNT(*) FROM ESTANDAR.OPCIONES_PROCESOS_ESTADOS WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'FLU', COUNT(*) FROM ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'DEP', COUNT(*) FROM ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS_DEPENDENCIA WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'APR', COUNT(*) FROM ENTORNO.APLICACIONES_OPCIONES_APROBACIONES WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'SNI', COUNT(*) FROM EXTERNO.SNIPPETS WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'REP', COUNT(*) FROM REPORTES.OPCIONES_BOTONES_REPORTES WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op
UNION ALL SELECT N'NOT', COUNT(*) FROM ENTORNO.NOTIFICACIONES WHERE COD_APLICACION = @app AND COD_OPCION_APLICACION = @op;
GO
-- hay algo que probar?
IF NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00030' AND COD_OPCION_APLICACION = '030500')
   OR NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00050' AND COD_OPCION_APLICACION = '0300')
BEGIN INSERT ##T116 VALUES (0, N'faltan la opcion 030500 (app 00030) o la carpeta 0300 (app 00050) para probar'); PRINT 'FALLA: faltan datos de prueba'; END
GO
DECLARE @b BIT, @antes INT, @despues INT, @fks INT, @fksDesp INT, @conDatos INT;
-- ---- estado inicial ----
SELECT @fks = COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1 OR is_not_trusted = 1;
SELECT * INTO #antes FROM (
    SELECT t.T, SUM(t.N) N FROM (SELECT * FROM dbo.t116_dep('00030', '030500') UNION ALL SELECT * FROM dbo.t116_dep('00030', '03050000')) t GROUP BY t.T) x;
SELECT @conDatos = COUNT(*) FROM #antes WHERE N > 0 AND T IN ('AOB','RUO','RUOB','OPE','FLU','REP');
SET @b = CASE WHEN @conDatos >= 5 THEN 1 ELSE 0 END;
EXEC dbo.t116_ok @b, N'la opcion de prueba tiene botones, permisos por rol, permisos por boton, flujos de estados y reportes (el caso que fallaba)';

-- ---- A. mover la opcion con su subarbol a otra aplicacion y carpeta ----
DECLARE @err NVARCHAR(400) = NULL;
DECLARE @res TABLE (ok BIT, msg NVARCHAR(300));      -- una variable de tabla NO se deshace con el ROLLBACK (la tabla temporal global si)
BEGIN TRAN;
BEGIN TRY
    EXEC dbo.PROC_SEGURIDAD_OPCIONES_MOVE @COD_APLICACION = '00030', @COD_OPCION_APLICACION = '030500', @COD_APLICACION_DESTINO = '00050', @COD_OPCION_APLICACION_DESTINO = '0300', @COD_USUARIO = 'T116', @COD_ESTACION = 'T116';
END TRY
BEGIN CATCH SET @err = ERROR_MESSAGE(); END CATCH
SET @b = CASE WHEN @err IS NULL THEN 1 ELSE 0 END;
INSERT @res VALUES (@b, N'mover la opcion con botones y permisos ya no da error de clave foranea');
IF @err IS NOT NULL PRINT 'detalle: ' + @err;
IF @err IS NULL
BEGIN
    SELECT COD_OPCION_APLICACION INTO #nuevas FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00050' AND COD_USUARIO_ACTUALIZACION = 'T116';
    SET @b = CASE WHEN (SELECT COUNT(*) FROM #nuevas) = 2 AND EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00050' AND COD_OPCION_APLICACION_PADRE = '0300' AND COD_USUARIO_ACTUALIZACION = 'T116' AND DES_OPCION_APLICACION = N'Transacciones de Almac' + NCHAR(233) + N'n') THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'quedan 2 opciones nuevas en la carpeta destino (la opcion y su subopcion), con su nombre');
    -- el codigo nuevo cuelga de su padre: padre + 2 digitos (antes salia solo el sufijo, p. ej. '06', y chocaba o quedaba huerfano)
    SET @b = CASE WHEN EXISTS (SELECT 1 FROM #nuevas WHERE COD_OPCION_APLICACION LIKE '0300[0-9][0-9]' AND COD_OPCION_APLICACION > '030005')
                   AND EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES h JOIN SEGURIDAD.APLICACIONES_OPCIONES p ON p.COD_APLICACION = h.COD_APLICACION AND p.COD_OPCION_APLICACION = h.COD_OPCION_APLICACION_PADRE
                               WHERE h.COD_APLICACION = '00050' AND h.COD_USUARIO_ACTUALIZACION = 'T116' AND h.COD_OPCION_APLICACION <> p.COD_OPCION_APLICACION AND h.COD_OPCION_APLICACION LIKE RTRIM(p.COD_OPCION_APLICACION) + '[0-9][0-9]')
                   AND NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES h JOIN SEGURIDAD.APLICACIONES_OPCIONES p ON p.COD_APLICACION = h.COD_APLICACION AND p.COD_OPCION_APLICACION = h.COD_OPCION_APLICACION_PADRE
                               WHERE h.COD_APLICACION = '00050' AND h.COD_USUARIO_ACTUALIZACION = 'T116' AND h.COD_OPCION_APLICACION NOT LIKE RTRIM(p.COD_OPCION_APLICACION) + '[0-9][0-9]') THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'los codigos nuevos son el del padre + 2 digitos (030006 y 03000600), no solo el sufijo');
    SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00030' AND COD_OPCION_APLICACION IN ('030500', '03050000')) THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'las opciones viejas ya no existen');
    SELECT * INTO #despues FROM (
        SELECT t.T, SUM(t.N) N FROM #nuevas n CROSS APPLY dbo.t116_dep('00050', n.COD_OPCION_APLICACION) t GROUP BY t.T) y;
    SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM #antes a FULL JOIN #despues d ON d.T = a.T WHERE ISNULL(a.N, 0) <> ISNULL(d.N, 0)) THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'cada tabla dependiente conserva TODAS sus filas, ahora con la clave nueva (botones, permisos, flujos, reportes...)');
    SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM (SELECT * FROM dbo.t116_dep('00030', '030500') UNION ALL SELECT * FROM dbo.t116_dep('00030', '03050000')) v WHERE v.N > 0) THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'ninguna tabla dependiente conserva filas con la clave vieja');
    SELECT @fksDesp = COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1 OR is_not_trusted = 1;
    SET @b = CASE WHEN @fksDesp = @fks THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'las claves foraneas quedan activadas y validadas (ninguna suspendida ni sin confiar por el movimiento)');
    SET @b = CASE WHEN EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES_APLICACIONES_OPCIONES_BOTONES' AND is_disabled = 0 AND is_not_trusted = 0) THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'la clave foranea del error original sigue activa y confiable');
    SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES r WHERE r.COD_APLICACION = '00050' AND NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES_BOTONES b WHERE b.COD_APLICACION = r.COD_APLICACION AND b.COD_OPCION_APLICACION = r.COD_OPCION_APLICACION AND b.COD_BOTON_OPCION = r.COD_BOTON_OPCION)) THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'ningun permiso por boton quedo apuntando a un boton que no existe');
    SET @b = CASE WHEN EXISTS (SELECT 1 FROM #nuevas n JOIN SEGURIDAD.APLICACIONES_OPCIONES o ON o.COD_APLICACION = '00050' AND o.COD_OPCION_APLICACION = n.COD_OPCION_APLICACION WHERE o.COD_OPCION_APLICACION_PADRE = '0300')
                   AND (SELECT COUNT(*) FROM #nuevas n JOIN SEGURIDAD.APLICACIONES_OPCIONES o ON o.COD_APLICACION = '00050' AND o.COD_OPCION_APLICACION = n.COD_OPCION_APLICACION WHERE o.COD_OPCION_APLICACION_PADRE IN (SELECT COD_OPCION_APLICACION FROM #nuevas)) = 1 THEN 1 ELSE 0 END;
    INSERT @res VALUES (@b, N'el arbol se reconstruye: la subopcion cuelga de la opcion movida, y esta de la carpeta destino');
    DROP TABLE #nuevas, #despues;
END
IF @@TRANCOUNT > 0 ROLLBACK;
INSERT ##T116 SELECT ok, msg FROM @res;
DECLARE @pm NVARCHAR(300) = (SELECT TOP 1 msg FROM @res WHERE ok = 0);
IF @pm IS NOT NULL PRINT 'FALLA en el bloque del movimiento: ' + @pm;
SELECT @fksDesp = COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1 OR is_not_trusted = 1;
SET @b = CASE WHEN @fksDesp = @fks AND EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00030' AND COD_OPCION_APLICACION = '030500') THEN 1 ELSE 0 END;
EXEC dbo.t116_ok @b, N'al deshacer la transaccion todo vuelve a como estaba (incluidas las claves foraneas)';

-- ---- A2. mover a OTRA APLICACION donde el rol aun no tiene acceso (el segundo error de pantalla: FK a ROLES_USUARIO_APLICACIONES) ----
DECLARE @err2 NVARCHAR(400) = NULL;
DECLARE @res2 TABLE (ok BIT, msg NVARCHAR(300));
DECLARE @appDest NVARCHAR(10) = '00900';
IF EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES WHERE COD_APLICACION = @appDest)
   AND NOT EXISTS (SELECT 1 FROM SEGURIDAD.ROLES_USUARIO_APLICACIONES WHERE COD_ROL_USUARIO = 'SEG' AND COD_APLICACION = @appDest)
BEGIN
    BEGIN TRAN;
    BEGIN TRY
        INSERT SEGURIDAD.APLICACIONES_OPCIONES (COD_APLICACION, COD_OPCION_APLICACION, DES_OPCION_APLICACION, COD_TIPO_OPCION_APLICACION, COD_USUARIO_REGISTRO, FEC_REGISTRO)
        VALUES (@appDest, '99', N'CARPETA PRUEBA 116', 'CRP', 'T116', GETDATE());
        EXEC dbo.PROC_SEGURIDAD_OPCIONES_MOVE @COD_APLICACION = '00030', @COD_OPCION_APLICACION = '030500', @COD_APLICACION_DESTINO = @appDest, @COD_OPCION_APLICACION_DESTINO = '99', @COD_USUARIO = 'T116', @COD_ESTACION = 'T116';
    END TRY
    BEGIN CATCH SET @err2 = ERROR_MESSAGE(); END CATCH
    INSERT @res2 VALUES (CASE WHEN @err2 IS NULL THEN 1 ELSE 0 END, N'mover a otra aplicacion donde el rol no tenia acceso ya no da error de clave foranea');
    IF @err2 IS NULL
    BEGIN
        INSERT @res2 VALUES (CASE WHEN EXISTS (SELECT 1 FROM SEGURIDAD.ROLES_USUARIO_APLICACIONES WHERE COD_ROL_USUARIO = 'SEG' AND COD_APLICACION = @appDest AND FLG_ACCESO_PERMITIDO = 1 AND COD_USUARIO_REGISTRO = 'T116') THEN 1 ELSE 0 END,
                              N'se crea el acceso del rol SEG a la aplicacion nueva, con el mismo acceso que tenia en la de origen (1)');
        INSERT @res2 VALUES (CASE WHEN (SELECT COUNT(*) FROM SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES WHERE COD_APLICACION = @appDest AND COD_ROL_USUARIO = 'SEG') >= 2
                                    AND NOT EXISTS (SELECT 1 FROM SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES WHERE COD_APLICACION = '00030' AND COD_OPCION_APLICACION IN ('030500', '03050000')) THEN 1 ELSE 0 END,
                              N'los permisos por rol de la opcion y su subopcion pasaron a la aplicacion nueva');
        INSERT @res2 VALUES (CASE WHEN (SELECT COUNT(*) FROM SEGURIDAD.ROLES_USUARIO_APLICACIONES WHERE COD_APLICACION = @appDest) = 1 THEN 1 ELSE 0 END,
                              N'se crea una sola fila de acceso por rol (no una por opcion)');
    END
    IF @@TRANCOUNT > 0 ROLLBACK;
    INSERT ##T116 SELECT ok, msg FROM @res2;
    DECLARE @pm2 NVARCHAR(300) = (SELECT TOP 1 msg FROM @res2 WHERE ok = 0);
    IF @pm2 IS NOT NULL PRINT 'FALLA en el movimiento a otra aplicacion: ' + @pm2;
    IF @err2 IS NOT NULL PRINT 'detalle: ' + @err2;
    SET @b = CASE WHEN NOT EXISTS (SELECT 1 FROM SEGURIDAD.ROLES_USUARIO_APLICACIONES WHERE COD_APLICACION = @appDest) AND EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00030' AND COD_OPCION_APLICACION = '030500') THEN 1 ELSE 0 END;
    EXEC dbo.t116_ok @b, N'al deshacer la transaccion no queda ni el acceso creado ni la carpeta de prueba';
END
ELSE
BEGIN INSERT ##T116 VALUES (0, N'faltan datos para probar el movimiento a otra aplicacion (app 00900 sin acceso del rol SEG)'); PRINT 'FALLA: faltan datos para A2'; END

-- ---- B. las validaciones siguen rechazando, sin dejar nada suspendido ----
CREATE TABLE #E (n INT);
DECLARE @sqls TABLE (id INT, sqltxt NVARCHAR(MAX), esperado INT, msg NVARCHAR(200));
INSERT @sqls VALUES
 (1, N'EXEC dbo.PROC_SEGURIDAD_OPCIONES_MOVE ''00030'', ''NOEXISTE'', ''00050'', ''0300'', ''T116'', ''T116''', 51001, N'opcion que no existe'),
 (2, N'EXEC dbo.PROC_SEGURIDAD_OPCIONES_MOVE ''00030'', ''030500'', ''00050'', ''NOEXISTE'', ''T116'', ''T116''', 51002, N'destino que no existe'),
 (3, N'EXEC dbo.PROC_SEGURIDAD_OPCIONES_MOVE ''00030'', ''030500'', ''00030'', ''030501'', ''T116'', ''T116''', 51003, N'destino que no es carpeta'),
 (4, N'EXEC dbo.PROC_SEGURIDAD_OPCIONES_MOVE ''00030'', ''0305'', ''00030'', ''0305'', ''T116'', ''T116''', 51004, N'mover una carpeta sobre si misma'),
 (5, N'EXEC dbo.PROC_SEGURIDAD_OPCIONES_MOVE ''00030'', ''030500'', ''00030'', ''0305'', ''T116'', ''T116''', 51005, N'mover una opcion a la carpeta donde ya esta');
DECLARE @id INT = 1, @t NVARCHAR(MAX), @e INT, @m NVARCHAR(200), @got INT;
WHILE @id <= 5
BEGIN
    SELECT @t = sqltxt, @e = esperado, @m = msg FROM @sqls WHERE id = @id; SET @got = NULL;
    BEGIN TRY EXEC (@t); END TRY BEGIN CATCH SET @got = ERROR_NUMBER(); END CATCH
    SET @b = CASE WHEN @got = @e THEN 1 ELSE 0 END;
    SET @m = N'validacion: ' + @m + N' (' + CAST(@e AS NVARCHAR(10)) + N')';
    EXEC dbo.t116_ok @b, @m;
    SET @id += 1;
END
SELECT @fksDesp = COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1 OR is_not_trusted = 1;
SET @b = CASE WHEN @fksDesp = @fks AND (SELECT COUNT(*) FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE COD_APLICACION = '00030' AND COD_OPCION_APLICACION IN ('030500','03050000')) = 2 THEN 1 ELSE 0 END;
EXEC dbo.t116_ok @b, N'tras las validaciones fallidas no cambio nada';
GO
DROP FUNCTION dbo.t116_dep;
SELECT CASE WHEN SUM(CASE WHEN ok = 0 THEN 1 ELSE 0 END) = 0 THEN 'OK' ELSE 'HAY FALLAS' END AS resultado, COUNT(*) AS casos, SUM(CASE WHEN ok = 0 THEN 1 ELSE 0 END) AS fallas FROM ##T116;
DROP TABLE ##T116;
DROP PROCEDURE dbo.t116_ok;
GO
