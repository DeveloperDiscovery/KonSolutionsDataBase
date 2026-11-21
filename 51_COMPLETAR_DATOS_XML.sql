-- ============================================================================ 51. COMPLETAR DATOS DE LOS XML RECIBIDOS: PROVEEDORES, LOTES Y PRODUCTOS
-- Para comprobantes (FINANZAS.CPE_RECIBIDOS) y guias (LOGISTICA.GRE_RECIBIDAS) pendientes. Un solo procedimiento, PROC_XML_RECIBIDOS_COMPLETAR_DATOS, hace tres cosas:
--   1. PROVEEDORES: si el RUC del emisor (comprobante), del remitente o del transportista (guia) no esta en ESTANDAR.ENTIDADES, lo registra con los datos del XML (tipo de documento RUC,
--      persona juridica si el RUC empieza con 20 y natural si no) y le agrega el tipo de entidad PRV (tambien a los que ya existian sin ese tipo).
--   2. PRODUCTOS: las lineas sin producto de la empresa se asocian por el codigo del proveedor (o el codigo de barras) con COMERCIAL.ENTIDADES_PRODUCTOS (origen EQU).
--      El vinculo nuevo se anota al generar el registro o el movimiento (ahora siempre: ya no depende de la casilla "recordar equivalencias").
--   3. LOTES: el lote de la linea es el que trae el XML en su etiqueta de lote; si esa etiqueta no existe o esta vacia, el primero que diga "Lote: ..." en la descripcion
--      ("Lote Mezcla: ..." no cuenta). Se guarda en NUM_LOTE (lote del proveedor), se registra en LOGISTICA.LOTES_CONTROL (entidad + lote del proveedor, si falta) y la linea guarda
--      el lote interno en NUM_LOTE_CONTROL; el producto de la linea queda anotado en LOGISTICA.LOTES_CONTROL_DETALLE.
-- Se ejecuta con el boton "Completar datos" de las bandejas, al cargar un XML nuevo y al generar el registro de compras o el movimiento de almacen.
-- Los lotes nuevos se crean con PROC_LOGISTICA_LOTES_CONTROL_INSERT (que devuelve su resultado con INSERT EXEC): si quien llama a este procedimiento ya usa INSERT EXEC, esos lotes no se crean (se cuentan en NUM_LOTES_NO_REGISTRADOS) y se crean la proxima vez.
-- Se puede correr mas de una vez: no repite nada. Corre despues del 41, 42, 48, 49 y 50.
SET NOCOUNT ON
GO
IF COL_LENGTH(N'FINANZAS.CPE_RECIBIDOS_DETALLE', N'NUM_LOTE_CONTROL') IS NULL ALTER TABLE FINANZAS.CPE_RECIBIDOS_DETALLE ADD NUM_LOTE_CONTROL NUM_LOTE_CONTROL NULL
GO
IF COL_LENGTH(N'LOGISTICA.GRE_RECIBIDAS_DETALLE', N'NUM_LOTE_CONTROL') IS NULL ALTER TABLE LOGISTICA.GRE_RECIBIDAS_DETALLE ADD NUM_LOTE_CONTROL NUM_LOTE_CONTROL NULL
GO
-- el resultado de SUNAT cabe completo: el codigo (0001...) y su mensaje (antes eran de 3 y 300 caracteres)
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'FINANZAS.CPE_RECIBIDOS') AND name = N'COD_ESTADO_SUNAT' AND max_length < 12) ALTER TABLE FINANZAS.CPE_RECIBIDOS ALTER COLUMN COD_ESTADO_SUNAT NVARCHAR(6) NULL
GO
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'FINANZAS.CPE_RECIBIDOS') AND name = N'DES_ESTADO_SUNAT' AND max_length < 1200) ALTER TABLE FINANZAS.CPE_RECIBIDOS ALTER COLUMN DES_ESTADO_SUNAT NVARCHAR(600) NULL
GO
-- el primer "Lote: valor" de una descripcion; "Lote Mezcla: ..." y palabras que terminan en lote no cuentan. El valor termina en un espacio, coma, punto y coma o parentesis.
CREATE OR ALTER FUNCTION dbo.FNCN_XML_RECIBIDOS_LOTE_DESCRIPCION (@DES NVARCHAR(1000))
RETURNS NVARCHAR(60)
AS
BEGIN
	DECLARE	@POS INT = 1, @LONG INT = LEN(@DES), @J INT, @K INT, @C NCHAR(1), @RES NVARCHAR(60) = NULL
	WHILE	@RES IS NULL AND @POS > 0 AND @POS <= @LONG
			BEGIN
			SET		@POS = CHARINDEX(N'lote', @DES COLLATE Latin1_General_CI_AI, @POS)
			IF		@POS = 0 BREAK
			SET		@J = @POS + 4
			IF		@POS > 1 AND SUBSTRING(@DES, @POS - 1, 1) LIKE N'[A-Za-z]'
					SET @J = 0
			IF		@J > 0
					BEGIN
					WHILE @J <= @LONG AND SUBSTRING(@DES, @J, 1) = N' ' SET @J = @J + 1
					IF	@J <= @LONG AND SUBSTRING(@DES, @J, 1) = N':'
						BEGIN
						SET	@J = @J + 1
						WHILE @J <= @LONG AND SUBSTRING(@DES, @J, 1) = N' ' SET @J = @J + 1
						SET	@K = @J
						WHILE @K <= @LONG AND SUBSTRING(@DES, @K, 1) NOT IN (N' ', N',', N';', N'(', N')', NCHAR(9), NCHAR(10), NCHAR(13)) SET @K = @K + 1
						IF	@K > @J SET @RES = LEFT(SUBSTRING(@DES, @J, @K - @J), 60)
					END
			END
			SET		@POS = @POS + 4
	END
	RETURN	@RES
