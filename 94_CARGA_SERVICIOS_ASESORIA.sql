/* ============================================================================
   94 - CARGA DE SERVICIOS DE ASESORIA (35 subfamilias y 35 productos)
   ----------------------------------------------------------------------------
   Grupo 00007 SERVICIOS, familia ASESORIA (alias ASE). Por cada fila de tu lista:
     - subfamilia = "Tipo de asesoria" (alias = numero de la lista: 001..035)
     - producto   = SOLO la "Descripcion" de la lista (DES_PRODUCTO), dentro de esa subfamilia.
   Tipo de producto SRV, unidad ZZ, tipo de valor de calculo BSIMP (como la familia). El codigo del producto lo genera el SP estandar
   (PROC_ESTANDAR_PRODUCTOS_INSERT) con la estructura del grupo. Si la familia ASE no existe en el grupo 00007 se crea.
   No duplica: se puede ejecutar varias veces (omite lo que ya existe). HAZ BACKUP ANTES.
   ============================================================================ */
SET NOCOUNT ON
DECLARE @g COD_GRUPO_PRODUCTO = '00007', @USR COD_USUARIO = 'CARGA.94', @EST COD_ESTACION = 'CARGA.94'
DECLARE @fc COD_FAMILIA_PRODUCTO, @sc COD_SUB_FAMILIA_PRODUCTO, @cp NVARCHAR(40), @msg NVARCHAR(400)
DECLARE @e TABLE (m NVARCHAR(MAX))
DECLARE @lista TABLE (N INT IDENTITY(1,1), ALIAS NVARCHAR(6), TIPO NVARCHAR(100), DES NVARCHAR(250))
INSERT @lista (ALIAS, TIPO, DES) VALUES
(N'001',N'Administrativa',N'Gestión y organización empresarial'),
(N'002',N'Contable',N'Contabilidad, libros y registros'),
(N'003',N'Tributaria',N'Impuestos, SUNAT y obligaciones fiscales'),
(N'004',N'Financiera',N'Finanzas, presupuestos y flujo de caja'),
(N'005',N'Legal',N'Asuntos jurídicos y legales'),
(N'006',N'Laboral',N'Legislación laboral y relaciones laborales'),
(N'007',N'Recursos Humanos',N'Gestión del talento y selección'),
(N'008',N'Empresarial',N'Dirección y gestión de empresas'),
(N'009',N'Estratégica',N'Planificación y desarrollo estratégico'),
(N'010',N'Comercial',N'Ventas, clientes y estrategias comerciales'),
(N'011',N'Marketing',N'Publicidad, posicionamiento y mercado'),
(N'012',N'Tecnológica',N'Tecnología, infraestructura y sistemas'),
(N'013',N'Informática',N'Software, hardware y soporte informático'),
(N'014',N'Seguridad Informática',N'Ciberseguridad y protección de información'),
(N'015',N'Ingeniería',N'Asesoramiento en ingeniería'),
(N'016',N'Industrial',N'Procesos y productividad industrial'),
(N'017',N'Logística',N'Compras, abastecimiento y distribución'),
(N'018',N'Operaciones',N'Optimización de operaciones'),
(N'019',N'Calidad',N'Gestión y aseguramiento de calidad'),
(N'020',N'Ambiental',N'Gestión ambiental y cumplimiento normativo'),
(N'021',N'Seguridad y Salud',N'Seguridad y salud en el trabajo'),
(N'022',N'Arquitectura',N'Diseño y planificación arquitectónica'),
(N'023',N'Construcción',N'Obras, supervisión y ejecución'),
(N'024',N'Inmobiliaria',N'Gestión y evaluación inmobiliaria'),
(N'025',N'Aduanera',N'Importaciones y exportaciones'),
(N'026',N'Comercio Exterior',N'Negocios internacionales'),
(N'027',N'Seguros',N'Evaluación y gestión de seguros'),
(N'028',N'Auditoría',N'Auditoría interna y externa'),
(N'029',N'Gestión de Proyectos',N'Dirección, planificación y control de proyectos'),
(N'030',N'Investigación y Desarrollo',N'Innovación y desarrollo de productos'),
(N'031',N'Textil',N'Procesos textiles, confección y producción'),
(N'032',N'Diseño',N'Diseño industrial, gráfico y de productos'),
(N'033',N'Comercial Internacional',N'Expansión y negociación internacional'),
(N'034',N'Riesgos',N'Identificación y gestión de riesgos'),
(N'035',N'Gobierno Corporativo',N'Gobierno, cumplimiento y control empresarial')
IF NOT EXISTS (SELECT 1 FROM ESTANDAR.GRUPOS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g)
	THROW 50994, 'No existe el grupo de producto 00007 (SERVICIOS).', 1;
-- familia ASESORIA (alias ASE)
SELECT @fc = COD_FAMILIA_PRODUCTO FROM ESTANDAR.FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO_ALIAS = 'ASE'
IF @fc IS NULL
BEGIN
	SELECT @fc = RIGHT('00000' + CONVERT(VARCHAR(5), ISNULL(MAX(CONVERT(INT, COD_FAMILIA_PRODUCTO)), 0) + 1), 5) FROM ESTANDAR.FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g
	INSERT @e EXEC dbo.PROC_ESTANDAR_FAMILIAS_PRODUCTO_INSERT @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @DES_FAMILIA_PRODUCTO='ASESORIA', @FLG_BIEN=0, @COD_CUBSO=NULL, @COD_FAMILIA_PRODUCTO_ALIAS='ASE',
		@COD_TIPO_PRODUCTO='SRV', @COD_PARTIDA_ARANCELARIA=NULL, @COD_TIPO_VALOR_CALCULO='BSIMP', @COD_UNIDAD_MEDIDA='ZZ', @COD_UNIDAD_MEDIDA_SECUNDARIA=NULL, @COD_TIPO_ESTADO=20, @COD_ESTADO=1,
		@COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
	PRINT '0) familia ASESORIA creada: ' + @fc
