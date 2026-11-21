/* ============================================================================
   97b - RESTAURAR LAS FK DEL SCRIPT 97 (deshace el ON DELETE CASCADE)
   ----------------------------------------------------------------------------
   Vuelve a dejar SIN eliminacion en cascada (NO ACTION, como estaban originalmente) las FK que el script 97 paso a CASCADE:
   FK_OPCIONES_PROCESOS_ESTADOS_FLUJOS_APLICACIONES_OPCIONES_BOTONES, FK_ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES_APLICACIONES_OPCIONES_BOTONES,
   FK_SNIPPETS_APLICACIONES_OPCIONES_BOTONES y FK_OPCIONES_PROCESOS_ESTADOS_FLUJOS_DEPENDENCIA_OPCIONES_PROCESOS_ESTADOS_FLUJOS.
   Solo toca las FK en cascada que apuntan a SEGURIDAD.APLICACIONES_OPCIONES_BOTONES o a ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS (las de REPORTES eran en cascada de origen
   y no se tocan). Se puede ejecutar varias veces. NO restaura datos: si ya eliminaste botones con el 97, sus flujos y permisos se perdieron (restaura el backup).
   ============================================================================ */
SET NOCOUNT ON
DECLARE @fk SYSNAME, @sql NVARCHAR(MAX), @n INT = 0
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
	SELECT fk.name
	FROM sys.foreign_keys fk
	WHERE fk.delete_referential_action = 1
	AND fk.name NOT LIKE 'FK_REPORTES_%'
	AND ( fk.referenced_object_id = OBJECT_ID('SEGURIDAD.APLICACIONES_OPCIONES_BOTONES')
		 OR fk.referenced_object_id = OBJECT_ID('ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS') )
OPEN cur FETCH NEXT FROM cur INTO @fk
WHILE @@FETCH_STATUS = 0
BEGIN
	SELECT @sql = N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(f.parent_object_id)) + N'.' + QUOTENAME(OBJECT_NAME(f.parent_object_id)) + N' DROP CONSTRAINT ' + QUOTENAME(f.name) + N';
ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(f.parent_object_id)) + N'.' + QUOTENAME(OBJECT_NAME(f.parent_object_id)) + N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(f.name) + N' FOREIGN KEY ('
		+ STUFF((SELECT N', ' + QUOTENAME(pc.name) FROM sys.foreign_key_columns k JOIN sys.columns pc ON pc.object_id = k.parent_object_id AND pc.column_id = k.parent_column_id WHERE k.constraint_object_id = f.object_id ORDER BY k.constraint_column_id FOR XML PATH('')), 1, 2, N'')
		+ N') REFERENCES ' + QUOTENAME(OBJECT_SCHEMA_NAME(f.referenced_object_id)) + N'.' + QUOTENAME(OBJECT_NAME(f.referenced_object_id)) + N' ('
		+ STUFF((SELECT N', ' + QUOTENAME(rc.name) FROM sys.foreign_key_columns k JOIN sys.columns rc ON rc.object_id = k.referenced_object_id AND rc.column_id = k.referenced_column_id WHERE k.constraint_object_id = f.object_id ORDER BY k.constraint_column_id FOR XML PATH('')), 1, 2, N'')
		+ N') ON DELETE NO ACTION'
	FROM sys.foreign_keys f WHERE f.name = @fk
	EXEC sys.sp_executesql @sql
	PRINT 'FK restaurada (sin cascada): ' + @fk
	SET @n += 1
	FETCH NEXT FROM cur INTO @fk
END
CLOSE cur DEALLOCATE cur
PRINT 'FK pasadas a ON DELETE NO ACTION: ' + CONVERT(VARCHAR(10), @n)
GO