END
GO
CREATE OR ALTER PROCEDURE dbo.PROC_XML_RECIBIDOS_COMPLETAR_DATOS
(
	@COD_CLASE		CHAR(3)			= NULL,		-- CPE, GRE; sin valor, las dos
	@NUM_DOCUMENTO	NUMERIC(15, 0)	= NULL,		-- solo ese documento; sin valor, todos los pendientes
	@COD_USUARIO	COD_USUARIO		= NULL,
	@COD_ESTACION	COD_ESTACION	= NULL,
	@FLG_RESULTADO	BIT				= 1,		-- 0: no devuelve el resumen como resultado (cuando lo llama otro procedimiento); las cantidades salen siempre por los parametros OUTPUT
	@NUM_DOCUMENTOS				INT = NULL OUTPUT,
	@NUM_PROVEEDORES_NUEVOS		INT = NULL OUTPUT,
	@NUM_PROVEEDORES_CON_PRV	INT = NULL OUTPUT,
	@NUM_LINEAS_PRODUCTO		INT = NULL OUTPUT,
	@NUM_LOTES_NUEVOS			INT = NULL OUTPUT,
	@NUM_LINEAS_CON_LOTE		INT = NULL OUTPUT,
	@NUM_LOTES_NO_REGISTRADOS	INT = NULL OUTPUT
)
AS
SET NOCOUNT ON
SET XACT_ABORT OFF
BEGIN
	DECLARE	@USU COD_USUARIO = ISNULL(@COD_USUARIO, N'SISTEMA'), @EST COD_ESTACION = ISNULL(@COD_ESTACION, N'SERVICIO'), @AHORA DATETIME = GETDATE()
	DECLARE	@N_DOC INT = 0, @N_PROV INT = 0, @N_PRV INT = 0, @N_PROD INT = 0, @N_LOTES INT = 0, @N_LINEAS_LOTE INT = 0, @N_LOTES_OMITIDOS INT = 0

	-- los documentos pendientes de trabajo
	DECLARE	@D TABLE (CLASE CHAR(3), NUM NUMERIC(15, 0), RUC NVARCHAR(40), NOMBRE NVARCHAR(300), RUC_T NVARCHAR(40), NOMBRE_T NVARCHAR(300), FEC DATE, COD_ENTIDAD COD_ENTIDAD NULL, PRIMARY KEY (CLASE, NUM))
	IF		@COD_CLASE IS NULL OR @COD_CLASE = 'CPE'
			INSERT	@D (CLASE, NUM, RUC, NOMBRE, FEC)
			SELECT	'CPE', C.NUM_CPE, NULLIF(LTRIM(RTRIM(C.NUM_RUC_EMISOR)), N''), NULLIF(LTRIM(RTRIM(C.DES_RAZON_SOCIAL_EMISOR)), N''), C.FEC_EMISION
			FROM	FINANZAS.CPE_RECIBIDOS C
			WHERE	C.COD_TIPO_ESTADO = dbo.FNC_CPE_RECIBIDO_TIPO_ESTADO() AND C.COD_ESTADO = dbo.FNC_XML_RECIBIDOS_ESTADO(dbo.FNC_CPE_RECIBIDO_TIPO_ESTADO(), N'PEN')
			AND		(@NUM_DOCUMENTO IS NULL OR C.NUM_CPE = @NUM_DOCUMENTO)
	IF		@COD_CLASE IS NULL OR @COD_CLASE = 'GRE'
			INSERT	@D (CLASE, NUM, RUC, NOMBRE, RUC_T, NOMBRE_T, FEC)
			SELECT	'GRE', G.NUM_GRE, NULLIF(LTRIM(RTRIM(ISNULL(G.NUM_RUC_REMITENTE, G.NUM_RUC_EMISOR))), N''), NULLIF(LTRIM(RTRIM(G.DES_REMITENTE)), N''),
					NULLIF(LTRIM(RTRIM(G.NUM_RUC_TRANSPORTISTA)), N''), NULLIF(LTRIM(RTRIM(G.DES_TRANSPORTISTA)), N''), G.FEC_EMISION
			FROM	LOGISTICA.GRE_RECIBIDAS G
			WHERE	G.COD_TIPO_ESTADO = dbo.FNC_GRE_RECIBIDA_TIPO_ESTADO() AND G.COD_ESTADO = dbo.FNC_XML_RECIBIDOS_ESTADO(dbo.FNC_GRE_RECIBIDA_TIPO_ESTADO(), N'PEN')
			AND		(@NUM_DOCUMENTO IS NULL OR G.NUM_GRE = @NUM_DOCUMENTO)
	SET		@N_DOC = (SELECT COUNT(*) FROM @D)

	-- 1. PROVEEDORES -----------------------------------------------------------------------------------------------------------------
	DECLARE	@P TABLE (RUC NVARCHAR(40) PRIMARY KEY, NOMBRE NVARCHAR(300))
	INSERT	@P (RUC, NOMBRE)
	SELECT	X.RUC, MAX(X.NOMBRE) FROM (SELECT RUC, NOMBRE FROM @D UNION ALL SELECT RUC_T, NOMBRE_T FROM @D) X
	WHERE	X.RUC IS NOT NULL AND LEN(X.RUC) = 11 AND X.RUC NOT LIKE N'%[^0-9]%'
	GROUP BY X.RUC
	DECLARE	@TIPO_DOC COD_TIPO_DOCUMENTO_IDENTIDAD = (SELECT TOP 1 COD_TIPO_DOCUMENTO_IDENTIDAD FROM ESTANDAR.TIPOS_DOCUMENTO_IDENTIDAD WHERE COD_TIPO_DOCUMENTO_IDENTIDAD_SUNAT = N'6' ORDER BY COD_TIPO_DOCUMENTO_IDENTIDAD)
	DECLARE	@PERS_J COD_TIPO_PERSONA = (SELECT TOP 1 COD_TIPO_PERSONA FROM ESTANDAR.TIPOS_PERSONAS WHERE DES_TIPO_PERSONA LIKE N'Jur%' ORDER BY COD_TIPO_PERSONA)
	DECLARE	@PERS_N COD_TIPO_PERSONA = (SELECT TOP 1 COD_TIPO_PERSONA FROM ESTANDAR.TIPOS_PERSONAS WHERE DES_TIPO_PERSONA LIKE N'Nat%' ORDER BY COD_TIPO_PERSONA)
	DECLARE	@TE_ENT COD_TIPO_ESTADO = (SELECT COD_TIPO_ESTADO FROM ESTANDAR.TABLAS_TIPOS_ESTADO WHERE DES_TABLA = N'ESTANDAR.ENTIDADES')
	DECLARE	@E_ENT COD_ESTADO = (SELECT TOP 1 COD_ESTADO FROM ESTANDAR.ESTADOS WHERE COD_TIPO_ESTADO = @TE_ENT ORDER BY FLG_DEFAULT DESC, COD_ESTADO)
	BEGIN TRY
		INSERT	ESTANDAR.ENTIDADES (COD_TIPO_PERSONA, DES_NOMBRE_COMPLETO, COD_TIPO_DOCUMENTO_IDENTIDAD, NUM_DOCUMENTO_IDENTIDAD, FLG_DOMICILIADO, COD_TIPO_ESTADO, COD_ESTADO,
				COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO, FEC_REGISTRO, COD_USUARIO_ACTUALIZACION, COD_ESTACION_ACTUALIZACION, FEC_ACTUALIZACION)
		SELECT	CASE WHEN P.RUC LIKE N'20%' THEN @PERS_J ELSE @PERS_N END, ISNULL(P.NOMBRE, P.RUC), @TIPO_DOC, P.RUC, 1, CASE WHEN @E_ENT IS NULL THEN NULL ELSE @TE_ENT END, @E_ENT,
				@USU, @EST, @AHORA, @USU, @EST, @AHORA
		FROM	@P P
		WHERE	NOT EXISTS (SELECT 1 FROM ESTANDAR.ENTIDADES E WHERE E.NUM_DOCUMENTO_IDENTIDAD = P.RUC)
		SET		@N_PROV = @@ROWCOUNT
		-- el tipo de entidad PRV, tambien para el que ya existia sin ese tipo (si el tipo esta configurado)
		IF		EXISTS (SELECT 1 FROM ESTANDAR.TIPOS_ENTIDADES WHERE COD_TIPO_ENTIDAD = N'PRV')
				BEGIN
				INSERT	ESTANDAR.ENTIDADES_TIPOS_ENTIDADES (COD_ENTIDAD, COD_TIPO_ENTIDAD, COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO, FEC_REGISTRO)
				SELECT	E.COD_ENTIDAD, N'PRV', @USU, @EST, @AHORA
				FROM	@P P
				CROSS APPLY (SELECT TOP 1 X.COD_ENTIDAD FROM ESTANDAR.ENTIDADES X WHERE X.NUM_DOCUMENTO_IDENTIDAD = P.RUC ORDER BY X.COD_ENTIDAD) E
				WHERE	NOT EXISTS (SELECT 1 FROM ESTANDAR.ENTIDADES_TIPOS_ENTIDADES T WHERE T.COD_ENTIDAD = E.COD_ENTIDAD AND T.COD_TIPO_ENTIDAD = N'PRV')
				SET		@N_PRV = @@ROWCOUNT
		END
	END TRY
	BEGIN CATCH
		-- un proveedor que no se pudo registrar no detiene el resto: el documento queda como estaba y el error se ve al generarlo
		SET	@N_PROV = @N_PROV
	END CATCH
	UPDATE	D SET COD_ENTIDAD = E.COD_ENTIDAD
	FROM	@D D CROSS APPLY (SELECT TOP 1 X.COD_ENTIDAD FROM ESTANDAR.ENTIDADES X WHERE X.NUM_DOCUMENTO_IDENTIDAD = D.RUC ORDER BY X.COD_ENTIDAD) E

	-- 2. PRODUCTOS: por el codigo del proveedor o el codigo de barras, con lo que el proveedor ya tiene anotado ---------------------------------
	UPDATE	L
	SET		COD_PRODUCTO = F.COD_PRODUCTO, COD_ORIGEN_ASIGNACION = 'EQU'
	FROM	FINANZAS.CPE_RECIBIDOS_DETALLE L
	JOIN	@D D ON D.CLASE = 'CPE' AND D.NUM = L.NUM_CPE AND D.COD_ENTIDAD IS NOT NULL
	CROSS APPLY (SELECT TOP 1 E.COD_PRODUCTO FROM COMERCIAL.ENTIDADES_PRODUCTOS E
				 WHERE E.COD_ENTIDAD = D.COD_ENTIDAD AND (E.COD_PRODUCTO_ENTIDAD = L.COD_PRODUCTO_VENDEDOR OR E.COD_PRODUCTO_ENTIDAD = L.COD_GTIN)
				 ORDER BY CASE WHEN E.COD_PRODUCTO_ENTIDAD = L.COD_PRODUCTO_VENDEDOR THEN 0 ELSE 1 END, E.COD_PRODUCTO) F
	WHERE	L.COD_PRODUCTO IS NULL
	SET		@N_PROD = @@ROWCOUNT
	UPDATE	L
	SET		COD_PRODUCTO = F.COD_PRODUCTO, COD_ORIGEN_ASIGNACION = 'EQU'
	FROM	LOGISTICA.GRE_RECIBIDAS_DETALLE L
	JOIN	@D D ON D.CLASE = 'GRE' AND D.NUM = L.NUM_GRE AND D.COD_ENTIDAD IS NOT NULL
	CROSS APPLY (SELECT TOP 1 E.COD_PRODUCTO FROM COMERCIAL.ENTIDADES_PRODUCTOS E
				 WHERE E.COD_ENTIDAD = D.COD_ENTIDAD AND (E.COD_PRODUCTO_ENTIDAD = L.COD_PRODUCTO_VENDEDOR OR E.COD_PRODUCTO_ENTIDAD = L.COD_GTIN)
				 ORDER BY CASE WHEN E.COD_PRODUCTO_ENTIDAD = L.COD_PRODUCTO_VENDEDOR THEN 0 ELSE 1 END, E.COD_PRODUCTO) F
	WHERE	L.COD_PRODUCTO IS NULL
	SET		@N_PROD = @N_PROD + @@ROWCOUNT

	-- 3. LOTES -------------------------------------------------------------------------------------------------------------------------
	-- el lote del proveedor de cada linea: la etiqueta del XML; si no existe o esta vacia, el primer "Lote: ..." de la descripcion
	UPDATE	L SET NUM_LOTE = ISNULL(NULLIF(LTRIM(RTRIM(L.NUM_LOTE)), N''), dbo.FNCN_XML_RECIBIDOS_LOTE_DESCRIPCION(L.DES_PRODUCTO))
	FROM	FINANZAS.CPE_RECIBIDOS_DETALLE L JOIN @D D ON D.CLASE = 'CPE' AND D.NUM = L.NUM_CPE
	WHERE	NULLIF(LTRIM(RTRIM(L.NUM_LOTE)), N'') IS NULL AND dbo.FNCN_XML_RECIBIDOS_LOTE_DESCRIPCION(L.DES_PRODUCTO) IS NOT NULL
	UPDATE	L SET NUM_LOTE = ISNULL(NULLIF(LTRIM(RTRIM(L.NUM_LOTE)), N''), dbo.FNCN_XML_RECIBIDOS_LOTE_DESCRIPCION(L.DES_PRODUCTO))
	FROM	LOGISTICA.GRE_RECIBIDAS_DETALLE L JOIN @D D ON D.CLASE = 'GRE' AND D.NUM = L.NUM_GRE
	WHERE	NULLIF(LTRIM(RTRIM(L.NUM_LOTE)), N'') IS NULL AND dbo.FNCN_XML_RECIBIDOS_LOTE_DESCRIPCION(L.DES_PRODUCTO) IS NOT NULL

	DECLARE	@LOTES TABLE (COD_ENTIDAD COD_ENTIDAD, LOTE NVARCHAR(60), FEC DATE, VENCE DATE, NUM_LOTE_CONTROL NUM_LOTE_CONTROL NULL, PRIMARY KEY (COD_ENTIDAD, LOTE))
	INSERT	@LOTES (COD_ENTIDAD, LOTE, FEC, VENCE)
	SELECT	X.COD_ENTIDAD, X.LOTE, MIN(X.FEC), MIN(X.VENCE)
	FROM	(SELECT D.COD_ENTIDAD, LOTE = LTRIM(RTRIM(L.NUM_LOTE)), FEC = D.FEC, VENCE = L.FEC_VENCIMIENTO_LOTE FROM @D D JOIN FINANZAS.CPE_RECIBIDOS_DETALLE L ON D.CLASE = 'CPE' AND L.NUM_CPE = D.NUM
			 UNION ALL
			 SELECT D.COD_ENTIDAD, LTRIM(RTRIM(L.NUM_LOTE)), D.FEC, L.FEC_VENCIMIENTO_LOTE FROM @D D JOIN LOGISTICA.GRE_RECIBIDAS_DETALLE L ON D.CLASE = 'GRE' AND L.NUM_GRE = D.NUM) X
	WHERE	X.COD_ENTIDAD IS NOT NULL AND NULLIF(X.LOTE, N'') IS NOT NULL
	GROUP BY X.COD_ENTIDAD, X.LOTE
	-- los que ya estan registrados (de ese proveedor y con ese numero de lote del proveedor)
	UPDATE	T SET NUM_LOTE_CONTROL = (SELECT TOP 1 LC.NUM_LOTE_CONTROL FROM LOGISTICA.LOTES_CONTROL LC WHERE LC.COD_ENTIDAD = T.COD_ENTIDAD AND LC.NUM_LOTE_CONTROL_ENTIDAD = T.LOTE ORDER BY LC.NUM_LOTE_CONTROL)
	FROM	@LOTES T
	-- los que faltan, con el procedimiento estandar de lotes de control (genera el numero interno)
	DECLARE	@TL COD_TIPO_LOTE_CONTROL = (SELECT TOP 1 COD_TIPO_LOTE_CONTROL FROM LOGISTICA.TIPOS_LOTE_CONTROL ORDER BY CASE WHEN FLG_INTERNO = 0 THEN 0 ELSE 1 END, CASE WHEN FLG_LOCAL = 1 THEN 0 ELSE 1 END, COD_TIPO_LOTE_CONTROL)
	DECLARE	@TE_LOTE COD_TIPO_ESTADO = (SELECT COD_TIPO_ESTADO FROM ESTANDAR.TABLAS_TIPOS_ESTADO WHERE DES_TABLA = N'LOGISTICA.LOTES_CONTROL')
	DECLARE	@E_LOTE COD_ESTADO = (SELECT TOP 1 COD_ESTADO FROM ESTANDAR.ESTADOS WHERE COD_TIPO_ESTADO = @TE_LOTE ORDER BY FLG_DEFAULT DESC, COD_ESTADO)
	DECLARE	@C_ENT COD_ENTIDAD, @C_LOTE NVARCHAR(60), @C_FEC DATE, @C_VENCE DATE, @C_DES NVARCHAR(100), @C_NUM NUM_LOTE_CONTROL
	DECLARE	@R TABLE (NUM_LOTE_CONTROL NUM_LOTE_CONTROL NULL)
	DECLARE	CL CURSOR LOCAL FAST_FORWARD FOR SELECT COD_ENTIDAD, LOTE, FEC, VENCE FROM @LOTES WHERE NUM_LOTE_CONTROL IS NULL
	OPEN	CL
	FETCH NEXT FROM CL INTO @C_ENT, @C_LOTE, @C_FEC, @C_VENCE
	WHILE	@@FETCH_STATUS = 0
			BEGIN
			IF		@TL IS NULL
					SET @N_LOTES_OMITIDOS = @N_LOTES_OMITIDOS + 1
			ELSE
					BEGIN TRY
					DELETE	@R
					SET		@C_DES = LEFT(N'Lote ' + @C_LOTE, 100)
					INSERT	@R EXEC dbo.PROC_LOGISTICA_LOTES_CONTROL_INSERT @NUM_LOTE_CONTROL = N'', @DES_LOTE_CONTROL = @C_DES, @FEC_LOTE_CONTROL = @C_FEC, @COD_TIPO_LOTE_CONTROL = @TL, @COD_ENTIDAD = @C_ENT,
							@NUM_LOTE_CONTROL_ENTIDAD = @C_LOTE, @VAL_TOTAL = NULL, @FEC_VENCIMIENTO = @C_VENCE, @COD_TIPO_ESTADO = @TE_LOTE, @COD_ESTADO = @E_LOTE, @COD_USUARIO_REGISTRO = @USU, @COD_ESTACION_REGISTRO = @EST
					SET		@C_NUM = (SELECT TOP 1 NUM_LOTE_CONTROL FROM @R)
					UPDATE	@LOTES SET NUM_LOTE_CONTROL = @C_NUM WHERE COD_ENTIDAD = @C_ENT AND LOTE = @C_LOTE
					IF		@C_NUM IS NOT NULL SET @N_LOTES = @N_LOTES + 1
			END TRY
			BEGIN CATCH
					SET		@N_LOTES_OMITIDOS = @N_LOTES_OMITIDOS + 1
			END CATCH
			FETCH NEXT FROM CL INTO @C_ENT, @C_LOTE, @C_FEC, @C_VENCE
	END
	CLOSE	CL
	DEALLOCATE CL
	-- el lote interno en cada linea
	UPDATE	L SET NUM_LOTE_CONTROL = T.NUM_LOTE_CONTROL
	FROM	FINANZAS.CPE_RECIBIDOS_DETALLE L JOIN @D D ON D.CLASE = 'CPE' AND D.NUM = L.NUM_CPE
	JOIN	@LOTES T ON T.COD_ENTIDAD = D.COD_ENTIDAD AND T.LOTE = LTRIM(RTRIM(L.NUM_LOTE)) AND T.NUM_LOTE_CONTROL IS NOT NULL
	WHERE	ISNULL(L.NUM_LOTE_CONTROL, N'') <> T.NUM_LOTE_CONTROL
	SET		@N_LINEAS_LOTE = @@ROWCOUNT
	UPDATE	L SET NUM_LOTE_CONTROL = T.NUM_LOTE_CONTROL
	FROM	LOGISTICA.GRE_RECIBIDAS_DETALLE L JOIN @D D ON D.CLASE = 'GRE' AND D.NUM = L.NUM_GRE
	JOIN	@LOTES T ON T.COD_ENTIDAD = D.COD_ENTIDAD AND T.LOTE = LTRIM(RTRIM(L.NUM_LOTE)) AND T.NUM_LOTE_CONTROL IS NOT NULL
	WHERE	ISNULL(L.NUM_LOTE_CONTROL, N'') <> T.NUM_LOTE_CONTROL
	SET		@N_LINEAS_LOTE = @N_LINEAS_LOTE + @@ROWCOUNT
	-- el producto de cada linea con lote queda anotado en el detalle del lote
	BEGIN TRY
		INSERT	LOGISTICA.LOTES_CONTROL_DETALLE (NUM_LOTE_CONTROL, COD_PRODUCTO)
		SELECT	DISTINCT L.NUM_LOTE_CONTROL, L.COD_PRODUCTO
		FROM	FINANZAS.CPE_RECIBIDOS_DETALLE L JOIN @D D ON D.CLASE = 'CPE' AND D.NUM = L.NUM_CPE
		WHERE	L.NUM_LOTE_CONTROL IS NOT NULL AND L.COD_PRODUCTO IS NOT NULL
		AND		NOT EXISTS (SELECT 1 FROM LOGISTICA.LOTES_CONTROL_DETALLE X WHERE X.NUM_LOTE_CONTROL = L.NUM_LOTE_CONTROL AND X.COD_PRODUCTO = L.COD_PRODUCTO)
		INSERT	LOGISTICA.LOTES_CONTROL_DETALLE (NUM_LOTE_CONTROL, COD_PRODUCTO)
		SELECT	DISTINCT L.NUM_LOTE_CONTROL, L.COD_PRODUCTO
		FROM	LOGISTICA.GRE_RECIBIDAS_DETALLE L JOIN @D D ON D.CLASE = 'GRE' AND D.NUM = L.NUM_GRE
		WHERE	L.NUM_LOTE_CONTROL IS NOT NULL AND L.COD_PRODUCTO IS NOT NULL
		AND		NOT EXISTS (SELECT 1 FROM LOGISTICA.LOTES_CONTROL_DETALLE X WHERE X.NUM_LOTE_CONTROL = L.NUM_LOTE_CONTROL AND X.COD_PRODUCTO = L.COD_PRODUCTO)
	END TRY
	BEGIN CATCH
		SET	@N_LOTES = @N_LOTES
	END CATCH

	SELECT	@NUM_DOCUMENTOS = @N_DOC, @NUM_PROVEEDORES_NUEVOS = @N_PROV, @NUM_PROVEEDORES_CON_PRV = @N_PRV, @NUM_LINEAS_PRODUCTO = @N_PROD, @NUM_LOTES_NUEVOS = @N_LOTES,
			@NUM_LINEAS_CON_LOTE = @N_LINEAS_LOTE, @NUM_LOTES_NO_REGISTRADOS = @N_LOTES_OMITIDOS
	IF		@FLG_RESULTADO = 1
			SELECT	NUM_DOCUMENTOS = @N_DOC, NUM_PROVEEDORES_NUEVOS = @N_PROV, NUM_PROVEEDORES_CON_TIPO_PRV = @N_PRV, NUM_LINEAS_PRODUCTO_ASIGNADO = @N_PROD,
					NUM_LOTES_NUEVOS = @N_LOTES, NUM_LINEAS_CON_LOTE = @N_LINEAS_LOTE, NUM_LOTES_NO_REGISTRADOS = @N_LOTES_OMITIDOS
