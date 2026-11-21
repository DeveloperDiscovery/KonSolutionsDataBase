/* =====================================================================================================================
   103 - ARREGLO: al quitar un Tipo de Estado de una opcion (X del chip) -> "Invalid object name
   'ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS_DEPENDECIA'"
   PROC_ESTANDAR_OPCIONES_PROCESOS_ESTADOS_DELETE tenia mal escrito el nombre de la tabla (DEPENDECIA, sin la N). Se corrige sobre la
   definicion que tiene tu base (REPLACE + CREATE -> ALTER). No toca tablas ni datos. Se puede ejecutar varias veces.
   La tabla correcta es ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS_DEPENDENCIA: NO ejecutes el script 102 si esa tabla existe.
   ===================================================================================================================== */
DECLARE @def NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.PROC_ESTANDAR_OPCIONES_PROCESOS_ESTADOS_DELETE'));
IF @def IS NULL BEGIN RAISERROR('No existe PROC_ESTANDAR_OPCIONES_PROCESOS_ESTADOS_DELETE.', 16, 1); RETURN END
IF CHARINDEX('DEPENDECIA', @def) = 0
	PRINT 'El procedimiento no tiene el nombre mal escrito: no hay nada que cambiar.'
ELSE
BEGIN
	SET @def = REPLACE(@def, 'DEPENDECIA', 'DEPENDENCIA');
	SET @def = STUFF(@def, PATINDEX('%CREATE%PROC%', @def), LEN('CREATE'), 'ALTER');
	EXEC sys.sp_executesql @def;
	PRINT 'PROC_ESTANDAR_OPCIONES_PROCESOS_ESTADOS_DELETE corregido.';
END
GO
-- Revision: ningun otro procedimiento, funcion o vista nombra la tabla mal escrita (debe devolver 0 filas)
SELECT SCHEMA_NAME(o.schema_id) + '.' + o.name AS objeto_con_nombre_mal_escrito
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
WHERE m.definition LIKE '%DEPENDECIA%';
GO
