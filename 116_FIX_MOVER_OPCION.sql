/* =====================================================================
   116_FIX_MOVER_OPCION.sql
   Corrige PROC_SEGURIDAD_OPCIONES_MOVE (Seguridad > Aplicaciones > Mover opcion).

   Error que se veia en pantalla ("No se pudo guardar el registro"):
     The UPDATE statement conflicted with the REFERENCE constraint
     "FK_ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES_APLICACIONES_OPCIONES_BOTONES"
   Pasaba con cualquier opcion que tuviera botones con permisos asignados a roles.
   Detalle de la causa y de la solucion en el encabezado del procedimiento (B9 y B10).

   Es idempotente (CREATE OR ALTER). El resto del procedimiento queda igual.
   ===================================================================== */
SET NOCOUNT ON;
GO

/* ============================================================================
   PROC_SEGURIDAD_OPCIONES_MOVE  -  version corregida

   Mueve una opcion de menu -y todo su subarbol- a otra aplicacion y/o carpeta,
   arrastrando permisos, botones, favoritos y configuracion funcional.

   QUE SE CORRIGIO RESPECTO DE LA VERSION ANTERIOR
   ===============================================

   B1 - Todas las opciones del subarbol recibian EL MISMO codigo nuevo.
        @COD_OPCION_APLICACION_NUEVA se calculaba ANTES del WHILE y dentro del
        ciclo solo se reasignaba en la rama NULL. Con un subarbol de mas de una
        opcion, el INSERT chocaba contra la clave primaria.

   B2 - La consulta del ultimo hermano filtraba por las columnas de ORIGEN con
        los valores de DESTINO, y ademas miraba la tabla temporal en vez de la
        real. Devolvia NULL siempre, caia en el respaldo 'padre + 00', e ignoraba
        los hermanos que ya existian en el destino.

   B3 - SELECT @NIVEL = NIVEL FROM #APLICACIONES_OPCIONES, sin WHERE: tomaba el
        nivel de una fila cualquiera.

   B4 - @OLDNIVEL se fijaba en -1 y no se volvia a asignar nunca, asi que el
        padre se reasignaba en cada vuelta y el arbol se reconstruia en cadena.
        Una variable de nivel NO puede reconstruir un arbol: ahora hay un mapa
        viejo -> nuevo, y el padre de cada opcion sale de ahi.

   B5 - El CATCH tapaba el error real. Sin BEGIN/END, solo el SELECT estaba
        dentro del IF y el ROLLBACK corria siempre; con XACT_ABORT la transaccion
        ya venia deshecha, el ROLLBACK lanzaba el error 3903 y ese reemplazaba a
        la causa original.

   B6 - READ UNCOMMITTED en un procedimiento que escribe y borra. Armaba las
        temporales con datos sin confirmar y despues borraba el origen.

   B7 - Seis tablas quedaban huerfanas (flujos de estados, areas, aprobaciones y
        snippets). Ahora se mueven las once.

   B8 - Los cuatro INSERT secundarios no listaban columnas: cualquier columna
        nueva rompia el movimiento. Ya no hay INSERT secundarios.

   B9 - (script 116) "The UPDATE statement conflicted with the REFERENCE constraint
        FK_ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES_APLICACIONES_OPCIONES_BOTONES".
        Varias dependientes son a la vez HIJAS de una tabla (APLICACIONES_OPCIONES)
        y PADRES de otra: APLICACIONES_OPCIONES_BOTONES es padre de
        ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES, SNIPPETS, los flujos de estados
        y los reportes por boton; ROLES_USUARIOS_APLICACIONES_OPCIONES es padre de
        ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES; y asi con los flujos. Cambiar
        la clave del padre mientras el hijo todavia apunta a la vieja viola la FK, y
        cambiar la del hijo primero tambien (la nueva del padre aun no existe). Con
        cualquier opcion que tuviera botones con permisos, mover fallaba. Ahora, DENTRO
        de la transaccion, esas claves foraneas entre dependientes se suspenden, se
        repuntan las claves de todas las tablas y se vuelven a activar WITH CHECK: la
        base valida que quedo todo coherente y, si algo no cuadra, se deshace todo
        (el DDL es transaccional). Requiere permiso ALTER sobre esas tablas.

   B11 - (script 116) Al mover una opcion a OTRA APLICACION, los permisos por rol
        (ROLES_USUARIOS_APLICACIONES_OPCIONES) pasan a la aplicacion nueva y su clave
        foranea FK_ROLES_USUARIOS_APLICACIONES_OPCIONES_ROLES_USUARIO_APLICACIONES exige
        que el rol tenga fila en ROLES_USUARIO_APLICACIONES para esa aplicacion. Si no
        la tenia, el UPDATE fallaba. Ahora se crean las filas que falten (una por rol y
        aplicacion nueva), copiando el FLG_ACCESO_PERMITIDO que el rol tenia en la
        aplicacion de origen: el rol conserva el mismo acceso a la opcion que movio.

   B10 - (script 116) Se movian once tablas pero REPORTES.OPCIONES_BOTONES_REPORTES y
        ENTORNO.NOTIFICACIONES tambien dependen de la opcion o de sus botones y no se
        repuntaban: los reportes asignados a un boton se perdian o impedian el movimiento.


   COMO FUNCIONA AHORA
   ===================
   1. Valida y rechaza antes de tocar nada.
   2. Arma un MAPA viejo -> nuevo del subarbol, con la profundidad real.
   3. Asigna los codigos de arriba hacia abajo: el padre nuevo sale del mapa y el
      correlativo mira la tabla REAL del destino.
   4. Inserta las filas nuevas, repunta las diez dependientes con UPDATE, y recien
      entonces borra las viejas. Ese orden funciona haya o no claves foraneas
      declaradas: durante el repunte conviven la fila vieja y la nueva.

   El UPDATE de las dependientes no lista columnas: solo toca la clave. Eso las
   deja inmunes a cualquier columna que se agregue en el futuro, que es lo que
   venia rompiendo esto.

   dbo.FNC_ObtenerSiguienteCorrelativo se llama EXACTAMENTE igual que antes, con
   el mismo respaldo 'padre + 00'. La generacion de codigos no se toco: lo que
   estaba mal era donde y cuando se llamaba.

   B12 - (correccion posterior) dbo.FNC_ObtenerSiguienteCorrelativo(ultimo, 2) devuelve SOLO
        el sufijo de 2 digitos incrementado ('0200' -> '01'), no el codigo completo. La version
        anterior de este script usaba ese resultado como codigo y, cuando la carpeta destino
        ya tenia hijos, intentaba insertar '01' (o '06'...) en vez de '0201': error
        "Violation of PRIMARY KEY ... PK_APLICACIONES_OPCIONES_1 ... (00050, 01)", o peor, una
        opcion con un codigo que no cuelga de su padre. Ahora el codigo es padre + sufijo.
   ============================================================================ */