END
GO
-- los procedimientos de carga: completan los datos del documento nuevo
GO
-- ============================================================================ 4b. COMPROBANTES RECIBIDOS: leer el XML (UBL 2.1 de SUNAT) y guardarlo
-- Factura (01), boleta (03), nota de credito (07) y nota de debito (08). Un XML que ya se cargo (mismo texto, o el mismo documento del mismo emisor) no es un error: devuelve el que ya existe con @FLG_NUEVO = 0.
-- Errores propios: 50700 a 50719.
CREATE OR ALTER PROCEDURE dbo.PROC_FINANZAS_CPE_RECIBIDOS_CARGAR
(
	@DES_XML				NVARCHAR(MAX),
	@DES_NOMBRE_ARCHIVO		NVARCHAR(260)	= NULL,
	@COD_USUARIO_REGISTRO	COD_USUARIO		= NULL,
	@COD_ESTACION_REGISTRO	COD_ESTACION	= NULL,
	@NUM_CPE				NUMERIC(15, 0)	= NULL OUTPUT,
	@FLG_NUEVO				BIT				= NULL OUTPUT
)
AS
SET NOCOUNT ON
SET XACT_ABORT ON
BEGIN
	DECLARE	@X					XML,
			@RAIZ				NVARCHAR(30),
			@HASH				CHAR(64),
			@ID					NVARCHAR(60),
			@SERIE				NVARCHAR(10),
			@CORRELATIVO		NVARCHAR(20),
			@TIPO				CHAR(2),
			@TIPO_OPERACION_SUNAT	NVARCHAR(10),
			@FEC_EMISION		DATE,
			@RUC_EMISOR			NVARCHAR(20),
			@DOC_RECEPTOR		NVARCHAR(20),
			@RUC_EMPRESA		NVARCHAR(20),
			@VAL_TOTAL			NUMERIC(18, 2),
			@RAIZ_TOTALES		NVARCHAR(30),
			@COD_ENTIDAD		COD_ENTIDAD,
			@DES_E				NVARCHAR(300)

	SELECT	@FLG_NUEVO = 0, @NUM_CPE = NULL
	IF		NULLIF(LTRIM(RTRIM(@DES_XML)), N'') IS NULL
			BEGIN
			;THROW	50700, N'El XML esta vacio.', 1;
	END
	SET		@X = dbo.FNCN_XML_RECIBIDOS_XML(@DES_XML)
	IF		@X IS NULL
			BEGIN
			;THROW	50701, N'El archivo no es un XML valido.', 1;
	END
	SET		@RAIZ = @X.value('local-name(/*[1])', 'NVARCHAR(30)')
	IF		@RAIZ NOT IN (N'Invoice', N'CreditNote', N'DebitNote')
			BEGIN
			SET	@DES_E = N'El XML no es una factura, boleta o nota de credito o debito electronica (el documento es ' + ISNULL(@RAIZ, N'desconocido') + N').';
			;THROW	50702, @DES_E, 1;
	END
	SET		@HASH = LOWER(CONVERT(CHAR(64), HASHBYTES('SHA2_256', @DES_XML), 2))
	SELECT	@NUM_CPE = NUM_CPE FROM FINANZAS.CPE_RECIBIDOS WHERE COD_HASH = @HASH
	IF		@@ROWCOUNT > 0 RETURN

	SET		@RAIZ_TOTALES = CASE @RAIZ WHEN N'DebitNote' THEN N'RequestedMonetaryTotal' ELSE N'LegalMonetaryTotal' END
	SELECT	@ID				= UPPER(LTRIM(RTRIM(@X.value('(/*[1]/*:ID)[1]', 'NVARCHAR(60)')))),
			@TIPO			= CASE @RAIZ WHEN N'CreditNote' THEN '07' WHEN N'DebitNote' THEN '08' ELSE RIGHT(N'00' + LTRIM(RTRIM(@X.value('(/*[1]/*:InvoiceTypeCode)[1]', 'NVARCHAR(10)'))), 2) END,
			@TIPO_OPERACION_SUNAT = CASE WHEN @RAIZ = N'Invoice' THEN NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:InvoiceTypeCode/@listID)[1]', 'NVARCHAR(10)'))), N'') END,
			@FEC_EMISION	= TRY_CAST(LTRIM(RTRIM(@X.value('(/*[1]/*:IssueDate)[1]', 'NVARCHAR(30)'))) AS DATE),
			@RUC_EMISOR		= LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingSupplierParty/*:Party/*:PartyIdentification/*:ID)[1]', 'NVARCHAR(20)'))),
			@DOC_RECEPTOR	= LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingCustomerParty/*:Party/*:PartyIdentification/*:ID)[1]', 'NVARCHAR(20)'))),
			@VAL_TOTAL		= TRY_CAST(@X.value('(/*[1]/*[local-name() = sql:variable("@RAIZ_TOTALES")]/*:PayableAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2))
	IF		@ID IS NULL OR @ID NOT LIKE N'%-%' OR CHARINDEX(N'-', @ID) = 1 OR CHARINDEX(N'-', @ID) = LEN(@ID)
			BEGIN
			;THROW	50703, N'El XML no trae el numero del comprobante (serie-correlativo).', 1;
	END
	SELECT	@SERIE = LEFT(@ID, CHARINDEX(N'-', @ID) - 1), @CORRELATIVO = SUBSTRING(@ID, CHARINDEX(N'-', @ID) + 1, 20)
	IF		@TIPO NOT IN ('01', '03', '07', '08')
			BEGIN
			SET	@DES_E = N'El tipo de comprobante ' + ISNULL(@TIPO, N'(vacio)') + N' no se carga: solo factura (01), boleta (03) y notas de credito (07) y debito (08).';
			;THROW	50708, @DES_E, 1;
	END
	IF		@FEC_EMISION IS NULL
			BEGIN
			;THROW	50704, N'El XML no trae una fecha de emision valida.', 1;
	END
	IF		NULLIF(@RUC_EMISOR, N'') IS NULL
			BEGIN
			;THROW	50705, N'El XML no trae el RUC del emisor.', 1;
	END
	IF		@VAL_TOTAL IS NULL
			BEGIN
			;THROW	50706, N'El XML no trae el importe total a pagar.', 1;
	END
	SELECT	TOP 1 @RUC_EMPRESA = NULLIF(LTRIM(RTRIM(NUM_DOCUMENTO_IDENTIDAD)), N'') FROM ESTANDAR.CONFIGURACION_GENERAL
	-- los que emite la propia empresa no se cargan: aqui entran solo los que le emiten a la empresa
	IF		@RUC_EMPRESA IS NOT NULL AND @RUC_EMISOR = @RUC_EMPRESA
			BEGIN
			;THROW	50709, N'El comprobante lo emitio la propia empresa: aqui solo se cargan los que le emiten los proveedores.', 1;
	END
	IF		@RUC_EMPRESA IS NOT NULL AND @DOC_RECEPTOR IS NOT NULL AND @DOC_RECEPTOR <> @RUC_EMPRESA
			BEGIN
			SET	@DES_E = N'El comprobante esta emitido a otro RUC (' + @DOC_RECEPTOR + N'): el de la empresa es ' + @RUC_EMPRESA + N'.';
			;THROW	50707, @DES_E, 1;
	END
	-- el mismo documento del mismo emisor con otro texto (por ejemplo reenviado): ya esta cargado
	SELECT	@NUM_CPE = NUM_CPE FROM FINANZAS.CPE_RECIBIDOS WHERE NUM_RUC_EMISOR = @RUC_EMISOR AND COD_TIPO_COMPROBANTE_SUNAT = @TIPO AND NUM_SERIE = @SERIE AND NUM_CORRELATIVO = @CORRELATIVO
	IF		@@ROWCOUNT > 0 RETURN

	-- los impuestos por tipo de tributo: 1000 IGV, 2000 ISC, 9995 exportacion, 9996 gratuito, 9997 exonerado, 9998 inafecto, 9999 otros, 7152 ICBPER
	DECLARE	@IMP TABLE (ESQUEMA NVARCHAR(10), VAL_BASE NUMERIC(18, 2), VAL_IMPUESTO NUMERIC(18, 2))
	INSERT	@IMP (ESQUEMA, VAL_BASE, VAL_IMPUESTO)
	SELECT	T.value('(*:TaxCategory/*:TaxScheme/*:ID)[1]', 'NVARCHAR(10)'), TRY_CAST(T.value('(*:TaxableAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)), TRY_CAST(T.value('(*:TaxAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2))
	FROM	@X.nodes('/*[1]/*:TaxTotal/*:TaxSubtotal') N(T)

	DECLARE	@CUOTAS NVARCHAR(MAX), @GUIAS NVARCHAR(MAX), @LEYENDAS NVARCHAR(MAX)
	SET		@CUOTAS = (SELECT	cuota = P.value('(*:PaymentMeansID)[1]', 'NVARCHAR(30)'), monto = TRY_CAST(P.value('(*:Amount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)), vence = P.value('(*:PaymentDueDate)[1]', 'NVARCHAR(20)')
				FROM	@X.nodes('/*[1]/*:PaymentTerms[*:ID="FormaPago" and contains((*:PaymentMeansID)[1], "Cuota")]') N(P) FOR JSON PATH)
	SET		@GUIAS = (SELECT	id = G.value('(*:ID)[1]', 'NVARCHAR(40)'), tipo = G.value('(*:DocumentTypeCode)[1]', 'NVARCHAR(5)')
				FROM	@X.nodes('/*[1]/*:DespatchDocumentReference') N(G) FOR JSON PATH)
	SELECT	@LEYENDAS = STRING_AGG(CAST(N.value('.', 'NVARCHAR(500)') AS NVARCHAR(MAX)), N' | ') FROM @X.nodes('/*[1]/*:Note') T(N)

	BEGIN TRY
		BEGIN TRANSACTION
		INSERT	FINANZAS.CPE_RECIBIDOS
				(COD_TIPO_COMPROBANTE_SUNAT, COD_TIPO_OPERACION_SUNAT, NUM_SERIE, NUM_CORRELATIVO, FEC_EMISION, HOR_EMISION, FEC_VENCIMIENTO, COD_MONEDA_SUNAT,
				 NUM_RUC_EMISOR, DES_RAZON_SOCIAL_EMISOR, DES_NOMBRE_COMERCIAL_EMISOR, DES_DIRECCION_EMISOR, COD_UBIGEO_EMISOR, COD_TIPO_DOC_RECEPTOR, NUM_DOC_RECEPTOR, DES_RECEPTOR,
				 VAL_GRAVADO, VAL_INAFECTO, VAL_EXONERADO, VAL_GRATUITO, VAL_EXPORTACION, VAL_IGV, VAL_ISC, VAL_ICBPER, VAL_OTROS_TRIBUTOS, VAL_DESCUENTO_GLOBAL, VAL_CARGOS, VAL_ANTICIPOS,
				 VAL_SUBTOTAL, VAL_TOTAL_CON_IMPUESTOS, VAL_TOTAL,
				 COD_FORMA_PAGO, DES_CUOTAS, COD_DETRACCION, TAS_DETRACCION, VAL_DETRACCION, VAL_RETENCION, VAL_PERCEPCION,
				 NUM_ORDEN_COMPRA_CITADA, DES_GUIAS_RELACIONADAS, COD_TIPO_COMPROBANTE_SUNAT_REF, NUM_COMPROBANTE_REF, COD_MOTIVO_NOTA, DES_MOTIVO_NOTA, DES_LEYENDAS,
				 DES_XML, COD_HASH, DES_DIGEST_VALUE, DES_NOMBRE_ARCHIVO, COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO)
		SELECT	@TIPO, @TIPO_OPERACION_SUNAT, @SERIE, @CORRELATIVO, @FEC_EMISION,
				TRY_CAST(LTRIM(RTRIM(@X.value('(/*[1]/*:IssueTime)[1]', 'NVARCHAR(30)'))) AS TIME(0)),
				TRY_CAST(LTRIM(RTRIM(ISNULL(@X.value('(/*[1]/*:DueDate)[1]', 'NVARCHAR(30)'), @X.value('(/*[1]/*:PaymentMeans/*:PaymentDueDate)[1]', 'NVARCHAR(30)')))) AS DATE),
				UPPER(LTRIM(RTRIM(@X.value('(/*[1]/*:DocumentCurrencyCode)[1]', 'NVARCHAR(10)')))),
				@RUC_EMISOR,
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingSupplierParty/*:Party/*:PartyLegalEntity/*:RegistrationName)[1]', 'NVARCHAR(250)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingSupplierParty/*:Party/*:PartyName/*:Name)[1]', 'NVARCHAR(250)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingSupplierParty/*:Party/*:PartyLegalEntity/*:RegistrationAddress/*:AddressLine/*:Line)[1]', 'NVARCHAR(500)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingSupplierParty/*:Party/*:PartyLegalEntity/*:RegistrationAddress/*:ID)[1]', 'NVARCHAR(10)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingCustomerParty/*:Party/*:PartyIdentification/*:ID/@schemeID)[1]', 'NVARCHAR(2)'))), N''),
				@DOC_RECEPTOR,
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:AccountingCustomerParty/*:Party/*:PartyLegalEntity/*:RegistrationName)[1]', 'NVARCHAR(250)'))), N''),
				(SELECT SUM(VAL_BASE) FROM @IMP WHERE ESQUEMA = N'1000'), (SELECT SUM(VAL_BASE) FROM @IMP WHERE ESQUEMA = N'9998'), (SELECT SUM(VAL_BASE) FROM @IMP WHERE ESQUEMA = N'9997'),
				(SELECT SUM(VAL_BASE) FROM @IMP WHERE ESQUEMA = N'9996'), (SELECT SUM(VAL_BASE) FROM @IMP WHERE ESQUEMA = N'9995'),
				(SELECT SUM(VAL_IMPUESTO) FROM @IMP WHERE ESQUEMA = N'1000'), (SELECT SUM(VAL_IMPUESTO) FROM @IMP WHERE ESQUEMA = N'2000'), (SELECT SUM(VAL_IMPUESTO) FROM @IMP WHERE ESQUEMA = N'7152'),
				(SELECT SUM(VAL_IMPUESTO) FROM @IMP WHERE ESQUEMA = N'9999'),
				TRY_CAST(@X.value('(/*[1]/*[local-name() = sql:variable("@RAIZ_TOTALES")]/*:AllowanceTotalAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				TRY_CAST(@X.value('(/*[1]/*[local-name() = sql:variable("@RAIZ_TOTALES")]/*:ChargeTotalAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				TRY_CAST(@X.value('(/*[1]/*[local-name() = sql:variable("@RAIZ_TOTALES")]/*:PrepaidAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				TRY_CAST(@X.value('(/*[1]/*[local-name() = sql:variable("@RAIZ_TOTALES")]/*:LineExtensionAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				TRY_CAST(@X.value('(/*[1]/*[local-name() = sql:variable("@RAIZ_TOTALES")]/*:TaxInclusiveAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				@VAL_TOTAL,
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:PaymentTerms[*:ID="FormaPago" and (*:PaymentMeansID="Contado" or *:PaymentMeansID="Credito")]/*:PaymentMeansID)[1]', 'NVARCHAR(10)'))), N''),
				@CUOTAS,
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:PaymentTerms[*:ID="Detraccion"]/*:PaymentMeansID)[1]', 'NVARCHAR(10)'))), N''),
				TRY_CAST(@X.value('(/*[1]/*:PaymentTerms[*:ID="Detraccion"]/*:PaymentPercent)[1]', 'NVARCHAR(40)') AS NUMERIC(8, 3)),
				TRY_CAST(@X.value('(/*[1]/*:PaymentTerms[*:ID="Detraccion"]/*:Amount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				TRY_CAST(@X.value('(/*[1]/*:PaymentTerms[*:ID="Retencion"]/*:Amount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				TRY_CAST(@X.value('(/*[1]/*:PaymentTerms[*:ID="Percepcion"]/*:Amount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:OrderReference/*:ID)[1]', 'NVARCHAR(100)'))), N''),
				@GUIAS,
				NULLIF(RIGHT(N'00' + LTRIM(RTRIM(@X.value('(/*[1]/*:BillingReference/*:InvoiceDocumentReference/*:DocumentTypeCode)[1]', 'NVARCHAR(5)'))), 2), N'00'),
				NULLIF(UPPER(LTRIM(RTRIM(ISNULL(@X.value('(/*[1]/*:BillingReference/*:InvoiceDocumentReference/*:ID)[1]', 'NVARCHAR(40)'), @X.value('(/*[1]/*:DiscrepancyResponse/*:ReferenceID)[1]', 'NVARCHAR(40)'))))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:DiscrepancyResponse/*:ResponseCode)[1]', 'NVARCHAR(4)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:DiscrepancyResponse/*:Description)[1]', 'NVARCHAR(500)'))), N''),
				@LEYENDAS,
				@DES_XML, @HASH, NULLIF(LTRIM(RTRIM(@X.value('(//*:DigestValue)[1]', 'NVARCHAR(200)'))), N''), @DES_NOMBRE_ARCHIVO, @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO
		SET		@NUM_CPE = SCOPE_IDENTITY()

		-- las lineas (InvoiceLine, CreditNoteLine o DebitNoteLine segun el documento)
		INSERT	FINANZAS.CPE_RECIBIDOS_DETALLE
				(NUM_CPE, NUM_ITEM, COD_PRODUCTO_VENDEDOR, COD_PRODUCTO_COMPRADOR, COD_PRODUCTO_SUNAT, COD_GTIN, DES_PRODUCTO, COD_UNIDAD_SUNAT, CAN_PRODUCTO, VAL_UNITARIO, PRE_UNITARIO,
				 TAS_DESCUENTO, VAL_DESCUENTO_LINEA, COD_TIPO_AFECTACION_IGV, TAS_IGV, VAL_IGV_LINEA, VAL_ISC_LINEA, VAL_ICBPER_LINEA, VAL_VENTA_LINEA, NUM_LOTE, FEC_VENCIMIENTO_LOTE)
		SELECT	@NUM_CPE, ROW_NUMBER() OVER (ORDER BY TRY_CAST(S.ID_TXT AS INT), S.ID_TXT),
				S.COD_VEN, S.COD_COMP, S.COD_SUNAT, S.GTIN, S.DES, S.UNIDAD, S.CANTIDAD, S.VAL_UNI, S.PRE_UNI, S.TAS_DESC, S.VAL_DESC, S.AFECTACION, S.TAS_IGV, S.IGV, S.ISC, S.ICBPER, S.VENTA, S.LOTE, S.VENCE_LOTE
		FROM	(SELECT	ID_TXT = L.value('(*:ID)[1]', 'NVARCHAR(20)'),
						COD_VEN = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:SellersItemIdentification/*:ID)[1]', 'NVARCHAR(60)'))), N''),
						COD_COMP = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:BuyersItemIdentification/*:ID)[1]', 'NVARCHAR(60)'))), N''),
						COD_SUNAT = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:CommodityClassification/*:ItemClassificationCode)[1]', 'NVARCHAR(20)'))), N''),
						GTIN = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:StandardItemIdentification/*:ID)[1]', 'NVARCHAR(30)'))), N''),
						DES = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:Description)[1]', 'NVARCHAR(500)'))), N''),
						UNIDAD = NULLIF(LTRIM(RTRIM(L.value('(*[local-name() = "InvoicedQuantity" or local-name() = "CreditedQuantity" or local-name() = "DebitedQuantity"]/@unitCode)[1]', 'NVARCHAR(10)'))), N''),
						CANTIDAD = TRY_CAST(L.value('(*[local-name() = "InvoicedQuantity" or local-name() = "CreditedQuantity" or local-name() = "DebitedQuantity"])[1]', 'NVARCHAR(40)') AS NUMERIC(20, 8)),
						VAL_UNI = TRY_CAST(L.value('(*:Price/*:PriceAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 8)),
						PRE_UNI = TRY_CAST(L.value('(*:PricingReference/*:AlternativeConditionPrice[*:PriceTypeCode="01"]/*:PriceAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 8)),
						TAS_DESC = TRY_CAST(L.value('(*:AllowanceCharge[*:ChargeIndicator="false"]/*:MultiplierFactorNumeric)[1]', 'NVARCHAR(40)') AS NUMERIC(8, 5)) * 100,
						VAL_DESC = TRY_CAST(L.value('(*:AllowanceCharge[*:ChargeIndicator="false"]/*:Amount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
						AFECTACION = NULLIF(LTRIM(RTRIM(L.value('(*:TaxTotal/*:TaxSubtotal/*:TaxCategory/*:TaxExemptionReasonCode)[1]', 'NVARCHAR(4)'))), N''),
						TAS_IGV = TRY_CAST(L.value('(*:TaxTotal/*:TaxSubtotal[*:TaxCategory/*:TaxScheme/*:ID="1000"]/*:TaxCategory/*:Percent)[1]', 'NVARCHAR(40)') AS NUMERIC(8, 3)),
						IGV = TRY_CAST(L.value('(*:TaxTotal/*:TaxSubtotal[*:TaxCategory/*:TaxScheme/*:ID="1000"]/*:TaxAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
						ISC = TRY_CAST(L.value('(*:TaxTotal/*:TaxSubtotal[*:TaxCategory/*:TaxScheme/*:ID="2000"]/*:TaxAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
						ICBPER = TRY_CAST(L.value('(*:TaxTotal/*:TaxSubtotal[*:TaxCategory/*:TaxScheme/*:ID="7152"]/*:TaxAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
						VENTA = TRY_CAST(L.value('(*:LineExtensionAmount)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 2)),
						-- el lote: el estandar de UBL (ItemInstance/LotIdentification/LotNumberID) o, si no esta, el elemento Lote que algunos emisores agregan con su propio prefijo (por ejemplo tci:Lote), donde este dentro de la linea
						LOTE = NULLIF(LTRIM(RTRIM(ISNULL(L.value('(*:Item/*:ItemInstance/*:LotIdentification/*:LotNumberID)[1]', 'NVARCHAR(60)'), L.value('(.//*:Lote)[1]', 'NVARCHAR(60)')))), N''),
						VENCE_LOTE = TRY_CAST(L.value('(*:Item/*:ItemInstance/*:LotIdentification/*:ExpiryDate)[1]', 'NVARCHAR(30)') AS DATE)
				FROM	@X.nodes('/*[1]/*[local-name() = "InvoiceLine" or local-name() = "CreditNoteLine" or local-name() = "DebitNoteLine"]') N(L)) S

		-- el producto de la empresa, si ese proveedor ya tiene equivalencia: por el codigo del proveedor o por el codigo de barras
		SELECT	TOP 1 @COD_ENTIDAD = COD_ENTIDAD FROM ESTANDAR.ENTIDADES WHERE NUM_DOCUMENTO_IDENTIDAD = @RUC_EMISOR ORDER BY COD_ENTIDAD
		IF		@COD_ENTIDAD IS NOT NULL
				UPDATE	D
				SET		COD_PRODUCTO = F.COD_PRODUCTO, COD_ORIGEN_ASIGNACION = 'EQU'
				FROM	FINANZAS.CPE_RECIBIDOS_DETALLE D
				CROSS APPLY (SELECT TOP 1 E.COD_PRODUCTO FROM COMERCIAL.ENTIDADES_PRODUCTOS E
							 WHERE E.COD_ENTIDAD = @COD_ENTIDAD AND (E.COD_PRODUCTO_ENTIDAD = D.COD_PRODUCTO_VENDEDOR OR E.COD_PRODUCTO_ENTIDAD = D.COD_GTIN)
							 ORDER BY CASE WHEN E.COD_PRODUCTO_ENTIDAD = D.COD_PRODUCTO_VENDEDOR THEN 0 ELSE 1 END, E.COD_PRODUCTO) F
				WHERE	D.NUM_CPE = @NUM_CPE
		SET		@FLG_NUEVO = 1
		COMMIT TRANSACTION
		-- proveedor, producto y lote del documento recien cargado; si algo falla el XML queda cargado igual
		BEGIN TRY
			EXEC dbo.PROC_XML_RECIBIDOS_COMPLETAR_DATOS @COD_CLASE = 'CPE', @NUM_DOCUMENTO = @NUM_CPE, @COD_USUARIO = @COD_USUARIO_REGISTRO, @COD_ESTACION = @COD_ESTACION_REGISTRO, @FLG_RESULTADO = 0
		END TRY
		BEGIN CATCH
			SET	@FLG_NUEVO = 1
		END CATCH
	END TRY
	BEGIN CATCH
		IF	@@TRANCOUNT > 0
			ROLLBACK TRANSACTION;
		THROW;
	END CATCH
END
GO

-- ============================================================================ 6. GUIAS DE REMISION RECIBIDAS: leer el XML (UBL 2.1, DespatchAdvice) y guardarlo
-- Guia de remision remitente (09) y de transportista (31). Mismas reglas que los comprobantes: el que ya se cargo devuelve el existente con @FLG_NUEVO = 0.
-- Errores propios: 50720 a 50734.
CREATE OR ALTER PROCEDURE dbo.PROC_LOGISTICA_GRE_RECIBIDAS_CARGAR
(
	@DES_XML				NVARCHAR(MAX),
	@DES_NOMBRE_ARCHIVO		NVARCHAR(260)	= NULL,
	@COD_USUARIO_REGISTRO	COD_USUARIO		= NULL,
	@COD_ESTACION_REGISTRO	COD_ESTACION	= NULL,
	@NUM_GRE				NUMERIC(15, 0)	= NULL OUTPUT,
	@FLG_NUEVO				BIT				= NULL OUTPUT
)
AS
SET NOCOUNT ON
SET XACT_ABORT ON
BEGIN
	DECLARE	@X					XML,
			@RAIZ				NVARCHAR(30),
			@HASH				CHAR(64),
			@ID					NVARCHAR(60),
			@SERIE				NVARCHAR(10),
			@CORRELATIVO		NVARCHAR(20),
			@TIPO				CHAR(2),
			@FEC_EMISION		DATE,
			@RUC_REMITENTE		NVARCHAR(20),
			@RUC_DESTINATARIO	NVARCHAR(20),
			@RUC_TRANSPORTISTA	NVARCHAR(20),
			@RUC_EMISOR			NVARCHAR(20),
			@RUC_EMPRESA		NVARCHAR(20),
			@COD_ENTIDAD		COD_ENTIDAD,
			@VEHICULOS			NVARCHAR(MAX),
			@CONDUCTORES		NVARCHAR(MAX),
			@DOCUMENTOS			NVARCHAR(MAX),
			@LEYENDAS			NVARCHAR(MAX),
			@DES_E				NVARCHAR(300)

	SELECT	@FLG_NUEVO = 0, @NUM_GRE = NULL
	IF		NULLIF(LTRIM(RTRIM(@DES_XML)), N'') IS NULL
			BEGIN
			;THROW	50720, N'El XML esta vacio.', 1;
	END
	SET		@X = dbo.FNCN_XML_RECIBIDOS_XML(@DES_XML)
	IF		@X IS NULL
			BEGIN
			;THROW	50721, N'El archivo no es un XML valido.', 1;
	END
	SET		@RAIZ = @X.value('local-name(/*[1])', 'NVARCHAR(30)')
	IF		@RAIZ <> N'DespatchAdvice'
			BEGIN
			SET	@DES_E = N'El XML no es una guia de remision electronica (el documento es ' + ISNULL(@RAIZ, N'desconocido') + N').';
			;THROW	50722, @DES_E, 1;
	END
	SET		@HASH = LOWER(CONVERT(CHAR(64), HASHBYTES('SHA2_256', @DES_XML), 2))
	SELECT	@NUM_GRE = NUM_GRE FROM LOGISTICA.GRE_RECIBIDAS WHERE COD_HASH = @HASH
	IF		@@ROWCOUNT > 0 RETURN

	SELECT	@ID					= UPPER(LTRIM(RTRIM(@X.value('(/*[1]/*:ID)[1]', 'NVARCHAR(60)')))),
			@TIPO				= RIGHT(N'00' + LTRIM(RTRIM(@X.value('(/*[1]/*:DespatchAdviceTypeCode)[1]', 'NVARCHAR(10)'))), 2),
			@FEC_EMISION		= TRY_CAST(LTRIM(RTRIM(@X.value('(/*[1]/*:IssueDate)[1]', 'NVARCHAR(30)'))) AS DATE),
			@RUC_REMITENTE		= LTRIM(RTRIM(ISNULL(@X.value('(/*[1]/*:DespatchSupplierParty/*:CustomerAssignedAccountID)[1]', 'NVARCHAR(20)'),
											   @X.value('(/*[1]/*:DespatchSupplierParty/*:Party/*:PartyIdentification/*:ID)[1]', 'NVARCHAR(20)')))),
			@RUC_DESTINATARIO	= LTRIM(RTRIM(ISNULL(@X.value('(/*[1]/*:DeliveryCustomerParty/*:Party/*:PartyIdentification/*:ID)[1]', 'NVARCHAR(20)'),
											   @X.value('(/*[1]/*:DeliveryCustomerParty/*:CustomerAssignedAccountID)[1]', 'NVARCHAR(20)')))),
			@RUC_TRANSPORTISTA	= NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:ShipmentStage/*:CarrierParty/*:PartyIdentification/*:ID)[1]', 'NVARCHAR(20)'))), N'')
	IF		@ID IS NULL OR @ID NOT LIKE N'%-%' OR CHARINDEX(N'-', @ID) = 1 OR CHARINDEX(N'-', @ID) = LEN(@ID)
			BEGIN
			;THROW	50723, N'El XML no trae el numero de la guia (serie-correlativo).', 1;
	END
	SELECT	@SERIE = LEFT(@ID, CHARINDEX(N'-', @ID) - 1), @CORRELATIVO = SUBSTRING(@ID, CHARINDEX(N'-', @ID) + 1, 20)
	IF		@TIPO NOT IN ('09', '31')
			BEGIN
			SET	@DES_E = N'El tipo de guia ' + ISNULL(@TIPO, N'(vacio)') + N' no se carga: solo guia de remision remitente (09) y de transportista (31).';
			;THROW	50724, @DES_E, 1;
	END
	IF		@FEC_EMISION IS NULL
			BEGIN
			;THROW	50725, N'El XML no trae una fecha de emision valida.', 1;
	END
	IF		NULLIF(@RUC_REMITENTE, N'') IS NULL
			BEGIN
			;THROW	50726, N'El XML no trae el RUC del remitente.', 1;
	END
	-- quien emite: el remitente en la guia 09 y el transportista en la 31
	IF		@TIPO = '31' AND @RUC_TRANSPORTISTA IS NULL
			BEGIN
			;THROW	50727, N'La guia de transportista no trae el RUC del transportista.', 1;
	END
	SET		@RUC_EMISOR = CASE @TIPO WHEN '31' THEN @RUC_TRANSPORTISTA ELSE @RUC_REMITENTE END
	SELECT	TOP 1 @RUC_EMPRESA = NULLIF(LTRIM(RTRIM(NUM_DOCUMENTO_IDENTIDAD)), N'') FROM ESTANDAR.CONFIGURACION_GENERAL
	-- las que emite la propia empresa (sus guias de salida) no se cargan: aqui entran solo las que le envian los proveedores
	IF		@RUC_EMPRESA IS NOT NULL AND (@RUC_EMISOR = @RUC_EMPRESA OR @RUC_REMITENTE = @RUC_EMPRESA)
			BEGIN
			;THROW	50728, N'La guia la emitio la propia empresa: aqui solo se cargan las que le envian los proveedores.', 1;
	END
	IF		@RUC_EMPRESA IS NOT NULL AND @RUC_DESTINATARIO IS NOT NULL AND @RUC_DESTINATARIO <> @RUC_EMPRESA
			BEGIN
			SET	@DES_E = N'La guia esta dirigida a otro RUC (' + @RUC_DESTINATARIO + N'): el de la empresa es ' + @RUC_EMPRESA + N'.';
			;THROW	50729, @DES_E, 1;
	END
	SELECT	@NUM_GRE = NUM_GRE FROM LOGISTICA.GRE_RECIBIDAS WHERE NUM_RUC_EMISOR = @RUC_EMISOR AND COD_TIPO_GUIA = @TIPO AND NUM_SERIE = @SERIE AND NUM_CORRELATIVO = @CORRELATIVO
	IF		@@ROWCOUNT > 0 RETURN

	SET		@VEHICULOS = (SELECT	placa = P, principal = PRINCIPAL
				FROM	(SELECT P = LTRIM(RTRIM(V.value('(.)[1]', 'NVARCHAR(20)'))), PRINCIPAL = CAST(1 AS BIT) FROM @X.nodes('/*[1]/*:Shipment/*:ShipmentStage/*:TransportMeans/*:RoadTransport/*:LicensePlateID') N(V)
						 UNION ALL
						 SELECT LTRIM(RTRIM(V.value('(.)[1]', 'NVARCHAR(20)'))), CAST(0 AS BIT) FROM @X.nodes('/*[1]/*:Shipment/*:TransportHandlingUnit/*:TransportEquipment/*:ID') N(V)) Z
				WHERE	P <> N'' FOR JSON PATH)
	SET		@CONDUCTORES = (SELECT	documento = C.value('(*:ID)[1]', 'NVARCHAR(20)'), tipo_documento = C.value('(*:ID/@schemeID)[1]', 'NVARCHAR(2)'), nombres = C.value('(*:FirstName)[1]', 'NVARCHAR(100)'),
									apellidos = C.value('(*:FamilyName)[1]', 'NVARCHAR(100)'), licencia = C.value('(*:IdentityDocumentReference/*:ID)[1]', 'NVARCHAR(30)'), principal = CASE C.value('(*:JobTitle)[1]', 'NVARCHAR(20)') WHEN N'Principal' THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END
				FROM	@X.nodes('/*[1]/*:Shipment/*:ShipmentStage/*:DriverPerson') N(C) FOR JSON PATH)
	SET		@DOCUMENTOS = (SELECT	id = ID, tipo = TIPO
				FROM	(SELECT ID = LTRIM(RTRIM(D.value('(*:ID)[1]', 'NVARCHAR(60)'))), TIPO = ISNULL(NULLIF(LTRIM(RTRIM(D.value('(*:DocumentTypeCode)[1]', 'NVARCHAR(10)'))), N''), N'--') FROM @X.nodes('/*[1]/*:AdditionalDocumentReference') N(D)
						 UNION ALL
						 SELECT LTRIM(RTRIM(D.value('(*:ID)[1]', 'NVARCHAR(60)'))), N'OC' FROM @X.nodes('/*[1]/*:OrderReference') N(D)) Z
				WHERE	ID <> N'' FOR JSON PATH)
	SELECT	@LEYENDAS = STRING_AGG(CAST(N.value('.', 'NVARCHAR(500)') AS NVARCHAR(MAX)), N' | ') FROM @X.nodes('/*[1]/*:Note') T(N)

	BEGIN TRY
		BEGIN TRANSACTION
		INSERT	LOGISTICA.GRE_RECIBIDAS
				(COD_TIPO_GUIA, NUM_SERIE, NUM_CORRELATIVO, FEC_EMISION, HOR_EMISION, NUM_RUC_EMISOR,
				 NUM_RUC_REMITENTE, DES_REMITENTE, COD_TIPO_DOC_DESTINATARIO, NUM_DOC_DESTINATARIO, DES_DESTINATARIO, NUM_RUC_TRANSPORTISTA, DES_TRANSPORTISTA, NUM_REGISTRO_MTC,
				 COD_MOTIVO_TRASLADO, DES_MOTIVO_TRASLADO, COD_MODALIDAD_TRASLADO, FEC_INICIO_TRASLADO, CAN_PESO_BRUTO_TOTAL, COD_UNIDAD_PESO, NUM_BULTOS,
				 COD_UBIGEO_PARTIDA, DES_DIRECCION_PARTIDA, COD_UBIGEO_LLEGADA, DES_DIRECCION_LLEGADA, DES_VEHICULOS, DES_CONDUCTORES, DES_DOCUMENTOS_RELACIONADOS, DES_LEYENDAS,
				 DES_XML, COD_HASH, DES_DIGEST_VALUE, DES_NOMBRE_ARCHIVO, COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO)
		SELECT	@TIPO, @SERIE, @CORRELATIVO, @FEC_EMISION, TRY_CAST(LTRIM(RTRIM(@X.value('(/*[1]/*:IssueTime)[1]', 'NVARCHAR(30)'))) AS TIME(0)), @RUC_EMISOR,
				@RUC_REMITENTE,
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:DespatchSupplierParty/*:Party/*:PartyLegalEntity/*:RegistrationName)[1]', 'NVARCHAR(250)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:DeliveryCustomerParty/*:Party/*:PartyIdentification/*:ID/@schemeID)[1]', 'NVARCHAR(2)'))), N''),
				@RUC_DESTINATARIO,
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:DeliveryCustomerParty/*:Party/*:PartyLegalEntity/*:RegistrationName)[1]', 'NVARCHAR(250)'))), N''),
				@RUC_TRANSPORTISTA,
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:ShipmentStage/*:CarrierParty/*:PartyLegalEntity/*:RegistrationName)[1]', 'NVARCHAR(250)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:ShipmentStage/*:CarrierParty/*:PartyLegalEntity/*:CompanyID)[1]', 'NVARCHAR(30)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:HandlingCode)[1]', 'NVARCHAR(4)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:HandlingInstructions)[1]', 'NVARCHAR(250)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:ShipmentStage/*:TransportModeCode)[1]', 'NVARCHAR(4)'))), N''),
				TRY_CAST(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:ShipmentStage/*:TransitPeriod/*:StartDate)[1]', 'NVARCHAR(30)'))) AS DATE),
				TRY_CAST(@X.value('(/*[1]/*:Shipment/*:GrossWeightMeasure)[1]', 'NVARCHAR(40)') AS NUMERIC(18, 3)),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:GrossWeightMeasure/@unitCode)[1]', 'NVARCHAR(5)'))), N''),
				TRY_CAST(@X.value('(/*[1]/*:Shipment/*:TotalTransportHandlingUnitQuantity)[1]', 'NVARCHAR(20)') AS INT),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:Delivery/*:Despatch/*:DespatchAddress/*:ID)[1]', 'NVARCHAR(10)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:Delivery/*:Despatch/*:DespatchAddress/*:AddressLine/*:Line)[1]', 'NVARCHAR(500)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:Delivery/*:DeliveryAddress/*:ID)[1]', 'NVARCHAR(10)'))), N''),
				NULLIF(LTRIM(RTRIM(@X.value('(/*[1]/*:Shipment/*:Delivery/*:DeliveryAddress/*:AddressLine/*:Line)[1]', 'NVARCHAR(500)'))), N''),
				@VEHICULOS, @CONDUCTORES, @DOCUMENTOS, @LEYENDAS,
				@DES_XML, @HASH, NULLIF(LTRIM(RTRIM(@X.value('(//*:DigestValue)[1]', 'NVARCHAR(200)'))), N''), @DES_NOMBRE_ARCHIVO, @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO
		SET		@NUM_GRE = SCOPE_IDENTITY()

		INSERT	LOGISTICA.GRE_RECIBIDAS_DETALLE
				(NUM_GRE, NUM_ITEM, COD_PRODUCTO_VENDEDOR, COD_PRODUCTO_SUNAT, COD_GTIN, DES_PRODUCTO, COD_UNIDAD_SUNAT, CAN_PRODUCTO, NUM_LOTE, FEC_VENCIMIENTO_LOTE, DES_SERIES, NUM_ORDEN_COMPRA_ITEM)
		SELECT	@NUM_GRE, ROW_NUMBER() OVER (ORDER BY TRY_CAST(S.ID_TXT AS INT), S.ID_TXT),
				S.COD_VEN, S.COD_SUNAT, S.GTIN, S.DES, S.UNIDAD, S.CANTIDAD, S.LOTE, S.VENCE_LOTE, S.SERIES, S.ITEM_OC
		FROM	(SELECT	ID_TXT = L.value('(*:ID)[1]', 'NVARCHAR(20)'),
						COD_VEN = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:SellersItemIdentification/*:ID)[1]', 'NVARCHAR(60)'))), N''),
						COD_SUNAT = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:CommodityClassification/*:ItemClassificationCode)[1]', 'NVARCHAR(20)'))), N''),
						GTIN = NULLIF(LTRIM(RTRIM(L.value('(*:Item/*:StandardItemIdentification/*:ID)[1]', 'NVARCHAR(30)'))), N''),
						DES = NULLIF(LTRIM(RTRIM(ISNULL(L.value('(*:Item/*:Description)[1]', 'NVARCHAR(500)'), L.value('(*:Item/*:Name)[1]', 'NVARCHAR(500)')))), N''),
						UNIDAD = NULLIF(LTRIM(RTRIM(L.value('(*:DeliveredQuantity/@unitCode)[1]', 'NVARCHAR(10)'))), N''),
						CANTIDAD = TRY_CAST(L.value('(*:DeliveredQuantity)[1]', 'NVARCHAR(40)') AS NUMERIC(20, 8)),
						-- el lote: el estandar de UBL (ItemInstance/LotIdentification/LotNumberID) o, si no esta, el elemento Lote que algunos emisores agregan con su propio prefijo (por ejemplo tci:Lote), donde este dentro de la linea
						LOTE = NULLIF(LTRIM(RTRIM(ISNULL(L.value('(*:Item/*:ItemInstance/*:LotIdentification/*:LotNumberID)[1]', 'NVARCHAR(60)'), L.value('(.//*:Lote)[1]', 'NVARCHAR(60)')))), N''),
						VENCE_LOTE = TRY_CAST(L.value('(*:Item/*:ItemInstance/*:LotIdentification/*:ExpiryDate)[1]', 'NVARCHAR(30)') AS DATE),
						SERIES = (SELECT	serie = LTRIM(RTRIM(Q.value('(.)[1]', 'NVARCHAR(60)'))) FROM L.nodes('*:Item/*:ItemInstance/*:SerialID') M(Q) FOR JSON PATH),
						ITEM_OC = NULLIF(LTRIM(RTRIM(L.value('(*:OrderLineReference/*:LineID)[1]', 'NVARCHAR(100)'))), N'')
				FROM	@X.nodes('/*[1]/*:DespatchLine') N(L)) S

		-- el producto de la empresa, si el remitente ya tiene equivalencia: por el codigo del proveedor o por el codigo de barras
		SELECT	TOP 1 @COD_ENTIDAD = COD_ENTIDAD FROM ESTANDAR.ENTIDADES WHERE NUM_DOCUMENTO_IDENTIDAD = @RUC_REMITENTE ORDER BY COD_ENTIDAD
		IF		@COD_ENTIDAD IS NOT NULL
				UPDATE	D
				SET		COD_PRODUCTO = F.COD_PRODUCTO, COD_ORIGEN_ASIGNACION = 'EQU'
				FROM	LOGISTICA.GRE_RECIBIDAS_DETALLE D
				CROSS APPLY (SELECT TOP 1 E.COD_PRODUCTO FROM COMERCIAL.ENTIDADES_PRODUCTOS E
							 WHERE E.COD_ENTIDAD = @COD_ENTIDAD AND (E.COD_PRODUCTO_ENTIDAD = D.COD_PRODUCTO_VENDEDOR OR E.COD_PRODUCTO_ENTIDAD = D.COD_GTIN)
							 ORDER BY CASE WHEN E.COD_PRODUCTO_ENTIDAD = D.COD_PRODUCTO_VENDEDOR THEN 0 ELSE 1 END, E.COD_PRODUCTO) F
				WHERE	D.NUM_GRE = @NUM_GRE
		SET		@FLG_NUEVO = 1
		COMMIT TRANSACTION
		-- proveedor, producto y lote del documento recien cargado; si algo falla el XML queda cargado igual
		BEGIN TRY
			EXEC dbo.PROC_XML_RECIBIDOS_COMPLETAR_DATOS @COD_CLASE = 'GRE', @NUM_DOCUMENTO = @NUM_GRE, @COD_USUARIO = @COD_USUARIO_REGISTRO, @COD_ESTACION = @COD_ESTACION_REGISTRO, @FLG_RESULTADO = 0
		END TRY
		BEGIN CATCH
			SET	@FLG_NUEVO = 1
		END CATCH
	END TRY
	BEGIN CATCH
		IF	@@TRANCOUNT > 0
			ROLLBACK TRANSACTION;
		THROW;
	END CATCH
END
GO
-- los procedimientos que generan: completan el documento antes de validarlo, y el producto asignado a mano se recuerda siempre
GO

-- ============================================================================ 2. GENERAR EL REGISTRO DE COMPRAS DESDE UN COMPROBANTE RECIBIDO
-- Crea la factura del proveedor (y su detalle) con los mismos procedimientos estandar que usa la pantalla (PROC_FINANZAS_COMPROBANTES_PAGO_INSERT y _DETALLE_INSERT), como hace la importacion de XML del
-- Registro de Compras pero desde lo que ya esta en FINANZAS.CPE_RECIBIDOS: sirve para factura, boleta, nota de credito y nota de debito. El tipo de operacion lo elige quien selecciona el XML.
-- Las lineas sin producto de la empresa se crean igual (con la descripcion y el codigo del proveedor) y el producto se pone despues en la pantalla del registro.
-- Deja el comprobante recibido como USADO (PROC_FINANZAS_CPE_RECIBIDOS_SEARCH lo libera solo si despues borran el registro).
-- Errores propios: 50740 a 50769.
CREATE OR ALTER PROCEDURE dbo.PROC_FINANZAS_CPE_RECIBIDOS_GENERAR_REGISTRO
(
	@NUM_CPE					NUMERIC(15, 0),
	@COD_TIPO_OPERACION			COD_TIPO_OPERACION		= NULL,				-- el que elige el usuario; sin valor sale del XML (FNCN_CPE_RECIBIDOS_TIPO_OPERACION: codigo SUNAT del XML y unidad ZZ = servicio)
	@COD_CLASE_OPERACION		COD_CLASE_OPERACION		= N'CMPRS',
	@COD_ENTIDAD				COD_ENTIDAD				= NULL,				-- el proveedor; sin valor se busca por el RUC del emisor
	@FLG_RECORDAR_EQUIVALENCIAS	BIT						= 0,				-- anotar en la ficha del proveedor los productos asignados a mano
	@VALIDAR					BIT						= 0,				-- correr la validacion (conciliacion) del registro al terminar
	@COD_USUARIO_REGISTRO		COD_USUARIO				= NULL,
	@COD_ESTACION_REGISTRO		COD_ESTACION			= NULL,
	@NUM_REGISTRO_GENERADO		NUM_REGISTRO			= NULL OUTPUT,
	@MOSTRAR_RESULTADO			BIT						= 1					-- 1 = devuelve el resumen como resultado; 0 = solo el parametro de salida
)
AS
SET NOCOUNT ON
SET XACT_ABORT ON
BEGIN
	-- proveedor, producto y lote del documento, antes de validarlo: si el proveedor no esta registrado, se registra; si algo falla sigue como antes
	BEGIN TRY
		EXEC dbo.PROC_XML_RECIBIDOS_COMPLETAR_DATOS @COD_CLASE = 'CPE', @NUM_DOCUMENTO = @NUM_CPE, @COD_USUARIO = @COD_USUARIO_REGISTRO, @COD_ESTACION = @COD_ESTACION_REGISTRO, @FLG_RESULTADO = 0
	END TRY
	BEGIN CATCH
		DECLARE	@IGNORA INT = 0
	END CATCH
	DECLARE	@TIPO_SUNAT				CHAR(2),
			@ESTADO					CHAR(3),
			@NUM_REG_PREVIO			NUMERIC(15, 0),
			@NUM_COMPROBANTE		NVARCHAR(40),
			@FEC_EMISION			DATE,
			@FEC_VENCIMIENTO		DATE,
			@MONEDA_SUNAT			NVARCHAR(3),
			@RUC_EMISOR				NVARCHAR(20),
			@ORDEN_TXT				NVARCHAR(100),
			@HASH					CHAR(64),
			@DES_XML				NVARCHAR(MAX),
			@DES_ARCHIVO			NVARCHAR(260),
			@COD_TIPO_COMPROBANTE	COD_TIPO_COMPROBANTE_PAGO,
			@COD_MONEDA				COD_MONEDA,
			@FLG_BIEN				BIT,
			@NUM_OTRO				NUMERIC(15, 0),
			@NUM_LINEAS				INT,
			@NUM_SIN_PRODUCTO		INT,
			@NUM_ORDEN				NUM_PEDIDO_COMERCIAL,
			@COD_CLASE_ORDEN		COD_CLASE_OPERACION,
			@COD_TIPO_ORDEN			COD_TIPO_OPERACION,
			@NUM_CANDIDATAS			INT,
			@NUM_ASOCIADAS			INT = 0,
			@NUM_VINCULADAS			INT = 0,
			@NUM_RECORDADAS			INT = 0,
			@NUM_NO_RECORDADAS		INT = 0,
			@SEC					INT,
			@MAX_SEC				INT,
			@L_PROD					COD_PRODUCTO,
			@L_CAN					NUMERIC(20, 8),
			@L_UM					COD_UNIDAD_MEDIDA,
			@L_PRE					NUMERIC(18, 8),
			@L_DESC					NUMERIC(18, 2),
			@L_TOT					NUMERIC(18, 2),
			@L_DES					NVARCHAR(500),
			@L_COD_ENT				NVARCHAR(60),
			@L_UNI_SUNAT			NVARCHAR(10),
			@DES_OBS				DES_2XL,
			@DES_E					NVARCHAR(400)

	EXEC	dbo.PROC_XML_RECIBIDOS_LIBERAR_HUERFANOS
	SELECT	@TIPO_SUNAT = COD_TIPO_COMPROBANTE_SUNAT, @ESTADO = dbo.FNC_XML_RECIBIDOS_ALIAS(COD_TIPO_ESTADO, COD_ESTADO), @NUM_REG_PREVIO = NUM_REGISTRO, @NUM_COMPROBANTE = NUM_COMPROBANTE, @FEC_EMISION = FEC_EMISION, @FEC_VENCIMIENTO = FEC_VENCIMIENTO,
			@MONEDA_SUNAT = UPPER(COD_MONEDA_SUNAT), @RUC_EMISOR = NUM_RUC_EMISOR, @ORDEN_TXT = LTRIM(RTRIM(NUM_ORDEN_COMPRA_CITADA)), @HASH = COD_HASH, @DES_XML = DES_XML, @DES_ARCHIVO = DES_NOMBRE_ARCHIVO
	FROM	FINANZAS.CPE_RECIBIDOS WHERE NUM_CPE = @NUM_CPE
	IF		@@ROWCOUNT = 0
			BEGIN
			;THROW	50740, N'El comprobante recibido no existe.', 1;
	END
	IF		@ESTADO = 'USA'
			BEGIN
			SET	@DES_E = N'El comprobante recibido ya genero el registro de compras ' + ISNULL(CONVERT(NVARCHAR(20), @NUM_REG_PREVIO), N'(sin numero)') + N'.';
			;THROW	50741, @DES_E, 1;
	END
	IF		@ESTADO = 'DES'
			BEGIN
			;THROW	50741, N'El comprobante recibido esta descartado: devuelvelo a pendiente para poder usarlo.', 1;
	END
	IF		NULLIF(LTRIM(RTRIM(@COD_CLASE_OPERACION)), N'') IS NULL
			BEGIN
			;THROW	50742, N'Falta la clase de operacion del registro de compras.', 1;
	END
	IF		NULLIF(LTRIM(RTRIM(@COD_TIPO_OPERACION)), N'') IS NULL
			BEGIN
			-- no lo eligieron: el que le toca segun el XML (codigo SUNAT del tipo de operacion y bienes o servicios); si no hay uno solo, se dice por que
			SELECT	@COD_TIPO_OPERACION = F.COD_TIPO_OPERACION, @DES_E = F.DES_MOTIVO FROM dbo.FNCN_CPE_RECIBIDOS_TIPO_OPERACION(@NUM_CPE, @COD_CLASE_OPERACION) F
			IF	@COD_TIPO_OPERACION IS NULL
				BEGIN
				SET	@DES_E = ISNULL(@DES_E, N'Elige el tipo de operacion del registro de compras.');
				;THROW	50764, @DES_E, 1;
			END
	END
	SELECT	@FLG_BIEN = ISNULL(FLG_BIEN, 0) FROM ESTANDAR.TIPOS_OPERACION WHERE COD_CLASE_OPERACION = @COD_CLASE_OPERACION AND COD_TIPO_OPERACION = @COD_TIPO_OPERACION
	IF		@@ROWCOUNT = 0
			BEGIN
			SET	@DES_E = N'El tipo de operacion ' + @COD_TIPO_OPERACION + N' no existe en la clase ' + @COD_CLASE_OPERACION + N'.';
			;THROW	50743, @DES_E, 1;
	END
	SELECT	TOP 1 @COD_TIPO_COMPROBANTE = COD_TIPO_COMPROBANTE_PAGO FROM ESTANDAR.TIPOS_COMPROBANTES_PAGO WHERE COD_COMPROBANTE_PAGO_SUNAT = TRY_CAST(@TIPO_SUNAT AS INT) ORDER BY COD_TIPO_COMPROBANTE_PAGO
	IF		@COD_TIPO_COMPROBANTE IS NULL
			BEGIN
			SET	@DES_E = N'No hay un tipo de comprobante con el codigo SUNAT ' + @TIPO_SUNAT + N' (ESTANDAR.TIPOS_COMPROBANTES_PAGO.COD_COMPROBANTE_PAGO_SUNAT).';
			;THROW	50744, @DES_E, 1;
	END
	-- el proveedor: el que se eligio (con el mismo RUC) o el que tiene el RUC del emisor
	IF		@COD_ENTIDAD IS NOT NULL
			BEGIN
			IF	NOT EXISTS(SELECT 1 FROM ESTANDAR.ENTIDADES WHERE COD_ENTIDAD = @COD_ENTIDAD AND NUM_DOCUMENTO_IDENTIDAD = @RUC_EMISOR)
				BEGIN
				SET	@DES_E = N'El proveedor elegido no tiene el RUC del emisor del comprobante (' + @RUC_EMISOR + N').';
				;THROW	50745, @DES_E, 1;
			END
	END
	ELSE
			BEGIN
			SELECT	TOP 1 @COD_ENTIDAD = COD_ENTIDAD FROM ESTANDAR.ENTIDADES WHERE NUM_DOCUMENTO_IDENTIDAD = @RUC_EMISOR ORDER BY COD_ENTIDAD
			IF		@COD_ENTIDAD IS NULL
					BEGIN
					SET	@DES_E = N'No hay un proveedor con el RUC ' + @RUC_EMISOR + N': registralo primero.';
					;THROW	50745, @DES_E, 1;
			END
	END
	-- la moneda: por su codigo (PEN, USD) o, si el catalogo guarda el codigo numerico ISO 4217, por ese numero
	SELECT	TOP 1 @COD_MONEDA = COD_MONEDA FROM ESTANDAR.MONEDAS
	WHERE	COD_MONEDA = @MONEDA_SUNAT OR COD_MONEDA_SUNAT = CASE @MONEDA_SUNAT WHEN N'PEN' THEN 604 WHEN N'USD' THEN 840 WHEN N'EUR' THEN 978 END
	ORDER BY CASE WHEN COD_MONEDA = @MONEDA_SUNAT THEN 0 ELSE 1 END, COD_MONEDA
	IF		@COD_MONEDA IS NULL
			BEGIN
			SET	@DES_E = N'No hay una moneda para el codigo ' + ISNULL(@MONEDA_SUNAT, N'(vacio)') + N'.';
			;THROW	50746, @DES_E, 1;
	END
	-- ya registrado (a mano o por la importacion de XML del Registro de Compras)
	SELECT	TOP 1 @NUM_OTRO = NUM_REGISTRO FROM FINANZAS.COMPROBANTES_PAGO
	WHERE	COD_CLASE_OPERACION = @COD_CLASE_OPERACION AND COD_ENTIDAD = @COD_ENTIDAD AND COD_TIPO_COMPROBANTE_PAGO = @COD_TIPO_COMPROBANTE AND NUM_COMPROBANTE_PAGO = @NUM_COMPROBANTE
	IF		@NUM_OTRO IS NOT NULL
			BEGIN
			SET	@DES_E = N'El comprobante ' + @NUM_COMPROBANTE + N' de este proveedor ya esta registrado (registro ' + CONVERT(NVARCHAR(20), @NUM_OTRO) + N').';
			;THROW	50747, @DES_E, 1;
	END
	SET		@NUM_OTRO = NULL
	SELECT	@NUM_OTRO = NUM_REGISTRO FROM FINANZAS.COMPROBANTES_PAGO_XML WHERE COD_HASH = @HASH
	IF		@NUM_OTRO IS NOT NULL
			BEGIN
			SET	@DES_E = N'Este XML ya se importo en el Registro de Compras (registro ' + CONVERT(NVARCHAR(20), @NUM_OTRO) + N').';
			;THROW	50748, @DES_E, 1;
	END
	SELECT	@NUM_LINEAS = COUNT(*), @NUM_SIN_PRODUCTO = SUM(CASE WHEN COD_PRODUCTO IS NULL THEN 1 ELSE 0 END) FROM FINANZAS.CPE_RECIBIDOS_DETALLE WHERE NUM_CPE = @NUM_CPE
	IF		@NUM_LINEAS = 0
			BEGIN
			;THROW	50749, N'El comprobante recibido no tiene lineas de detalle.', 1;
	END
	IF		EXISTS(SELECT 1 FROM FINANZAS.CPE_RECIBIDOS_DETALLE WHERE NUM_CPE = @NUM_CPE AND (CAN_PRODUCTO IS NULL OR CAN_PRODUCTO <= 0))
			BEGIN
			;THROW	50749, N'Una linea del comprobante recibido no trae una cantidad valida.', 1;
	END

	-- las lineas ya con lo que lleva el registro: la unidad es la del XML en la unidad de la empresa; sin equivalencia, la de la ficha del proveedor o la del producto
	DECLARE	@L TABLE
	(
		NUM_SECUENCIA	INT PRIMARY KEY,
		COD_PRODUCTO	VARCHAR(30),
		CAN_PRODUCTO	NUMERIC(20, 8),
		COD_UM			VARCHAR(5),
		PRE_UNITARIO	NUMERIC(18, 8),
		VAL_DESCUENTO	NUMERIC(18, 2),
		VAL_TOTAL		NUMERIC(18, 2),
		DES_PRODUCTO	NVARCHAR(500),
		COD_PROD_ENT	NVARCHAR(60),
		COD_UM_SUNAT	NVARCHAR(10)
	)
	INSERT	@L (NUM_SECUENCIA, COD_PRODUCTO, CAN_PRODUCTO, COD_UM, PRE_UNITARIO, VAL_DESCUENTO, VAL_TOTAL, DES_PRODUCTO, COD_PROD_ENT, COD_UM_SUNAT)
	SELECT	D.NUM_ITEM, D.COD_PRODUCTO, D.CAN_PRODUCTO, ISNULL(U.COD_UNIDAD_MEDIDA, ISNULL(EP.COD_UNIDAD_MEDIDA_ATENCION, P.COD_UNIDAD_MEDIDA)), D.VAL_UNITARIO, ISNULL(D.VAL_DESCUENTO_LINEA, 0), ISNULL(D.VAL_VENTA_LINEA, 0),
			D.DES_PRODUCTO, ISNULL(NULLIF(LTRIM(RTRIM(D.COD_PRODUCTO_VENDEDOR)), N''), D.COD_GTIN), D.COD_UNIDAD_SUNAT
	FROM	FINANZAS.CPE_RECIBIDOS_DETALLE D
	OUTER APPLY (SELECT TOP 1 X.COD_UNIDAD_MEDIDA FROM ESTANDAR.UNIDADES_MEDIDA X WHERE X.COD_UNIDAD_MEDIDA_SUNAT = D.COD_UNIDAD_SUNAT ORDER BY X.COD_UNIDAD_MEDIDA) U
	LEFT JOIN COMERCIAL.ENTIDADES_PRODUCTOS EP ON EP.COD_ENTIDAD = @COD_ENTIDAD AND EP.COD_PRODUCTO = D.COD_PRODUCTO
	LEFT JOIN ESTANDAR.PRODUCTOS P ON P.COD_PRODUCTO = D.COD_PRODUCTO
	WHERE	D.NUM_CPE = @NUM_CPE

	-- la orden de compra que cita el comprobante, si es una orden aprobada de este proveedor y del mismo rubro (bienes o servicios): solo facturas y boletas
	IF		@ORDEN_TXT IS NOT NULL AND @TIPO_SUNAT IN ('01', '03')
			BEGIN
			WHILE	PATINDEX(N'%[^0-9]%', @ORDEN_TXT) > 0
					SET @ORDEN_TXT = STUFF(@ORDEN_TXT, PATINDEX(N'%[^0-9]%', @ORDEN_TXT), 1, N'')
			SET		@NUM_ORDEN = CASE WHEN LEN(@ORDEN_TXT) BETWEEN 1 AND 10 THEN TRY_CAST(@ORDEN_TXT AS NUMERIC(10, 0)) END
	END
	IF		@NUM_ORDEN IS NOT NULL
			BEGIN
			SELECT	@NUM_CANDIDATAS = COUNT(*), @COD_CLASE_ORDEN = MAX(A.COD_CLASE_OPERACION), @COD_TIPO_ORDEN = MAX(A.COD_TIPO_OPERACION)
			FROM	COMERCIAL.PEDIDOS_COMERCIALES A
			INNER JOIN ESTANDAR.CONFIGURACION_GENERAL C ON C.COD_CLASE_OPERACION_ORDEN_COMPRA = A.COD_CLASE_OPERACION
			INNER JOIN ESTANDAR.ESTADOS B ON B.COD_TIPO_ESTADO = A.COD_TIPO_ESTADO AND B.COD_ESTADO = A.COD_ESTADO AND B.COD_ESTADO_ALIAS IN (N'APR', N'RPR', N'RTO')
			WHERE	A.NUM_PEDIDO_COMERCIAL = @NUM_ORDEN AND A.COD_ENTIDAD = @COD_ENTIDAD
			AND		dbo.FNCN_REGISTRO_COMPRAS_ORDEN_ES_DE_BIENES(A.COD_CLASE_OPERACION, A.COD_TIPO_OPERACION, A.NUM_PEDIDO_COMERCIAL) = ISNULL(@FLG_BIEN, 0)
			IF		@NUM_CANDIDATAS <> 1 SELECT @COD_CLASE_ORDEN = NULL, @COD_TIPO_ORDEN = NULL
	END
	SET		@DES_OBS = N'Generado del XML recibido ' + @NUM_COMPROBANTE + ISNULL(N' (' + @DES_ARCHIVO + N')', N'') + N'.'

	BEGIN TRY
		BEGIN TRANSACTION
		-- la cabecera y las lineas se graban con los procedimientos ESTANDAR (con numero 0 el alta asigna el siguiente); el total lo calcula PROC_FINANZAS_COMPROBANTES_PAGO_CALCULA al registrar las lineas
		EXEC	dbo.PROC_FINANZAS_COMPROBANTES_PAGO_INSERT
				@NUM_REGISTRO = 0, @COD_CLASE_OPERACION = @COD_CLASE_OPERACION, @COD_TIPO_OPERACION = @COD_TIPO_OPERACION, @COD_ENTIDAD = @COD_ENTIDAD, @NUM_SECUENCIA_DIRECCION = NULL,
				@COD_TIPO_COMPROBANTE_PAGO = @COD_TIPO_COMPROBANTE, @NUM_COMPROBANTE_PAGO = @NUM_COMPROBANTE, @FEC_COMPROBANTE_PAGO = @FEC_EMISION, @FEC_VENCIMIENTO = @FEC_VENCIMIENTO,
				@FEC_RECEPCION = NULL, @FEC_DEVOLUCION = NULL, @FEC_EMBARQUE = NULL, @FEC_COMERCIAL = NULL, @FEC_REGISTRO_CAJA = NULL, @COD_CAJA = NULL, @NUM_UNIDAD_COMERCIAL = NULL, @NUM_PROYECTO = NULL,
				@NUM_LOTE_CONTROL = NULL, @COD_FORMA_PAGO = NULL, @COD_CONDICION_PAGO = NULL, @COD_TIPO_DESCUENTO = NULL, @TAS_DESCUENTO = NULL, @COD_INCOTERM = NULL, @COD_CENTRO_COSTO_SOLICITANTE = NULL,
				@COD_CENTRO_COSTO_DESTINO = NULL, @COD_SUCURSAL = NULL, @COD_MONEDA = @COD_MONEDA, @FAC_TIPO_CAMBIO = NULL, @VAL_TOTAL = 0, @DES_OBSERVACION = @DES_OBS, @COD_ENTIDAD_VENDEDOR = NULL,
				@NUM_PEDIDO_COMERCIAL = NULL, @NUM_PERIODO_CONTABLE = NULL, @COD_ASIENTO_CONTABLE = NULL, @NUM_ASIENTO_CONTABLE = NULL, @COD_TIPO_ESTADO_PAGO = NULL, @COD_ESTADO_PAGO = NULL,
				@COD_TIPO_ESTADO = NULL, @COD_ESTADO = NULL, @COD_USUARIO_REGISTRO = @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO = @COD_ESTACION_REGISTRO,
				@COD_ESTADO_ALIAS_CONCILIACION = N'REG', @DES_NOMBRE_ARCHIVO_PDF = NULL, @NUM_REGISTRO_GENERADO = @NUM_REGISTRO_GENERADO OUTPUT
		INSERT	FINANZAS.COMPROBANTES_PAGO_XML (NUM_REGISTRO, DES_NOMBRE_ARCHIVO, COD_HASH, DES_XML, COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO, FEC_REGISTRO)
		VALUES	(@NUM_REGISTRO_GENERADO, @DES_ARCHIVO, @HASH, @DES_XML, @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO, GETDATE())
		SELECT	@SEC = MIN(NUM_SECUENCIA), @MAX_SEC = MAX(NUM_SECUENCIA) FROM @L
		WHILE	@SEC <= @MAX_SEC
				BEGIN
				SELECT	@L_PROD = L.COD_PRODUCTO, @L_CAN = L.CAN_PRODUCTO, @L_UM = L.COD_UM, @L_PRE = L.PRE_UNITARIO, @L_DESC = L.VAL_DESCUENTO, @L_TOT = L.VAL_TOTAL, @L_DES = L.DES_PRODUCTO, @L_COD_ENT = L.COD_PROD_ENT, @L_UNI_SUNAT = L.COD_UM_SUNAT
				FROM	@L L WHERE L.NUM_SECUENCIA = @SEC
				EXEC	dbo.PROC_FINANZAS_COMPROBANTES_PAGO_DETALLE_INSERT
						@NUM_REGISTRO = @NUM_REGISTRO_GENERADO, @NUM_SECUENCIA = @SEC, @COD_PRODUCTO = @L_PROD, @CAN_PRODUCTO = @L_CAN, @COD_UNIDAD_MEDIDA = @L_UM, @CAN_PRODUCTO_SECUDARIO = NULL,
						@COD_UNIDAD_MEDIDA_SECUNDARIO = NULL, @COD_TIPO_DESCUENTO = NULL, @TAS_DESCUENTO = NULL, @PRE_UNITARIO = @L_PRE, @VAL_DESCUENTO = @L_DESC, @VAL_TOTAL = @L_TOT,
						@NUM_PEDIDO_COMERCIAL = NULL, @NUM_SECUENCIA_PEDIDO_COMERCIAL = NULL, @COD_TIPO_ESTADO = NULL, @COD_ESTADO = NULL,
						@COD_USUARIO_REGISTRO = @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO = @COD_ESTACION_REGISTRO,
						@DES_PRODUCTO_COMPROBANTE = @L_DES, @COD_PRODUCTO_ENTIDAD = @L_COD_ENT, @COD_UNIDAD_MEDIDA_COMPROBANTE = @L_UNI_SUNAT
				SET		@SEC = @SEC + 1
		END
		IF		@COD_CLASE_ORDEN IS NOT NULL
				BEGIN
				EXEC	dbo.PROC_FINANZAS_REGISTRO_COMPRAS_PEDIDOS_ASOCIAR @NUM_REGISTRO = @NUM_REGISTRO_GENERADO, @COD_CLASE_OPERACION = @COD_CLASE_ORDEN, @COD_TIPO_OPERACION = @COD_TIPO_ORDEN,
						@NUM_PEDIDO_COMERCIAL = @NUM_ORDEN, @COD_USUARIO_REGISTRO = @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO = @COD_ESTACION_REGISTRO
				SET		@NUM_ASOCIADAS = 1
				EXEC	dbo.PROC_FINANZAS_REGISTRO_COMPRAS_AUTOVINCULAR @NUM_REGISTRO = @NUM_REGISTRO_GENERADO, @NUM_LINEAS_VINCULADAS = @NUM_VINCULADAS OUTPUT, @MOSTRAR_RESULTADO = 0
		END
		IF		1 = 1 /* siempre: el vinculo con el codigo del proveedor ya no depende de @FLG_RECORDAR_EQUIVALENCIAS */
				EXEC	dbo.PROC_XML_RECIBIDOS_EQUIVALENCIAS_RECORDAR_LINEAS @COD_CLASE = 'CPE', @NUM_DOCUMENTO = @NUM_CPE, @COD_ENTIDAD = @COD_ENTIDAD, @COD_USUARIO = @COD_USUARIO_REGISTRO, @COD_ESTACION = @COD_ESTACION_REGISTRO,
						@NUM_RECORDADAS = @NUM_RECORDADAS OUTPUT, @NUM_NO_RECORDADAS = @NUM_NO_RECORDADAS OUTPUT
		UPDATE	FINANZAS.CPE_RECIBIDOS
		SET		COD_ESTADO = dbo.FNC_XML_RECIBIDOS_ESTADO(dbo.FNC_CPE_RECIBIDO_TIPO_ESTADO(), N'USA'), NUM_REGISTRO = @NUM_REGISTRO_GENERADO, COD_USUARIO_ACTUALIZACION = @COD_USUARIO_REGISTRO, COD_ESTACION_ACTUALIZACION = @COD_ESTACION_REGISTRO, FEC_ACTUALIZACION = GETDATE()
		WHERE	NUM_CPE = @NUM_CPE
		COMMIT TRANSACTION
	END TRY
	BEGIN CATCH
		IF	@@TRANCOUNT > 0
			ROLLBACK TRANSACTION;
		THROW;
	END CATCH
	IF		@VALIDAR = 1
			EXEC dbo.PROC_FINANZAS_REGISTRO_COMPRAS_VALIDAR @NUM_REGISTRO = @NUM_REGISTRO_GENERADO, @COD_USUARIO_VALIDACION = @COD_USUARIO_REGISTRO, @COD_ESTACION_VALIDACION = @COD_ESTACION_REGISTRO, @MOSTRAR_RESULTADO = 0
	IF		ISNULL(@MOSTRAR_RESULTADO, 1) = 1
	SELECT	A.NUM_REGISTRO, COD_ESTADO_ALIAS_CONCILIACION = ISNULL(dbo.FNC_FINANZAS_COMPROBANTE_CONCILIACION_ALIAS(A.COD_TIPO_ESTADO_CONCILIACION, A.COD_ESTADO_CONCILIACION), N'REG'),
			NUM_LINEAS = @NUM_LINEAS, NUM_LINEAS_SIN_PRODUCTO = @NUM_SIN_PRODUCTO, NUM_PEDIDOS_ASOCIADOS = @NUM_ASOCIADAS, NUM_LINEAS_VINCULADAS = @NUM_VINCULADAS,
			NUM_EQUIVALENCIAS_RECORDADAS = @NUM_RECORDADAS, NUM_EQUIVALENCIAS_NO_RECORDADAS = @NUM_NO_RECORDADAS, A.VAL_TOTAL
	FROM	FINANZAS.COMPROBANTES_PAGO A WHERE A.NUM_REGISTRO = @NUM_REGISTRO_GENERADO
