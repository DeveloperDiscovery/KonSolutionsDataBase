/* =====================================================================
   137_OPERACION_ENSAMBLE_POLO.sql
   Operacion COMPUESTA "ENSAMBLE DE POLO": junta en un solo bloque reutilizable
     - Armado de piezas        : ARMAR CUERPO POLO (OP0040) y ARMAR MANGAS POLO (OP0039)
     - Pegado de cuello y puno : ARMAR CUELLO POLO (OP0038)
     - Ojales y botones        : HACER OJAL (OP0024) x 2 y PEGAR BOTON (OP0025) x 2   (la tapeta de un polo lleva 2 botones; cambia las veces si el tuyo lleva otra cantidad)
   Se agrega a una ruta o matriz con "Operacion del catalogo" (en un proceso o subproceso): se expande sola en sus operaciones hijas, cada una con su SAM.
   Necesita las operaciones de ejemplo del script 121. Si "ENSAMBLE DE POLO" ya existe no la vuelve a crear (para cambiar sus componentes usa la pantalla de Operaciones).
   El codigo es el siguiente libre (OPnnnn). Se puede volver a correr.
   ===================================================================== */
SET NOCOUNT ON
SET XACT_ABORT ON
GO
DECLARE @FALTAN NVARCHAR(200) = (SELECT STRING_AGG(v.c, N', ') FROM (VALUES (N'OP0038'), (N'OP0039'), (N'OP0040'), (N'OP0024'), (N'OP0025')) v(c) WHERE NOT EXISTS (SELECT 1 FROM INGENIERIA.OPERACIONES o WHERE o.COD_OPERACION = v.c));
IF @FALTAN IS NOT NULL
BEGIN
    DECLARE @M NVARCHAR(300) = N'Faltan operaciones del catalogo para armar el ensamble: ' + @FALTAN + N'. Corre antes el script 121 (o arma la operacion desde la pantalla Operaciones).';
    THROW 50599, @M, 1;
END
IF EXISTS (SELECT 1 FROM INGENIERIA.OPERACIONES WHERE DES_OPERACION = N'ENSAMBLE DE POLO')
    PRINT N'ENSAMBLE DE POLO ya existe: no se vuelve a crear'
ELSE
BEGIN
    DECLARE @COD NVARCHAR(10) = N'OP' + RIGHT(N'0000' + CAST((SELECT ISNULL(MAX(TRY_CAST(SUBSTRING(COD_OPERACION, 3, 10) AS INT)), 0) + 1 FROM INGENIERIA.OPERACIONES WHERE COD_OPERACION LIKE N'OP[0-9]%') AS NVARCHAR(10)), 4);
    EXEC dbo.PROC_INGENIERIA_OPERACIONES_INSERT @COD_OPERACION = @COD, @DES_OPERACION = N'ENSAMBLE DE POLO', @COD_TIPO_OPERACION_PRODUCCION = N'UNPZA', @COD_PROCESO = N'COSTU', @COD_SUB_PROCESO = N'ARMDO',
         @COD_USUARIO_REGISTRO = N'SCRIPT137', @COD_ESTACION_REGISTRO = N'SCRIPT137';
    DECLARE @J NVARCHAR(MAX) = N'[{"COD_OPERACION_HIJA":"OP0040","VAL_FRECUENCIA":1},{"COD_OPERACION_HIJA":"OP0039","VAL_FRECUENCIA":1},{"COD_OPERACION_HIJA":"OP0038","VAL_FRECUENCIA":1},{"COD_OPERACION_HIJA":"OP0024","VAL_FRECUENCIA":2},{"COD_OPERACION_HIJA":"OP0025","VAL_FRECUENCIA":2}]';
    EXEC dbo.PROC_INGENIERIA_OPERACIONES_COMPONENTES_GUARDAR @COD_OPERACION_PADRE = @COD, @JSON = @J, @COD_USUARIO_REGISTRO = N'SCRIPT137', @COD_ESTACION_REGISTRO = N'SCRIPT137';
    PRINT N'Operacion compuesta ' + @COD + N' (ENSAMBLE DE POLO) creada con 5 componentes'
END
GO
