/* ============================================================================
   96 - ERROR "Error converting data type decimal to decimal" AL GRABAR UNA LINEA DE ORDEN DE COMPRA / SERVICIO
   ----------------------------------------------------------------------------
   Causa: COMERCIAL.ENTIDADES_PRODUCTOS_TIPOS_PRECIOS.VAL_PRECIO (el ultimo precio del producto por proveedor y tipo de precio, que se graba
   al registrar una compra) era VAL_DECIMAL = decimal(10,6): solo admite hasta 9,999.999999. Una linea con precio 25,000 no entraba.
   Correccion: la columna y el parametro @VAL_PRECIO de PROC_COMERCIAL_ENTIDADES_PRODUCTOS_TIPOS_PRECIOS_INSERT y _UPDATE pasan a VAL_PRECIO_UNITARIO = decimal(18,8)
   (el mismo tipo del precio unitario de las lineas). No pierde datos. Se puede ejecutar varias veces. HAZ BACKUP ANTES.
   ============================================================================ */
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.types t ON t.user_type_id = c.user_type_id
			WHERE c.object_id = OBJECT_ID('COMERCIAL.ENTIDADES_PRODUCTOS_TIPOS_PRECIOS') AND c.name = 'VAL_PRECIO' AND t.name <> 'VAL_PRECIO_UNITARIO')
	ALTER TABLE COMERCIAL.ENTIDADES_PRODUCTOS_TIPOS_PRECIOS ALTER COLUMN VAL_PRECIO VAL_PRECIO_UNITARIO NULL
GO
DECLARE @n SYSNAME, @d NVARCHAR(MAX), @c INT, @p INT
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
	SELECT name FROM sys.procedures WHERE name IN ('PROC_COMERCIAL_ENTIDADES_PRODUCTOS_TIPOS_PRECIOS_INSERT', 'PROC_COMERCIAL_ENTIDADES_PRODUCTOS_TIPOS_PRECIOS_UPDATE')
OPEN cur FETCH NEXT FROM cur INTO @n
WHILE @@FETCH_STATUS = 0
BEGIN
	SET @d = OBJECT_DEFINITION(OBJECT_ID('dbo.' + @n))
	IF @d LIKE '%@VAL_PRECIO%VAL_DECIMAL%'
	BEGIN
		-- solo el tipo del parametro @VAL_PRECIO
		DECLARE @i INT = CHARINDEX('@VAL_PRECIO', @d), @j INT
		SET @j = CHARINDEX('VAL_DECIMAL', @d, @i)
		IF @j > 0 AND @j - @i < 40
		BEGIN
			SET @d = STUFF(@d, @j, LEN('VAL_DECIMAL'), 'VAL_PRECIO_UNITARIO')
			SET @c = CHARINDEX('CREATE', @d); SET @p = CHARINDEX('PROCEDURE', @d)
			SET @d = STUFF(@d, @c, @p - @c + 9, 'ALTER PROCEDURE')
			EXEC sys.sp_executesql @d
			PRINT 'Corregido el parametro @VAL_PRECIO de ' + @n
		END
	END
	FETCH NEXT FROM cur INTO @n
END
CLOSE cur DEALLOCATE cur
GO