END
GO

-- ============================================================================ 3. GENERAR EL MOVIMIENTO DE ALMACEN DESDE UNA GUIA RECIBIDA
-- Crea el ingreso con los procedimientos estandar (PROC_LOGISTICA_MOVIMIENTOS_ALMACEN_INSERT y _DETALLE_INSERT): el almacen y el tipo de movimiento los elige quien selecciona la guia (no hay valores por omision).
-- Todas las lineas tienen que tener ya el producto de la empresa (el stock se lleva por producto): si falta alguno, no se genera nada y el mensaje dice cuales.
-- La cantidad se pasa a la unidad del producto: la unidad de la guia en la de la empresa (ESTANDAR.UNIDADES_MEDIDA.COD_UNIDAD_MEDIDA_SUNAT) y de ahi, con el factor de la ficha del proveedor o con las equivalencias de unidades
-- (script 36), a la unidad base del producto.
-- El lote y la orden de produccion salen de los valores por omision de la configuracion general (como hace el detalle estandar); el lote del proveedor queda en la guia recibida.
-- Errores propios: 50750 a 50763.
-- OJO: por dentro captura el resultado del procedimiento estandar con INSERT ... EXEC, y eso no se puede anidar: no lo llames dentro de otro INSERT ... EXEC (usa @MOSTRAR_RESULTADO = 0 y los parametros de salida).
CREATE OR ALTER PROCEDURE dbo.PROC_LOGISTICA_GRE_RECIBIDAS_GENERAR_MOVIMIENTO
(
	@NUM_GRE						NUMERIC(15, 0),
	@COD_ALMACEN					COD_ALMACEN,
	@COD_CLASE_MOVIMIENTO			COD_CLASE_MOVIMIENTO,
	@COD_TIPO_MOVIMIENTO			COD_TIPO_MOVIMIENTO,
	@COD_UBICACION_ALMACEN			COD_UBICACION_ALMACEN		= NULL,		-- sin valor se usa la unica ubicacion del almacen
	@FEC_MOVIMIENTO					DATE						= NULL,		-- sin valor, hoy
	@FLG_RECORDAR_EQUIVALENCIAS		BIT							= 0,
	@COD_USUARIO_REGISTRO			COD_USUARIO					= NULL,
	@COD_ESTACION_REGISTRO			COD_ESTACION				= NULL,
	@NUM_MOVIMIENTO_ALMACEN_GENERADO NUM_MOVIMIENTO_ALMACEN		= NULL OUTPUT,
	@MOSTRAR_RESULTADO				BIT							= 1,		-- 1 = devuelve el resumen como resultado; 0 = solo los parametros de salida (para llamarlo dentro de un INSERT ... EXEC o desde otro procedimiento)
	@NUM_LINEAS_UNIDAD_SIN_EQUIVALENCIA INT						= NULL OUTPUT,
	@NUM_RECORDADAS					INT							= NULL OUTPUT,
	@NUM_NO_RECORDADAS				INT							= NULL OUTPUT
)
AS
SET NOCOUNT ON
SET XACT_ABORT ON
BEGIN
	-- proveedor, producto y lote del documento, antes de validarlo: si el proveedor no esta registrado, se registra; si algo falla sigue como antes
	BEGIN TRY
		EXEC dbo.PROC_XML_RECIBIDOS_COMPLETAR_DATOS @COD_CLASE = 'GRE', @NUM_DOCUMENTO = @NUM_GRE, @COD_USUARIO = @COD_USUARIO_REGISTRO, @COD_ESTACION = @COD_ESTACION_REGISTRO, @FLG_RESULTADO = 0
	END TRY
	BEGIN CATCH
		DECLARE	@IGNORA INT = 0
	END CATCH
	DECLARE	@ESTADO					CHAR(3),
			@NUM_MOV_PREVIO			NUMERIC(15, 0),
			@COD_TIPO_GUIA			CHAR(2),
			@NUM_GUIA				NVARCHAR(40),
			@RUC_REMITENTE			NVARCHAR(20),
			@RUC_TRANSPORTISTA		NVARCHAR(20),
			@DES_ARCHIVO			NVARCHAR(260),
			@COD_ENTIDAD			COD_ENTIDAD,
			@COD_ENTIDAD_TRANSP		COD_ENTIDAD,
			@COD_TIPO_COMPROBANTE	COD_TIPO_COMPROBANTE_PAGO,
			@NUM_COMP_MOV			NUM_COMPROBANTE_PAGO,
			@FLG_POSITIVO			BIT,
			@FLG_TRANSFERENCIA		BIT,
			@FLG_AJUSTE				BIT,
			@FLG_ANULACION			BIT,
			@COD_TIPO_ESTADO		COD_TIPO_ESTADO,
			@COD_ESTADO				COD_ESTADO,
			@NUM_LINEAS				INT,
			@NUM_UBICACIONES		INT,
			@LISTA					NVARCHAR(200),
			@SEC					INT,
			@MAX_SEC				INT,
			@L_PROD					COD_PRODUCTO,
			@L_CAN					NUMERIC(20, 8),
			@L_UM					COD_UNIDAD_MEDIDA,
			@DES_OBS				DES_2XL,
			@DES_E					NVARCHAR(400)
	DECLARE	@H TABLE (NUM_MOVIMIENTO_ALMACEN NUMERIC(15, 0))
	DECLARE	@D TABLE (NUM_SECUENCIA INT)

	SELECT	@NUM_LINEAS_UNIDAD_SIN_EQUIVALENCIA = 0, @NUM_RECORDADAS = 0, @NUM_NO_RECORDADAS = 0, @NUM_MOVIMIENTO_ALMACEN_GENERADO = NULL
	EXEC	dbo.PROC_XML_RECIBIDOS_LIBERAR_HUERFANOS
	SELECT	@ESTADO = dbo.FNC_XML_RECIBIDOS_ALIAS(COD_TIPO_ESTADO, COD_ESTADO), @NUM_MOV_PREVIO = NUM_MOVIMIENTO_ALMACEN, @COD_TIPO_GUIA = COD_TIPO_GUIA, @NUM_GUIA = NUM_GUIA, @RUC_REMITENTE = NUM_RUC_REMITENTE, @RUC_TRANSPORTISTA = NUM_RUC_TRANSPORTISTA, @DES_ARCHIVO = DES_NOMBRE_ARCHIVO
	FROM	LOGISTICA.GRE_RECIBIDAS WHERE NUM_GRE = @NUM_GRE
	IF		@@ROWCOUNT = 0
			BEGIN
			;THROW	50750, N'La guia recibida no existe.', 1;
	END
	IF		@ESTADO = 'USA'
			BEGIN
			SET	@DES_E = N'La guia recibida ya genero el movimiento de almacen ' + ISNULL(CONVERT(NVARCHAR(20), @NUM_MOV_PREVIO), N'(sin numero)') + N'.';
			;THROW	50751, @DES_E, 1;
	END
	IF		@ESTADO = 'DES'
			BEGIN
			;THROW	50751, N'La guia recibida esta descartada: devuelvela a pendiente para poder usarla.', 1;
	END
	IF		NULLIF(LTRIM(RTRIM(@COD_ALMACEN)), N'') IS NULL
			BEGIN
			;THROW	50752, N'Elige el almacen donde ingresa la guia.', 1;
	END
	IF		NOT EXISTS(SELECT 1 FROM LOGISTICA.ALMACENES WHERE COD_ALMACEN = @COD_ALMACEN)
			BEGIN
			SET	@DES_E = N'El almacen ' + @COD_ALMACEN + N' no existe.';
			;THROW	50753, @DES_E, 1;
	END
	IF		NULLIF(LTRIM(RTRIM(@COD_CLASE_MOVIMIENTO)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@COD_TIPO_MOVIMIENTO)), N'') IS NULL
			BEGIN
			;THROW	50754, N'Elige el tipo de movimiento del ingreso.', 1;
	END
	SELECT	@FLG_POSITIVO = ISNULL(FLG_POSITIVO, 0), @FLG_TRANSFERENCIA = ISNULL(FLG_TRANSFERENCIA, 0), @FLG_AJUSTE = ISNULL(FLG_AJUSTE_INVENTARIO, 0), @FLG_ANULACION = ISNULL(FLG_ANULACION, 0), @COD_TIPO_ESTADO = COD_TIPO_ESTADO_RELACIONADO
	FROM	LOGISTICA.TIPOS_MOVIMIENTO WHERE COD_CLASE_MOVIMIENTO = @COD_CLASE_MOVIMIENTO AND COD_TIPO_MOVIMIENTO = @COD_TIPO_MOVIMIENTO
	IF		@@ROWCOUNT = 0
			BEGIN
			SET	@DES_E = N'El tipo de movimiento ' + @COD_TIPO_MOVIMIENTO + N' no existe en la clase ' + @COD_CLASE_MOVIMIENTO + N'.';
			;THROW	50754, @DES_E, 1;
	END
	IF		@FLG_POSITIVO = 0
			BEGIN
			;THROW	50755, N'La guia de un proveedor entra al almacen: elige un tipo de movimiento de ingreso, no uno de salida.', 1;
	END
	IF		@FLG_TRANSFERENCIA = 1 OR @FLG_AJUSTE = 1 OR @FLG_ANULACION = 1
			BEGIN
			;THROW	50755, N'Ese tipo de movimiento es de transferencia, ajuste de inventario o anulacion: elige el de ingreso por compra.', 1;
	END
	-- la ubicacion donde queda el stock
	IF		NULLIF(LTRIM(RTRIM(@COD_UBICACION_ALMACEN)), N'') IS NOT NULL
			BEGIN
			IF	NOT EXISTS(SELECT 1 FROM LOGISTICA.ALMACENES_UBICACIONES_ALMACEN WHERE COD_ALMACEN = @COD_ALMACEN AND COD_UBICACION_ALMACEN = @COD_UBICACION_ALMACEN)
				BEGIN
				SET	@DES_E = N'La ubicacion ' + @COD_UBICACION_ALMACEN + N' no existe en el almacen ' + @COD_ALMACEN + N'.';
				;THROW	50756, @DES_E, 1;
			END
	END
	ELSE
			BEGIN
			SELECT	@NUM_UBICACIONES = COUNT(*), @COD_UBICACION_ALMACEN = MIN(COD_UBICACION_ALMACEN) FROM LOGISTICA.ALMACENES_UBICACIONES_ALMACEN WHERE COD_ALMACEN = @COD_ALMACEN
			IF		@NUM_UBICACIONES = 0
					BEGIN
					SET	@DES_E = N'El almacen ' + @COD_ALMACEN + N' no tiene ubicaciones: crea una para poder ingresar stock.';
					;THROW	50756, @DES_E, 1;
			END
			IF		@NUM_UBICACIONES > 1
					BEGIN
					SET	@DES_E = N'El almacen ' + @COD_ALMACEN + N' tiene ' + CONVERT(NVARCHAR(10), @NUM_UBICACIONES) + N' ubicaciones: elige en cual queda el stock.';
					;THROW	50757, @DES_E, 1;
			END
	END
	-- el proveedor es el remitente de la guia
	SELECT	TOP 1 @COD_ENTIDAD = COD_ENTIDAD FROM ESTANDAR.ENTIDADES WHERE NUM_DOCUMENTO_IDENTIDAD = @RUC_REMITENTE ORDER BY COD_ENTIDAD
	IF		@COD_ENTIDAD IS NULL
			BEGIN
			SET	@DES_E = N'No hay un proveedor con el RUC ' + @RUC_REMITENTE + N': registralo primero.';
			;THROW	50758, @DES_E, 1;
	END
	IF		@RUC_TRANSPORTISTA IS NOT NULL
			SELECT	TOP 1 @COD_ENTIDAD_TRANSP = COD_ENTIDAD FROM ESTANDAR.ENTIDADES WHERE NUM_DOCUMENTO_IDENTIDAD = @RUC_TRANSPORTISTA ORDER BY COD_ENTIDAD
	SELECT	@NUM_LINEAS = COUNT(*) FROM LOGISTICA.GRE_RECIBIDAS_DETALLE WHERE NUM_GRE = @NUM_GRE
	IF		@NUM_LINEAS = 0
			BEGIN
			;THROW	50759, N'La guia recibida no tiene lineas de detalle.', 1;
	END
	IF		EXISTS(SELECT 1 FROM LOGISTICA.GRE_RECIBIDAS_DETALLE WHERE NUM_GRE = @NUM_GRE AND (CAN_PRODUCTO IS NULL OR CAN_PRODUCTO <= 0))
			BEGIN
			;THROW	50759, N'Una linea de la guia recibida no trae una cantidad valida.', 1;
	END
	-- todas las lineas con producto de la empresa
	IF		EXISTS(SELECT 1 FROM LOGISTICA.GRE_RECIBIDAS_DETALLE WHERE NUM_GRE = @NUM_GRE AND COD_PRODUCTO IS NULL)
			BEGIN
			SELECT	@LISTA = STRING_AGG(CONVERT(NVARCHAR(10), NUM_ITEM), N', ') WITHIN GROUP (ORDER BY NUM_ITEM) FROM (SELECT TOP 10 NUM_ITEM FROM LOGISTICA.GRE_RECIBIDAS_DETALLE WHERE NUM_GRE = @NUM_GRE AND COD_PRODUCTO IS NULL ORDER BY NUM_ITEM) X
			SELECT	@SEC = COUNT(*) FROM LOGISTICA.GRE_RECIBIDAS_DETALLE WHERE NUM_GRE = @NUM_GRE AND COD_PRODUCTO IS NULL
			SET		@DES_E = N'Faltan los productos de la empresa en ' + CONVERT(NVARCHAR(10), @SEC) + N' linea(s) de la guia (' + @LISTA + CASE WHEN @SEC > 10 THEN N'...' ELSE N'' END + N'): asignalos antes de generar el movimiento.';
			;THROW	50760, @DES_E, 1;
	END
	-- las lineas ya en la unidad del producto
	DECLARE	@L TABLE (NUM_SECUENCIA INT PRIMARY KEY, COD_PRODUCTO VARCHAR(30), CAN_PRODUCTO NUMERIC(20, 8), COD_UM VARCHAR(5), FACTOR FLOAT, UM_GUIA VARCHAR(5), UM_BASE VARCHAR(5), ORIGEN CHAR(3))
	INSERT	@L (NUM_SECUENCIA, COD_PRODUCTO, CAN_PRODUCTO, COD_UM, FACTOR, UM_GUIA, UM_BASE, ORIGEN)
	SELECT	D.NUM_ITEM, D.COD_PRODUCTO, D.CAN_PRODUCTO, P.COD_UNIDAD_MEDIDA,
			CASE	WHEN U.COD_UNIDAD_MEDIDA IS NULL OR U.COD_UNIDAD_MEDIDA = P.COD_UNIDAD_MEDIDA THEN 1.0E0
					WHEN EP.COD_UNIDAD_MEDIDA_ATENCION = U.COD_UNIDAD_MEDIDA AND EP.FAC_CONVERSION > 0 THEN CAST(EP.FAC_CONVERSION AS FLOAT)
					ELSE dbo.FNCN_UNIDADES_MEDIDA_FACTOR(U.COD_UNIDAD_MEDIDA, P.COD_UNIDAD_MEDIDA) END,
			U.COD_UNIDAD_MEDIDA, P.COD_UNIDAD_MEDIDA, D.COD_ORIGEN_ASIGNACION
	FROM	LOGISTICA.GRE_RECIBIDAS_DETALLE D
	INNER JOIN ESTANDAR.PRODUCTOS P ON P.COD_PRODUCTO = D.COD_PRODUCTO
	OUTER APPLY (SELECT TOP 1 X.COD_UNIDAD_MEDIDA FROM ESTANDAR.UNIDADES_MEDIDA X WHERE X.COD_UNIDAD_MEDIDA_SUNAT = D.COD_UNIDAD_SUNAT ORDER BY X.COD_UNIDAD_MEDIDA) U
	LEFT JOIN COMERCIAL.ENTIDADES_PRODUCTOS EP ON EP.COD_ENTIDAD = @COD_ENTIDAD AND EP.COD_PRODUCTO = D.COD_PRODUCTO
	WHERE	D.NUM_GRE = @NUM_GRE
	IF		EXISTS(SELECT 1 FROM @L WHERE COD_UM IS NULL)
			BEGIN
			SELECT	@LISTA = STRING_AGG(CONVERT(NVARCHAR(60), COD_PRODUCTO), N', ') WITHIN GROUP (ORDER BY NUM_SECUENCIA) FROM (SELECT TOP 10 NUM_SECUENCIA, COD_PRODUCTO FROM @L WHERE COD_UM IS NULL ORDER BY NUM_SECUENCIA) X
			SET		@DES_E = N'El producto ' + @LISTA + N' no tiene unidad de medida: completa su ficha antes de generar el movimiento.';
			;THROW	50761, @DES_E, 1;
	END
	IF		EXISTS(SELECT 1 FROM @L WHERE FACTOR IS NULL OR FACTOR <= 0)
			BEGIN
			SELECT	@SEC = MIN(NUM_SECUENCIA) FROM @L WHERE FACTOR IS NULL OR FACTOR <= 0
			SELECT	@DES_E = N'La linea ' + CONVERT(NVARCHAR(10), @SEC) + N' de la guia viene en la unidad ' + UM_GUIA + N' y el producto ' + COD_PRODUCTO + N' se maneja en ' + UM_BASE
					+ N': no hay una equivalencia entre las dos unidades (definela en la ficha del proveedor o en las equivalencias de unidades).'
			FROM	@L WHERE NUM_SECUENCIA = @SEC
			;THROW	50762, @DES_E, 1;
	END
	SELECT	@NUM_LINEAS_UNIDAD_SIN_EQUIVALENCIA = COUNT(*) FROM LOGISTICA.GRE_RECIBIDAS_DETALLE D WHERE D.NUM_GRE = @NUM_GRE AND NOT EXISTS(SELECT 1 FROM ESTANDAR.UNIDADES_MEDIDA X WHERE X.COD_UNIDAD_MEDIDA_SUNAT = D.COD_UNIDAD_SUNAT)

	-- el comprobante del movimiento es la propia guia (si existe su tipo en el catalogo)
	SELECT	TOP 1 @COD_TIPO_COMPROBANTE = COD_TIPO_COMPROBANTE_PAGO FROM ESTANDAR.TIPOS_COMPROBANTES_PAGO WHERE COD_COMPROBANTE_PAGO_SUNAT = TRY_CAST(@COD_TIPO_GUIA AS INT) ORDER BY COD_TIPO_COMPROBANTE_PAGO
	IF		@COD_TIPO_COMPROBANTE IS NOT NULL SET @NUM_COMP_MOV = @NUM_GUIA
	IF		@COD_TIPO_ESTADO IS NOT NULL SET @COD_ESTADO = dbo.FNC_OBTIENE_ESTADO_DEFAULT(@COD_TIPO_ESTADO)
	IF		@COD_ESTADO IS NULL SET @COD_TIPO_ESTADO = NULL
	SET		@FEC_MOVIMIENTO = ISNULL(@FEC_MOVIMIENTO, CAST(GETDATE() AS DATE))
	SET		@DES_OBS = N'Generado de la guia recibida ' + @NUM_GUIA + ISNULL(N' (' + @DES_ARCHIVO + N')', N'') + N'.'

	BEGIN TRY
		BEGIN TRANSACTION
		INSERT	@H
		EXEC	dbo.PROC_LOGISTICA_MOVIMIENTOS_ALMACEN_INSERT
				@NUM_MOVIMIENTO_ALMACEN = NULL, @COD_ALMACEN = @COD_ALMACEN, @FEC_MOVIMENTO_ALMACEN = @FEC_MOVIMIENTO, @FEC_RECEPCION = @FEC_MOVIMIENTO,
				@COD_CLASE_MOVIMIENTO = @COD_CLASE_MOVIMIENTO, @COD_TIPO_MOVIMIENTO = @COD_TIPO_MOVIMIENTO, @COD_ENTIDAD = @COD_ENTIDAD,
				@COD_TIPO_COMPROBANTE_PAGO = @COD_TIPO_COMPROBANTE, @NUM_COMPROBANTE_PAGO = @NUM_COMP_MOV,
				@DES_OBSERVACION = @DES_OBS, @COD_CENTRO_COSTO = NULL, @NUM_PROYECTO = NULL, @NUM_LOTE_CONTROL = NULL,
				@NUM_REQUERIMIENTO_STOCK_ATENDIDO = NULL, @NUM_RESERVA_STOCK_ATENDIDO = NULL, @COD_ALMACEN_SINCRONIZADO = NULL, @NUM_MOVIMIENTO_ALMACEN_SINCRONIZADO = NULL,
				@COD_CLASE_OPERACION = NULL, @COD_TIPO_OPERACION = NULL, @MUM_PEDIDO_COMERCIAL = NULL, @NUM_REGISTRO = NULL, @COD_ENTIDAD_TRANSPORTISTA = @COD_ENTIDAD_TRANSP,
				@NUM_SECUENCIA_DIRECCION = NULL, @DES_DIRECCION_DESTINO = NULL, @COD_UBIGEO_DESTINO = NULL, @COD_TIPO_MOTIVO = NULL, @COD_MOTIVO = NULL,
				@COD_TIPO_ESTADO = @COD_TIPO_ESTADO, @COD_ESTADO = @COD_ESTADO, @COD_USUARIO_REGISTRO = @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO = @COD_ESTACION_REGISTRO
		SELECT	@NUM_MOVIMIENTO_ALMACEN_GENERADO = NUM_MOVIMIENTO_ALMACEN FROM @H
		IF		@NUM_MOVIMIENTO_ALMACEN_GENERADO IS NULL
				BEGIN
				;THROW	50763, N'No se pudo crear el movimiento de almacen.', 1;
		END
		SELECT	@SEC = MIN(NUM_SECUENCIA), @MAX_SEC = MAX(NUM_SECUENCIA) FROM @L
		WHILE	@SEC <= @MAX_SEC
				BEGIN
				SELECT	@L_PROD = COD_PRODUCTO, @L_CAN = CAN_PRODUCTO * CAST(FACTOR AS NUMERIC(28, 12)), @L_UM = COD_UM FROM @L WHERE NUM_SECUENCIA = @SEC
				DELETE	@D
				INSERT	@D
				EXEC	dbo.PROC_LOGISTICA_MOVIMIENTOS_ALMACEN_DETALLE_INSERT
						@NUM_MOVIMIENTO_ALMACEN = @NUM_MOVIMIENTO_ALMACEN_GENERADO, @NUM_SECUENCIA = NULL, @COD_PRODUCTO = @L_PROD, @COD_CLASE_MOVIMIENTO = @COD_CLASE_MOVIMIENTO, @COD_TIPO_MOVIMIENTO = @COD_TIPO_MOVIMIENTO,
						@CAN_PRODUCTO = @L_CAN, @COD_UNIDAD_MEDIDA = @L_UM, @CAN_PRODUCTO_SECUNDARIO = NULL, @COD_UNIDAD_MEDIDA_SECUNDARIO = NULL, @COD_ALMACEN = @COD_ALMACEN, @COD_UBICACION_ALMACEN = @COD_UBICACION_ALMACEN,
						@NUM_LOTE_CONTROL = NULL, @COD_PROCESO = NULL, @NUM_ORDEN_PRODUCCION = NULL, @NUM_ORDEN_PRODUCCION_ITEM = NULL, @NUM_ORDEN_PRODUCCION_UNIDAD = NULL,
						@NUM_MOVIMIENTO_ALMACEN_SINCRONIZADO = NULL, @NUM_SECUENCIA_ALMACEN_SINCRONIZADO = NULL, @COD_ALMACEN_SINCRONIZADO = NULL, @COD_UBICACION_ALMACEN_SINCRONIZADO = NULL,
						@NUM_REQUERIMIENTO_STOCK_ATENDIDO = NULL, @NUM_SECUENCIA_REQUERIMIENTO_STOCK = NULL, @NUM_RESERVA_STOCK_ATENDIDO = NULL, @NUM_SECUENCIA_RESERVA_STOCK = NULL,
						@COD_CLASE_OPERACION = NULL, @COD_TIPO_OPERACION = NULL, @MUM_PEDIDO_COMERCIAL = NULL, @NUM_SECUENCIA_PEDIDO_COMERCIAL = NULL, @COD_TIPO_ESTADO = NULL, @COD_ESTADO = NULL,
						@COD_USUARIO_REGISTRO = @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO = @COD_ESTACION_REGISTRO
				SET		@SEC = @SEC + 1
		END
		IF		1 = 1 /* siempre: el vinculo con el codigo del proveedor ya no depende de @FLG_RECORDAR_EQUIVALENCIAS */
				EXEC	dbo.PROC_XML_RECIBIDOS_EQUIVALENCIAS_RECORDAR_LINEAS @COD_CLASE = 'GRE', @NUM_DOCUMENTO = @NUM_GRE, @COD_ENTIDAD = @COD_ENTIDAD, @COD_USUARIO = @COD_USUARIO_REGISTRO, @COD_ESTACION = @COD_ESTACION_REGISTRO,
						@NUM_RECORDADAS = @NUM_RECORDADAS OUTPUT, @NUM_NO_RECORDADAS = @NUM_NO_RECORDADAS OUTPUT
		UPDATE	LOGISTICA.GRE_RECIBIDAS
		SET		COD_ESTADO = dbo.FNC_XML_RECIBIDOS_ESTADO(dbo.FNC_GRE_RECIBIDA_TIPO_ESTADO(), N'USA'), NUM_MOVIMIENTO_ALMACEN = @NUM_MOVIMIENTO_ALMACEN_GENERADO, COD_USUARIO_ACTUALIZACION = @COD_USUARIO_REGISTRO, COD_ESTACION_ACTUALIZACION = @COD_ESTACION_REGISTRO, FEC_ACTUALIZACION = GETDATE()
		WHERE	NUM_GRE = @NUM_GRE
		COMMIT TRANSACTION
	END TRY
	BEGIN CATCH
		IF	@@TRANCOUNT > 0
			ROLLBACK TRANSACTION;
		THROW;
	END CATCH
	IF		ISNULL(@MOSTRAR_RESULTADO, 1) = 1
		SELECT	NUM_MOVIMIENTO_ALMACEN = @NUM_MOVIMIENTO_ALMACEN_GENERADO, NUM_LINEAS = @NUM_LINEAS, NUM_LINEAS_UNIDAD_SIN_EQUIVALENCIA = @NUM_LINEAS_UNIDAD_SIN_EQUIVALENCIA,
			NUM_EQUIVALENCIAS_RECORDADAS = @NUM_RECORDADAS, NUM_EQUIVALENCIAS_NO_RECORDADAS = @NUM_NO_RECORDADAS