CREATE OR ALTER PROCEDURE [dbo].[PROC_SEGURIDAD_OPCIONES_MOVE]
        @COD_APLICACION                 COD_APLICACION,
        @COD_OPCION_APLICACION          COD_OPCION_APLICACION,
        @COD_APLICACION_DESTINO         COD_APLICACION,
        @COD_OPCION_APLICACION_DESTINO  COD_OPCION_APLICACION,
        @COD_USUARIO                    COD_USUARIO,
        @COD_ESTACION                   COD_ESTACION
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
-- READ COMMITTED y no READ UNCOMMITTED: este procedimiento ESCRIBE y BORRA. Leer
-- datos sin confirmar para despues borrar el origen es perder datos (B6).
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN

    DECLARE @FEC_REGISTRO FEC_DATE_TIME = GETDATE();

    BEGIN TRY

        /* ====================================================================
           1 - VALIDACIONES

           Antes de abrir la transaccion y antes de tocar una sola fila. Si algo
           no cuadra se lanza un error legible: el servicio de la API ya lo
           captura y lo devuelve como mensaje a la pantalla.

           La cuarta es la que importa: el dialogo permite elegir como destino
           una carpeta que esta DENTRO de la que se esta moviendo, y eso deja el
           arbol en un ciclo del que no se sale.
           ==================================================================== */

        IF NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES
                        WHERE COD_APLICACION        = @COD_APLICACION
                          AND COD_OPCION_APLICACION = @COD_OPCION_APLICACION)
            BEGIN
                ;THROW 51001, 'La opcion que se quiere mover no existe.', 1;
            END

        IF NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES
                        WHERE COD_APLICACION        = @COD_APLICACION_DESTINO
                          AND COD_OPCION_APLICACION = @COD_OPCION_APLICACION_DESTINO)
            BEGIN
                ;THROW 51002, 'La carpeta de destino no existe.', 1;
            END

        IF NOT EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES
                        WHERE COD_APLICACION             = @COD_APLICACION_DESTINO
                          AND COD_OPCION_APLICACION      = @COD_OPCION_APLICACION_DESTINO
                          AND TRIM(COD_TIPO_OPCION_APLICACION) = 'CRP')
            BEGIN
                ;THROW 51003, 'El destino no es una carpeta. Una opcion solo puede colgar de una carpeta.', 1;
            END

        -- El codigo de una opcion contiene el de su padre como prefijo, asi que
        -- "el destino desciende del origen" es exactamente "el codigo del destino
        -- empieza con el del origen". Este LIKE cubre tambien el caso de mover una
        -- opcion sobre si misma.
        IF  @COD_APLICACION_DESTINO = @COD_APLICACION
        AND @COD_OPCION_APLICACION_DESTINO LIKE TRIM(@COD_OPCION_APLICACION) + '%'
            BEGIN
                ;THROW 51004, 'No se puede mover una carpeta dentro de si misma ni de una de sus subcarpetas.', 1;
            END

        -- Mover al lugar donde ya esta no es un error, pero tampoco tiene sentido
        -- hacerlo: renumeraria todo el subarbol sin cambiar nada de sitio.
        IF EXISTS (SELECT 1 FROM SEGURIDAD.APLICACIONES_OPCIONES
                    WHERE COD_APLICACION              = @COD_APLICACION
                      AND COD_OPCION_APLICACION       = @COD_OPCION_APLICACION
                      AND COD_APLICACION              = @COD_APLICACION_DESTINO
                      AND TRIM(ISNULL(COD_OPCION_APLICACION_PADRE,'')) = TRIM(@COD_OPCION_APLICACION_DESTINO))
            BEGIN
                ;THROW 51005, 'La opcion ya esta en esa carpeta.', 1;
            END


        BEGIN TRANSACTION;

        /* ====================================================================
           2 - EL MAPA DEL SUBARBOL

           La profundidad sale de recorrer COD_OPCION_APLICACION_PADRE de verdad,
           no de una cuenta sobre la longitud de la cadena mezclada con la del
           padre destino, que era lo que hacia la version anterior y no era la
           profundidad de nada.

           ORDEN garantiza que un padre siempre se procese antes que sus hijas:
           es lo que permite que el codigo nuevo de la hija se derive del codigo
           nuevo del padre.
           ==================================================================== */

        ;WITH ARBOL AS (
            SELECT  O.COD_APLICACION,
                    O.COD_OPCION_APLICACION,
                    O.COD_OPCION_APLICACION_PADRE,
                    NIVEL = 0
              FROM  SEGURIDAD.APLICACIONES_OPCIONES O
             WHERE  O.COD_APLICACION        = @COD_APLICACION
               AND  O.COD_OPCION_APLICACION = @COD_OPCION_APLICACION
            UNION ALL
            SELECT  H.COD_APLICACION,
                    H.COD_OPCION_APLICACION,
                    H.COD_OPCION_APLICACION_PADRE,
                    A.NIVEL + 1
              FROM  SEGURIDAD.APLICACIONES_OPCIONES H
              JOIN  ARBOL A
                ON  H.COD_APLICACION              = A.COD_APLICACION
               AND  H.COD_OPCION_APLICACION_PADRE = A.COD_OPCION_APLICACION
        )
        SELECT  ORDEN = CAST(ROW_NUMBER() OVER (ORDER BY NIVEL, COD_OPCION_APLICACION) AS INT),
                NIVEL,
                COD_APLICACION,
                COD_OPCION_APLICACION,
                COD_OPCION_APLICACION_PADRE,
                COD_APLICACION_NUEVO              = CAST(@COD_APLICACION_DESTINO AS NVARCHAR(5)),
                COD_OPCION_APLICACION_NUEVO       = CAST(NULL AS NVARCHAR(30)),
                COD_OPCION_APLICACION_PADRE_NUEVO = CAST(NULL AS NVARCHAR(30))
          INTO  #MAPA
          FROM  ARBOL
        OPTION (MAXRECURSION 100);


        /* ====================================================================
           3 - ASIGNACION DE CODIGOS, DE ARRIBA HACIA ABAJO

           Aca estaban B1 a B4, y los cuatro se resuelven por lo mismo: el padre
           nuevo se LEE DEL MAPA (no de una variable que se va pisando) y el
           ultimo hermano se busca en la TABLA REAL del destino (no en la
           temporal, y no comparando origen contra destino).
           ==================================================================== */

        DECLARE @i INT = 1;
        DECLARE @n INT = (SELECT COUNT(*) FROM #MAPA);
        DECLARE @PADRE_VIEJO NVARCHAR(30);
        DECLARE @PADRE_NUEVO NVARCHAR(30);
        DECLARE @ULTIMO      NVARCHAR(30);
        DECLARE @NUEVO       NVARCHAR(30);

        WHILE @i <= @n
        BEGIN
            SELECT  @PADRE_VIEJO = COD_OPCION_APLICACION_PADRE
              FROM  #MAPA
             WHERE  ORDEN = @i;

            -- Si su padre esta en el mapa, el padre nuevo es el que ya se le
            -- asigno. Si no esta, esta es la raiz del subarbol y su padre nuevo
            -- es la carpeta de destino elegida.
            SET @PADRE_NUEVO = NULL;
            SELECT  @PADRE_NUEVO = COD_OPCION_APLICACION_NUEVO
              FROM  #MAPA
             WHERE  COD_OPCION_APLICACION = @PADRE_VIEJO;

            IF @PADRE_NUEVO IS NULL
                SET @PADRE_NUEVO = @COD_OPCION_APLICACION_DESTINO;

            -- El ultimo hermano: los que YA EXISTEN en el destino, mas los que
            -- este mismo movimiento acaba de asignar bajo ese padre. Sin la
            -- segunda mitad, dos hermanas del subarbol recibirian el mismo codigo.
            SELECT  @ULTIMO = MAX(C)
              FROM  (
                    SELECT C = COD_OPCION_APLICACION
                      FROM SEGURIDAD.APLICACIONES_OPCIONES
                     WHERE COD_APLICACION = @COD_APLICACION_DESTINO
                       AND TRIM(ISNULL(COD_OPCION_APLICACION_PADRE,'')) = TRIM(@PADRE_NUEVO)
                    UNION ALL
                    SELECT C = COD_OPCION_APLICACION_NUEVO
                      FROM #MAPA
                     WHERE COD_OPCION_APLICACION_PADRE_NUEVO = @PADRE_NUEVO
                       AND COD_OPCION_APLICACION_NUEVO IS NOT NULL
                    ) X;

            -- Misma generacion de codigos que antes, sin cambios.
            SET @NUEVO = CASE WHEN @ULTIMO IS NULL
                              THEN TRIM(@PADRE_NUEVO) + '00'
                              ELSE TRIM(@PADRE_NUEVO) + dbo.FNC_ObtenerSiguienteCorrelativo(@ULTIMO, 2)
                         END;

            UPDATE  #MAPA
               SET  COD_OPCION_APLICACION_NUEVO       = @NUEVO,
                    COD_OPCION_APLICACION_PADRE_NUEVO = @PADRE_NUEVO
             WHERE  ORDEN = @i;

            SET @i += 1;
        END

        -- Red de seguridad barata: si la generacion de codigos produjera un
        -- duplicado, es mejor enterarse aca que por una violacion de clave
        -- primaria tres statements mas abajo.
        IF EXISTS (SELECT 1 FROM #MAPA
                   GROUP BY COD_APLICACION_NUEVO, COD_OPCION_APLICACION_NUEVO
                   HAVING COUNT(*) > 1)
            BEGIN
                ;THROW 51006, 'La generacion de codigos produjo duplicados. No se movio nada.', 1;
            END


        /* ====================================================================
           4 - LAS FILAS NUEVAS

           Conviven con las viejas mientras se repuntan las dependientes. Es lo
           que hace que el orden funcione haya o no claves foraneas declaradas.

           La lista de columnas va explicita a proposito, igual que antes: sin
           ella el INSERT depende del orden fisico de la tabla, y cualquier
           columna nueva rompe el movimiento con un error que aparece lejos del
           cambio que lo causo.

           FEC_REGISTRO y COD_USUARIO_REGISTRO se conservan del original: mover
           una opcion no es volver a crearla. Lo que se sella con el usuario que
           movio es la actualizacion.

           DES_OBJETO viaja con la opcion: es la entidad que administra, y de ella
           depende el permiso en la API. Si no viajara, la opcion movida quedaria
           sin permisos hasta que alguien lo notara.
           ==================================================================== */

        INSERT INTO SEGURIDAD.APLICACIONES_OPCIONES
                (COD_APLICACION, COD_OPCION_APLICACION, COD_OPCION_APLICACION_PADRE,
                 DES_OPCION_APLICACION, COD_TIPO_OPCION_APLICACION, DES_FORMULARIO,
                 DES_PARAMETRO, FLG_EXIGE_PASSWORD, FLG_TECLADO_VIRTUAL, IMG_ICONO,
                 DES_BACKCOLOR, DES_FORECOLOR, DES_OBJETO,
                 COD_TIPO_ESTADO, COD_ESTADO,
                 COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO, FEC_REGISTRO,
                 COD_USUARIO_ACTUALIZACION, COD_ESTACION_ACTUALIZACION, FEC_ACTUALIZACION)
        SELECT   M.COD_APLICACION_NUEVO, M.COD_OPCION_APLICACION_NUEVO, M.COD_OPCION_APLICACION_PADRE_NUEVO,
                 O.DES_OPCION_APLICACION, O.COD_TIPO_OPCION_APLICACION, O.DES_FORMULARIO,
                 O.DES_PARAMETRO, O.FLG_EXIGE_PASSWORD, O.FLG_TECLADO_VIRTUAL, O.IMG_ICONO,
                 O.DES_BACKCOLOR, O.DES_FORECOLOR, O.DES_OBJETO,
                 O.COD_TIPO_ESTADO, O.COD_ESTADO,
                 O.COD_USUARIO_REGISTRO, O.COD_ESTACION_REGISTRO, O.FEC_REGISTRO,
                 @COD_USUARIO, @COD_ESTACION, @FEC_REGISTRO
          FROM   #MAPA M
          JOIN   SEGURIDAD.APLICACIONES_OPCIONES O
            ON   O.COD_APLICACION        = M.COD_APLICACION
           AND   O.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;


        /* ====================================================================
           5 - REPUNTAR LAS DEPENDIENTES

           Todas llevan COD_APLICACION + COD_OPCION_APLICACION como columnas
           lideres, asi que el mismo UPDATE sirve para las once tablas.

           NO se listan columnas ni se copian filas: solo se cambia la clave. Por
           eso esto no se vuelve a romper cuando alguien agregue una columna, que
           era el problema de fondo del procedimiento anterior.

           El IF OBJECT_ID esta para que el movimiento no falle en una instalacion
           donde algun modulo no este presente.
           ==================================================================== */

        -- B9: las claves foraneas cuyo PADRE es una de las dependientes (botones, permisos por rol, flujos de estados)
        -- se suspenden mientras se repuntan las claves; se reactivan con WITH CHECK al terminar.
        CREATE TABLE #FKS (ESQUEMA SYSNAME NOT NULL, TABLA SYSNAME NOT NULL, FK SYSNAME NOT NULL);
        INSERT  #FKS (ESQUEMA, TABLA, FK)
        SELECT  OBJECT_SCHEMA_NAME(F.parent_object_id), OBJECT_NAME(F.parent_object_id), F.name
          FROM  sys.foreign_keys F
         WHERE  F.is_disabled = 0
           AND  F.referenced_object_id IN (OBJECT_ID('SEGURIDAD.APLICACIONES_OPCIONES_BOTONES'),
                                           OBJECT_ID('SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES'),
                                           OBJECT_ID('ESTANDAR.OPCIONES_PROCESOS_ESTADOS'),
                                           OBJECT_ID('ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS'));

        DECLARE @DDL NVARCHAR(MAX) = N'';
        SELECT  @DDL += N'ALTER TABLE ' + QUOTENAME(ESQUEMA) + N'.' + QUOTENAME(TABLA) + N' NOCHECK CONSTRAINT ' + QUOTENAME(FK) + N';' + CHAR(10) FROM #FKS;
        EXEC sp_executesql @DDL;

        -- Seguridad
        UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
          FROM  SEGURIDAD.APLICACIONES_OPCIONES_BOTONES T
          JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        -- B11: al cambiar de aplicacion, cada rol que tenga permisos sobre las opciones movidas necesita su fila en
        -- ROLES_USUARIO_APLICACIONES para la aplicacion nueva (la clave foranea la exige). Se crean las que falten,
        -- con el mismo acceso que el rol tenia en la aplicacion de origen.
        INSERT  SEGURIDAD.ROLES_USUARIO_APLICACIONES
                (COD_ROL_USUARIO, COD_APLICACION, FLG_ACCESO_PERMITIDO,
                 COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO, FEC_REGISTRO,
                 COD_USUARIO_ACTUALIZACION, COD_ESTACION_ACTUALIZACION, FEC_ACTUALIZACION)
        SELECT  X.COD_ROL_USUARIO, X.COD_APLICACION_NUEVO, X.FLG_ACCESO_PERMITIDO,
                @COD_USUARIO, @COD_ESTACION, @FEC_REGISTRO, @COD_USUARIO, @COD_ESTACION, @FEC_REGISTRO
          FROM (SELECT  T.COD_ROL_USUARIO, M.COD_APLICACION_NUEVO, FLG_ACCESO_PERMITIDO = MAX(CAST(ISNULL(RA.FLG_ACCESO_PERMITIDO, 0) AS INT))
                  FROM  SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES T
                  JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION
             LEFT JOIN  SEGURIDAD.ROLES_USUARIO_APLICACIONES RA ON RA.COD_ROL_USUARIO = T.COD_ROL_USUARIO AND RA.COD_APLICACION = T.COD_APLICACION
                 WHERE  M.COD_APLICACION_NUEVO <> M.COD_APLICACION
                 GROUP  BY T.COD_ROL_USUARIO, M.COD_APLICACION_NUEVO) X
         WHERE  NOT EXISTS (SELECT 1 FROM SEGURIDAD.ROLES_USUARIO_APLICACIONES E
                             WHERE E.COD_ROL_USUARIO = X.COD_ROL_USUARIO AND E.COD_APLICACION = X.COD_APLICACION_NUEVO);

        UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
          FROM  SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES T
          JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
          FROM  SEGURIDAD.ROLES_USUARIOS_APLICACIONES_OPCIONES_BOTONES T
          JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
          FROM  SEGURIDAD.USUARIOS_APLICACIONES_OPCIONES_FAVORITOS T
          JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        -- Flujos de estados (estas tres faltaban: la configuracion se perdia)
        IF OBJECT_ID('ESTANDAR.OPCIONES_PROCESOS_ESTADOS') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  ESTANDAR.OPCIONES_PROCESOS_ESTADOS T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        IF OBJECT_ID('ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        IF OBJECT_ID('ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS_DEPENDENCIA') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  ESTANDAR.OPCIONES_PROCESOS_ESTADOS_FLUJOS_DEPENDENCIA T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        -- Areas, aprobaciones y snippets (tambien faltaban)
        IF OBJECT_ID('ESTANDAR.APLICACIONES_OPCIONES_AREAS') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  ESTANDAR.APLICACIONES_OPCIONES_AREAS T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        IF OBJECT_ID('ENTORNO.APLICACIONES_OPCIONES_APROBACIONES') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  ENTORNO.APLICACIONES_OPCIONES_APROBACIONES T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        IF OBJECT_ID('EXTERNO.SNIPPETS') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  EXTERNO.SNIPPETS T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        -- B10: reportes asignados a un boton de la opcion y notificaciones de la opcion
        IF OBJECT_ID('REPORTES.OPCIONES_BOTONES_REPORTES') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  REPORTES.OPCIONES_BOTONES_REPORTES T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        IF OBJECT_ID('ENTORNO.NOTIFICACIONES') IS NOT NULL
            UPDATE  T SET T.COD_APLICACION = M.COD_APLICACION_NUEVO, T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION_NUEVO
              FROM  ENTORNO.NOTIFICACIONES T
              JOIN  #MAPA M ON T.COD_APLICACION = M.COD_APLICACION AND T.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        -- B9: se reactivan las claves foraneas suspendidas, VALIDANDO los datos (si algo quedo incoherente falla y se deshace todo)
        SET @DDL = N'';
        SELECT  @DDL += N'ALTER TABLE ' + QUOTENAME(ESQUEMA) + N'.' + QUOTENAME(TABLA) + N' WITH CHECK CHECK CONSTRAINT ' + QUOTENAME(FK) + N';' + CHAR(10) FROM #FKS;
        EXEC sp_executesql @DDL;
        DROP TABLE #FKS;


        /* ====================================================================
           6 - BORRAR LAS FILAS VIEJAS

           Recien ahora, cuando ya nadie las apunta. Un solo DELETE contra el
           mapa: las claves foraneas autorreferentes se validan al terminar el
           statement, asi que el subarbol entero sale de una.
           ==================================================================== */

        DELETE  O
          FROM  SEGURIDAD.APLICACIONES_OPCIONES O
          JOIN  #MAPA M
            ON  O.COD_APLICACION        = M.COD_APLICACION
           AND  O.COD_OPCION_APLICACION = M.COD_OPCION_APLICACION;

        DROP TABLE #MAPA;

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH

        -- CON BEGIN/END. En la version anterior faltaban, asi que el ROLLBACK
        -- corria siempre: con XACT_ABORT la transaccion ya venia deshecha,
        -- @@TRANCOUNT era 0, y ese ROLLBACK lanzaba el error 3903 que reemplazaba
        -- al error real. Se perdia la causa justo cuando mas falta hacia.
        IF @@TRANCOUNT > 0
        BEGIN
            ROLLBACK TRANSACTION;
        END

        -- THROW a secas: el error sale tal cual, con su numero y su mensaje. El
        -- servicio de la API lo captura y lo muestra en pantalla.
        --
        -- El ';' suelto de la linea de abajo NO sobra: T-SQL exige que la sentencia
        -- anterior a un THROW termine en punto y coma, y aca la anterior es el END
        -- del IF, que no lleva. Un ';' solo es una sentencia vacia y cumple la regla.
        ;THROW;

    END CATCH
END
GO
