/* ============================================================================
   99 - PRE_UNITARIO Y PRE_TOTAL DE LOS COMPONENTES DE DISENO ADMITEN IMPORTES ALTOS
   ----------------------------------------------------------------------------
   INGENIERIA.DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO.PRE_UNITARIO y PRE_TOTAL eran VAL_DECIMAL = decimal(10,6) (maximo 9,999.999999): un importe de 10,000 o mas
   daba "Error converting data type decimal to decimal" (mismo problema del script 96). Pasan a VAL_PRECIO_UNITARIO = decimal(18,8), igual que sus parametros
   @PRE_UNITARIO y @PRE_TOTAL en PROC_INGENIERIA_DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO_INSERT y _UPDATE. No pierde datos. Se puede ejecutar varias veces. HAZ BACKUP ANTES.
   ============================================================================ */
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.types t ON t.user_type_id = c.user_type_id
			WHERE c.object_id = OBJECT_ID('INGENIERIA.DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO') AND c.name = 'PRE_UNITARIO' AND t.name <> 'VAL_PRECIO_UNITARIO')
	ALTER TABLE INGENIERIA.DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO ALTER COLUMN PRE_UNITARIO VAL_PRECIO_UNITARIO NULL
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.types t ON t.user_type_id = c.user_type_id
			WHERE c.object_id = OBJECT_ID('INGENIERIA.DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO') AND c.name = 'PRE_TOTAL' AND t.name <> 'VAL_PRECIO_UNITARIO')
	ALTER TABLE INGENIERIA.DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO ALTER COLUMN PRE_TOTAL VAL_PRECIO_UNITARIO NULL
GO
DECLARE @n SYSNAME, @d NVARCHAR(MAX), @c INT, @p INT, @par NVARCHAR(30), @i INT, @j INT
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
	SELECT name FROM sys.procedures WHERE name IN ('PROC_INGENIERIA_DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO_INSERT', 'PROC_INGENIERIA_DISENOS_VERSION_SECTOR_COMPONENTE_PRODUCTO_UPDATE')
OPEN cur FETCH NEXT FROM cur INTO @n
WHILE @@FETCH_STATUS = 0
BEGIN
	SET @d = OBJECT_DEFINITION(OBJECT_ID('dbo.' + @n))
	DECLARE @cambio BIT = 0
	DECLARE pc CURSOR LOCAL FAST_FORWARD FOR SELECT v FROM (VALUES ('@PRE_UNITARIO'), ('@PRE_TOTAL')) x(v)
	OPEN pc FETCH NEXT FROM pc INTO @par
	WHILE @@FETCH_STATUS = 0
	BEGIN
		SET @i = CHARINDEX(@par + CHAR(9), @d)
		IF @i = 0 SET @i = CHARINDEX(@par + ' ', @d)
		IF @i > 0
		BEGIN
			SET @j = CHARINDEX('VAL_DECIMAL', @d, @i)
			IF @j > 0 AND @j - @i < 40
			BEGIN
				SET @d = STUFF(@d, @j, LEN('VAL_DECIMAL'), 'VAL_PRECIO_UNITARIO')
				SET @cambio = 1
			END
		END
		FETCH NEXT FROM pc INTO @par
	END
	CLOSE pc DEALLOCATE pc
	IF @cambio = 1
	BEGIN
		SET @c = CHARINDEX('CREATE', @d); SET @p = CHARINDEX('PROCEDURE', @d)
		SET @d = STUFF(@d, @c, @p - @c + 9, 'ALTER PROCEDURE')
		EXEC sys.sp_executesql @d
		PRINT 'Corregidos @PRE_UNITARIO / @PRE_TOTAL de ' + @n
	END
	FETCH NEXT FROM cur INTO @n
END
CLOSE cur DEALLOCATE cur
GO