END
GO
-- el detalle de las lineas devuelve tambien el lote interno
GO
CREATE OR ALTER PROCEDURE dbo.PROC_FINANZAS_CPE_RECIBIDOS_DETALLE_SHOWALL
(
	@NUM_CPE	NUMERIC(15, 0)
)
AS
SET NOCOUNT ON
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
BEGIN
	SELECT	D.NUM_CPE, D.NUM_ITEM, D.COD_PRODUCTO_VENDEDOR, D.COD_PRODUCTO_COMPRADOR, D.COD_PRODUCTO_SUNAT, D.COD_GTIN, D.DES_PRODUCTO, D.COD_UNIDAD_SUNAT, D.CAN_PRODUCTO, D.VAL_UNITARIO, D.PRE_UNITARIO,
			D.TAS_DESCUENTO, D.VAL_DESCUENTO_LINEA, D.COD_TIPO_AFECTACION_IGV, D.TAS_IGV, D.VAL_IGV_LINEA, D.VAL_ISC_LINEA, D.VAL_ICBPER_LINEA, D.VAL_VENTA_LINEA, D.NUM_LOTE, D.FEC_VENCIMIENTO_LOTE, D.DES_SERIES,
			D.COD_PRODUCTO, DES_PRODUCTO_EMPRESA = P.DES_PRODUCTO, D.COD_ORIGEN_ASIGNACION, D.NUM_LOTE_CONTROL
	FROM	FINANZAS.CPE_RECIBIDOS_DETALLE D
	LEFT JOIN ESTANDAR.PRODUCTOS P ON P.COD_PRODUCTO = D.COD_PRODUCTO
	WHERE	D.NUM_CPE = @NUM_CPE
	ORDER BY D.NUM_ITEM
