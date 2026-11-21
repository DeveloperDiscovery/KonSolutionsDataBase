/* =====================================================================================================================
   101 - PROC_ESTANDAR_TIPOS_OPERACION_SHOWALL devuelve DES_TIPO_ESTADO_RELACIONADO
   La grilla de Tipos de Operacion muestra la descripcion del tipo de estado relacionado. El procedimiento ya hacia el JOIN
   (alias b, sobre COD_TIPO_ESTADO_RELACIONADO) pero devolvia la descripcion como DES_TIPO_ESTADO, que ningun modelo lee.
   Se agrega la misma descripcion con el nombre DES_TIPO_ESTADO_RELACIONADO, sin quitar nada. Se parcha la definicion que tiene
   tu base (CREATE -> ALTER). Se puede ejecutar varias veces. HAZ BACKUP ANTES.
   ===================================================================================================================== */
DECLARE @def NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.PROC_ESTANDAR_TIPOS_OPERACION_SHOWALL'));
IF @def IS NULL BEGIN RAISERROR('No existe PROC_ESTANDAR_TIPOS_OPERACION_SHOWALL.', 16, 1); RETURN END
IF CHARINDEX('DES_TIPO_ESTADO_RELACIONADO', @def) > 0
	PRINT 'Ya devuelve DES_TIPO_ESTADO_RELACIONADO: no hay nada que cambiar.'
ELSE
BEGIN
	DECLARE @a NVARCHAR(200) = N'b.[DES_TIPO_ESTADO] AS [DES_TIPO_ESTADO],';
	IF CHARINDEX(@a, @def) = 0 BEGIN RAISERROR('No encontre la columna b.[DES_TIPO_ESTADO] en la definicion; no se cambio nada.', 16, 1); RETURN END
	SET @def = REPLACE(@def, @a, @a + N' b.[DES_TIPO_ESTADO] AS [DES_TIPO_ESTADO_RELACIONADO],');
	SET @def = STUFF(@def, PATINDEX('%CREATE%PROC%', @def), LEN('CREATE'), 'ALTER');
	EXEC sys.sp_executesql @def;
	PRINT 'PROC_ESTANDAR_TIPOS_OPERACION_SHOWALL ahora devuelve DES_TIPO_ESTADO_RELACIONADO.';
END
GO