END
DECLARE @n INT, @alias NVARCHAR(6), @tipo NVARCHAR(100), @des NVARCHAR(250), @nsub INT = 0, @nprod INT = 0, @mal INT = 0
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT N, ALIAS, TIPO, DES FROM @lista ORDER BY N
OPEN cur FETCH NEXT FROM cur INTO @n, @alias, @tipo, @des
WHILE @@FETCH_STATUS = 0
BEGIN
	BEGIN TRY
		-- subfamilia
		SET @sc = NULL
		SELECT @sc = COD_SUB_FAMILIA_PRODUCTO FROM ESTANDAR.SUB_FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO = @fc AND COD_SUB_FAMILIA_PRODUCTO_ALIAS = @alias
		IF @sc IS NULL
		BEGIN
			SELECT @sc = RIGHT('00000' + CONVERT(VARCHAR(5), ISNULL(MAX(CONVERT(INT, COD_SUB_FAMILIA_PRODUCTO)), 0) + 1), 5) FROM ESTANDAR.SUB_FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO = @fc
			DELETE @e
			INSERT @e EXEC dbo.PROC_ESTANDAR_SUB_FAMILIAS_PRODUCTO_INSERT @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @COD_SUB_FAMILIA_PRODUCTO=@sc, @DES_SUB_FAMILIA_PRODUCTO=@tipo, @COD_CUBSO=NULL,
				@COD_SUB_FAMILIA_PRODUCTO_ALIAS=@alias, @COD_TIPO_PRODUCTO='SRV', @COD_TIPO_LECTURA=NULL, @COD_PARTIDA_ARANCELARIA=NULL, @COD_TIPO_VALOR_CALCULO='BSIMP', @COD_UNIDAD_MEDIDA='ZZ',
				@COD_UNIDAD_MEDIDA_SECUNDARIA=NULL, @COD_UNIDAD_MEDIDA_DESPACHO_ALMACEN='ZZ', @COD_TIPO_ESTADO=21, @COD_ESTADO=1, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
			SET @nsub += 1
		END
		-- producto (descripcion = la de la lista)
		IF NOT EXISTS (SELECT 1 FROM ESTANDAR.PRODUCTOS WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO = @fc AND COD_SUB_FAMILIA_PRODUCTO = @sc AND DES_PRODUCTO = @des)
		BEGIN
			DELETE @e
			INSERT @e EXEC dbo.PROC_ESTANDAR_PRODUCTOS_INSERT @COD_PRODUCTO='000000000000000000000000', @DES_PRODUCTO=@des, @DES_DETALLADA=NULL, @COD_ENTIDAD_PROPIETARIA=NULL, @COD_DISENO=NULL, @NUM_VERSION=NULL,
				@COD_UNIDAD_MEDIDA='ZZ', @COD_UNIDAD_MEDIDA_SECUNDARIA=NULL, @COD_UNIDAD_MEDIDA_DESPACHO_ALMACEN='ZZ', @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @COD_SUB_FAMILIA_PRODUCTO=@sc,
				@COD_PARTIDA_ARANCELARIA=NULL, @COD_TIPO_VALOR_CALCULO='BSIMP', @COD_TIPO_PRODUCTO='SRV', @COD_CUBSO=NULL, @FLG_INDIVISIBLE=0, @COD_TIPO_ESTADO=7, @COD_ESTADO=1,
				@COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
			SELECT @cp = m FROM @e
			-- el sistema puede rearmar la descripcion con familia/subfamilia: se deja SOLO la de la lista
			UPDATE ESTANDAR.PRODUCTOS SET DES_PRODUCTO = @des WHERE COD_PRODUCTO = @cp
			SET @nprod += 1
		END
	END TRY
	BEGIN CATCH
		SET @mal += 1
		PRINT '   ERROR en la fila ' + CONVERT(VARCHAR(10), @n) + ' (' + @tipo + '): ' + ERROR_MESSAGE()
	END CATCH
	FETCH NEXT FROM cur INTO @n, @alias, @tipo, @des
END
CLOSE cur DEALLOCATE cur
SET @msg = 'Subfamilias creadas: ' + CONVERT(VARCHAR(10), @nsub) + ' | productos creados: ' + CONVERT(VARCHAR(10), @nprod) + ' | con error: ' + CONVERT(VARCHAR(10), @mal)
PRINT @msg
SELECT S.COD_SUB_FAMILIA_PRODUCTO_ALIAS AS ALIAS, S.DES_SUB_FAMILIA_PRODUCTO AS SUBFAMILIA, P.COD_PRODUCTO, P.DES_PRODUCTO
FROM ESTANDAR.PRODUCTOS P INNER JOIN ESTANDAR.SUB_FAMILIAS_PRODUCTO S ON S.COD_GRUPO_PRODUCTO = P.COD_GRUPO_PRODUCTO AND S.COD_FAMILIA_PRODUCTO = P.COD_FAMILIA_PRODUCTO AND S.COD_SUB_FAMILIA_PRODUCTO = P.COD_SUB_FAMILIA_PRODUCTO
WHERE P.COD_GRUPO_PRODUCTO = @g AND P.COD_FAMILIA_PRODUCTO = @fc ORDER BY P.COD_PRODUCTO