END
GO
CREATE OR ALTER PROCEDURE dbo.PROC_LOGISTICA_GRE_RECIBIDAS_DETALLE_SHOWALL
(
	@NUM_GRE	NUMERIC(15, 0)
)
AS
SET NOCOUNT ON
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
BEGIN
	SELECT	D.NUM_GRE, D.NUM_ITEM, D.COD_PRODUCTO_VENDEDOR, D.COD_PRODUCTO_SUNAT, D.COD_GTIN, D.DES_PRODUCTO, D.COD_UNIDAD_SUNAT, D.CAN_PRODUCTO, D.NUM_LOTE, D.FEC_VENCIMIENTO_LOTE, D.DES_SERIES, D.NUM_ORDEN_COMPRA_ITEM,
			D.COD_PRODUCTO, DES_PRODUCTO_EMPRESA = P.DES_PRODUCTO, D.COD_ORIGEN_ASIGNACION, D.NUM_LOTE_CONTROL
	FROM	LOGISTICA.GRE_RECIBIDAS_DETALLE D
	LEFT JOIN ESTANDAR.PRODUCTOS P ON P.COD_PRODUCTO = D.COD_PRODUCTO
	WHERE	D.NUM_GRE = @NUM_GRE
	ORDER BY D.NUM_ITEM
END
GO
-- ============================================================================ validacion con SUNAT (comprobantes)
-- El servicio de XML valida cada comprobante nuevo con SUNAT y deja el resultado aqui. Las guias de remision no pasan por este servicio de SUNAT.
CREATE OR ALTER PROCEDURE dbo.PROC_FINANZAS_CPE_RECIBIDOS_SUNAT_REGISTRAR
(
	@NUM_CPE			NUMERIC(15, 0),
	@COD_ESTADO_SUNAT	NVARCHAR(6),		-- el codigo que devolvio SUNAT (0001 aceptado, 0002 de baja, 0003 rechazado, 0009 no existe...) o ERR si no se pudo consultar
	@DES_ESTADO_SUNAT	NVARCHAR(600)
)
AS
SET NOCOUNT ON
BEGIN
	UPDATE	FINANZAS.CPE_RECIBIDOS
	SET		COD_ESTADO_SUNAT = LEFT(@COD_ESTADO_SUNAT, 6), DES_ESTADO_SUNAT = LEFT(@DES_ESTADO_SUNAT, 600), FEC_VALIDACION_SUNAT = GETDATE()
	WHERE	NUM_CPE = @NUM_CPE
	SELECT	FILAS = @@ROWCOUNT
END
GO
-- los comprobantes que todavia no tienen un resultado de SUNAT (o cuya consulta fallo), para validarlos en lote
CREATE OR ALTER PROCEDURE dbo.PROC_FINANZAS_CPE_RECIBIDOS_SUNAT_PENDIENTES
(
	@NUM_FILAS	INT	= 100
)
AS
SET NOCOUNT ON
BEGIN
	SELECT	TOP (@NUM_FILAS) C.NUM_CPE, C.NUM_RUC_EMISOR, C.COD_TIPO_COMPROBANTE_SUNAT, C.NUM_SERIE, C.NUM_CORRELATIVO, C.FEC_EMISION, C.VAL_TOTAL, C.COD_TIPO_DOC_RECEPTOR, C.NUM_DOC_RECEPTOR
	FROM	FINANZAS.CPE_RECIBIDOS C
	WHERE	C.COD_ESTADO_SUNAT IS NULL OR C.COD_ESTADO_SUNAT = N'ERR'
	ORDER BY C.NUM_CPE
END
GO
