#!/usr/bin/env python3
"""Genera SQL/119_OPERACIONES_CATALOGOS.sql (etapa O1 de Operaciones y tiempos estandar).

Cuatro catalogos nuevos con el molde estandar del sistema (tabla con tipos de usuario, estado ESTANDAR.ESTADOS, auditoria, procedimientos
SHOWALL / SHOWBYID / SHOWCOMBOX / SEARCH / INSERT / UPDATE / DELETE) y los datos iniciales de confeccion.
Uso:  python3 gen_operaciones_cat.py > ../119_OPERACIONES_CATALOGOS.sql
"""
import sys

# (esquema, tabla, [clave], [(col, udt, null?)], descripcion, [seed rows])
CATS = [
    dict(sch='INGENIERIA', tab='CATEGORIAS_OCUPACIONALES', key=[('COD_CATEGORIA_OCUPACIONAL', 'COD_CATEGORIA_OCUPACIONAL')],
         cols=[('DES_CATEGORIA_OCUPACIONAL', 'DES_MEDIUM', False), ('DES_CRITERIO', 'DES_2XL', True), ('NUM_ORDEN', 'NUM_SECUENCIA', False)],
         txt=['COD_CATEGORIA_OCUPACIONAL', 'DES_CATEGORIA_OCUPACIONAL', 'DES_CRITERIO'],
         seed=[("N'A'", "N'ESPECIALIZADO'", "N'Operacion critica o de precision: pegar cuello, ojales, punos, tela delicada'", '1'),
               ("N'B'", "N'INTERMEDIO'", "N'Armado con guia o tolerancia media: unir hombros, cerrar costados, pegar manga'", '2'),
               ("N'C'", "N'BASICO'", "N'Costura recta simple o dobladillo corrido'", '3'),
               ("N'D'", "N'AUXILIAR'", "N'Sin maquina o de apoyo: remate, etiquetado, doblado, embolsado'", '4')]),
    dict(sch='INGENIERIA', tab='TIPOS_MAQUINA', key=[('COD_TIPO_MAQUINA', 'COD_TIPO_MAQUINA')],
         cols=[('DES_TIPO_MAQUINA', 'DES_MEDIUM', False), ('FLG_REQUIERE_MAQUINA', 'FLG_LOGICO', False)],
         txt=['COD_TIPO_MAQUINA', 'DES_TIPO_MAQUINA'],
         seed=[("N'SINMQ'", "N'SIN MAQUINA (MANUAL)'", '0'), ("N'RECT1'", "N'RECTA 1 AGUJA'", '1'), ("N'RECT2'", "N'RECTA 2 AGUJAS'", '1'),
               ("N'REMA4'", "N'REMALLADORA 4 HILOS'", '1'), ("N'REMA5'", "N'REMALLADORA 5 HILOS (SEGURIDAD)'", '1'), ("N'RECUB'", "N'RECUBRIDORA'", '1'),
               ("N'COLLA'", "N'COLLARIN'", '1'), ("N'OJALA'", "N'OJALADORA'", '1'), ("N'BOTON'", "N'BOTONERA'", '1'), ("N'PRESI'", "N'PRESILLADORA'", '1'),
               ("N'CORTV'", "N'CORTADORA VERTICAL'", '1'), ("N'TENDD'", "N'TENDEDORA'", '1'), ("N'PLNCV'", "N'PLANCHA DE VAPOR'", '1'),
               ("N'FUSIO'", "N'FUSIONADORA'", '1'), ("N'ESTMP'", "N'ESTAMPADORA'", '1'), ("N'BORDD'", "N'BORDADORA'", '1')]),
    dict(sch='INGENIERIA', tab='METODOS_TIEMPO', key=[('COD_METODO_TIEMPO', 'COD_METODO_TIEMPO')],
         cols=[('DES_METODO_TIEMPO', 'DES_MEDIUM', False)],
         txt=['COD_METODO_TIEMPO', 'DES_METODO_TIEMPO'],
         seed=[("N'CRONO'", "N'CRONOMETRAJE'"), ("N'MTM'", "N'TIEMPOS PREDETERMINADOS MTM'"), ("N'MOST'", "N'MOST'"),
               ("N'ESTIM'", "N'ESTIMADO'"), ("N'HISTO'", "N'PROMEDIO DE PRODUCCION REAL'")]),
    dict(sch='PRODUCCION', tab='TIPOS_DISTRIBUCION_LINEA', key=[('COD_TIPO_DISTRIBUCION', 'COD_TIPO_DISTRIBUCION')],
         cols=[('DES_TIPO_DISTRIBUCION', 'DES_MEDIUM', False), ('COD_REGLA_CICLO', 'COD_REGLA_CICLO', False),
               ('FLG_FLUJO_UNITARIO', 'FLG_LOGICO', False), ('FLG_REQUIERE_PRECEDENCIA', 'FLG_LOGICO', False)],
         txt=['COD_TIPO_DISTRIBUCION', 'DES_TIPO_DISTRIBUCION', 'COD_REGLA_CICLO'],
         seed=[("N'LIN'", "N'LINEAL'", "N'MAX_PUESTO'", '0', '1'), ("N'MOD'", "N'MODULAR'", "N'SUMA_OPERARIOS'", '1', '1'),
               ("N'CIR'", "N'CIRCULAR O EN U'", "N'SUMA_OPERARIOS'", '1', '1'), ("N'EFI'", "N'ESTACION FIJA'", "N'SUMA_OPERARIOS'", '0', '0')]),
]
UDTS = [('COD_CATEGORIA_OCUPACIONAL', 'NVARCHAR(3)'), ('COD_TIPO_MAQUINA', 'NVARCHAR(5)'), ('COD_METODO_TIEMPO', 'NVARCHAR(5)'),
        ('COD_TIPO_DISTRIBUCION', 'NVARCHAR(3)'), ('COD_REGLA_CICLO', 'NVARCHAR(15)')]
# familias nuevas de tipo de operacion (confeccion): codigo, descripcion, clase, categoria, control de calidad
TIPOS_OP = [('UNPZA', 'UNION DE PIEZAS', 'MAQUI', 'PRD'), ('DOBLD', 'DOBLADILLADO', 'MAQUI', 'PRD'), ('RCBRM', 'RECUBIERTO Y REMALLADO', 'MAQUI', 'PRD'),
            ('BOLPR', 'BOLSILLOS Y PRETINAS', 'MAQUI', 'PRD'), ('ETIQT', 'ETIQUETADO', 'MANUA', 'PRD'), ('REMLP', 'REMATE Y LIMPIEZA', 'MANUA', 'PRD'),
            ('ESTBR', 'ESTAMPADO Y BORDADO', 'MAQUI', 'PRD'), ('FUSNA', 'FUSIONADO DE ENTRETELA', 'MAQUI', 'PRD')]

o = []
w = o.append


def prefix(c):
    return 'PROC_%s_%s' % (c['sch'], c['tab'])


def allcols(c):
    return [k for k in c['key']] + [(n, u, nl) for (n, u, nl) in c['cols']]


def sel(c, a='a'):
    cs = [n for n, _ in c['key']] + [n for n, _, _ in c['cols']] + ['COD_TIPO_ESTADO', 'COD_ESTADO', 'COD_USUARIO_REGISTRO', 'COD_ESTACION_REGISTRO',
                                                                      'FEC_REGISTRO', 'COD_USUARIO_ACTUALIZACION', 'COD_ESTACION_ACTUALIZACION', 'FEC_ACTUALIZACION']
    return ',\n        '.join('%s.[%s]' % (a, x) for x in cs) + ",\n        e.[DES_BACKCOLOR] AS [DES_BACKCOLOR],\n        e.[DES_ESTADO] AS [DES_ESTADO],\n        e.[DES_FORECOLOR] AS [DES_FORECOLOR]"


def frm(c):
    return ('FROM [%s].[%s] a\n    LEFT JOIN [ESTANDAR].[ESTADOS] e ON a.[COD_TIPO_ESTADO] = e.[COD_TIPO_ESTADO] AND a.[COD_ESTADO] = e.[COD_ESTADO]' % (c['sch'], c['tab']))


w('''/* =====================================================================
   119_OPERACIONES_CATALOGOS.sql
   Operaciones y tiempos estandar - ETAPA O1: catalogos base.

   Crea cuatro catalogos nuevos (todos con tipos de usuario, estado del sistema y auditoria) y sus procedimientos estandar
   (SHOWALL, SHOWBYID, SHOWCOMBOX, SEARCH, INSERT, UPDATE, DELETE):
     INGENIERIA.CATEGORIAS_OCUPACIONALES   categoria A, B, C, D de la operacion (el personal tendra la suya en la etapa O5)
     INGENIERIA.TIPOS_MAQUINA              recurso con que se hace la operacion (o "sin maquina")
     INGENIERIA.METODOS_TIEMPO             como se obtuvo un tiempo (cronometraje, MTM, estimado...)
     PRODUCCION.TIPOS_DISTRIBUCION_LINEA   disposicion de una linea (lineal, modular, circular, estacion fija) con su regla de ciclo
   Agrega PRODUCCION.PROCESOS_LINEAS.COD_TIPO_DISTRIBUCION_DEFECTO (opcional) y las familias nuevas de PLANEAMIENTO.TIPOS_OPERACION_PRODUCCION
   que faltan para desglosar una prenda (union de piezas, dobladillado, recubierto, bolsillos, etiquetado, remate, estampado, fusionado).

   Los datos iniciales solo se agregan si faltan (puedes poner @CARGAR_DATOS = 0 mas abajo para crear solo la estructura).
   Es idempotente. HAGA COPIA DE SEGURIDAD ANTES DE EJECUTAR. No modifica ninguna fila existente.
   ===================================================================== */
SET NOCOUNT ON;
GO

/* ---------- 1. Tipos de usuario ---------- */''')
for n, b in UDTS:
    w("IF TYPE_ID(N'dbo.%s') IS NULL CREATE TYPE dbo.%s FROM %s NOT NULL;" % (n, n, b))
w('GO\n')

w('/* ---------- 2. Tablas ---------- */')
for c in CATS:
    t = '%s.%s' % (c['sch'], c['tab'])
    w("IF OBJECT_ID(N'%s', N'U') IS NULL\nBEGIN\n    CREATE TABLE %s\n    (" % (t, t))
    for n, u in c['key']:
        w('        %-34s %-30s NOT NULL,' % (n, u))
    for n, u, nl in c['cols']:
        w('        %-34s %-30s %s,' % (n, u, 'NULL' if nl else 'NOT NULL'))
    w('''        COD_TIPO_ESTADO                    COD_TIPO_ESTADO               NOT NULL CONSTRAINT DF_%(t)s_TE DEFAULT (54),
        COD_ESTADO                         COD_ESTADO                    NOT NULL CONSTRAINT DF_%(t)s_ES DEFAULT (0),
        COD_USUARIO_REGISTRO               COD_USUARIO                   NULL,
        COD_ESTACION_REGISTRO              COD_ESTACION                  NULL,
        FEC_REGISTRO                       FEC_DATE_TIME                 NULL,
        COD_USUARIO_ACTUALIZACION          COD_USUARIO                   NULL,
        COD_ESTACION_ACTUALIZACION         COD_ESTACION                  NULL,
        FEC_ACTUALIZACION                  FEC_DATE_TIME                 NULL,
        CONSTRAINT PK_%(t)s PRIMARY KEY (%(k)s),
        CONSTRAINT FK_%(t)s_ESTADOS FOREIGN KEY (COD_TIPO_ESTADO, COD_ESTADO) REFERENCES ESTANDAR.ESTADOS (COD_TIPO_ESTADO, COD_ESTADO)%(ck)s
    );
    PRINT N'tabla %(f)s creada';
END
ELSE PRINT N'tabla %(f)s ya existia';
GO
''' % dict(t=c['tab'], k=', '.join(n for n, _ in c['key']), f=t,
           ck=(",\n        CONSTRAINT CK_%s_REGLA CHECK (COD_REGLA_CICLO IN (N'MAX_PUESTO', N'SUMA_OPERARIOS'))" % c['tab']) if c['tab'] == 'TIPOS_DISTRIBUCION_LINEA' else ''))

w('''/* ---------- 3. Disposicion por defecto de la linea ---------- */
IF COL_LENGTH(N'PRODUCCION.PROCESOS_LINEAS', N'COD_TIPO_DISTRIBUCION_DEFECTO') IS NULL
BEGIN
    ALTER TABLE PRODUCCION.PROCESOS_LINEAS ADD COD_TIPO_DISTRIBUCION_DEFECTO COD_TIPO_DISTRIBUCION NULL;
    ALTER TABLE PRODUCCION.PROCESOS_LINEAS ADD CONSTRAINT FK_PROCESOS_LINEAS_DISTRIBUCION FOREIGN KEY (COD_TIPO_DISTRIBUCION_DEFECTO) REFERENCES PRODUCCION.TIPOS_DISTRIBUCION_LINEA (COD_TIPO_DISTRIBUCION);
    PRINT N'columna COD_TIPO_DISTRIBUCION_DEFECTO agregada a PRODUCCION.PROCESOS_LINEAS';
END
GO
''')

w('/* ---------- 4. Procedimientos ---------- */')
for c in CATS:
    p = prefix(c)
    kp = ',\n    '.join('@%s %s' % (n, u) for n, u in c['key'])
    kw = ' AND '.join('a.[%s] = @%s' % (n, n) for n, _ in c['key'])
    kw2 = ' AND '.join('[%s] = @%s' % (n, n) for n, _ in c['key'])
    like = '\n         OR '.join("a.[%s] LIKE '%%' + LTRIM(RTRIM(@SEARCH)) + '%%'" % n for n in c['txt']) + "\n         OR e.[DES_ESTADO] LIKE '%' + LTRIM(RTRIM(@SEARCH)) + '%'"
    w('''CREATE OR ALTER PROCEDURE dbo.%(p)s_SHOWALL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        %(sel)s
    %(frm)s
    ORDER BY %(ord)s;
END
GO
CREATE OR ALTER PROCEDURE dbo.%(p)s_SHOWBYID
    %(kp)s
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        %(sel)s
    %(frm)s
    WHERE %(kw)s;
END
GO
CREATE OR ALTER PROCEDURE dbo.%(p)s_SHOWCOMBOX
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        %(sel)s
    %(frm)s
    WHERE e.COD_ESTADO_ALIAS IN ('ACT')
    ORDER BY %(ord)s;
END
GO
CREATE OR ALTER PROCEDURE dbo.%(p)s_SEARCH
    @SEARCH DES_TEXTO
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        %(sel)s
    %(frm)s
    WHERE (%(like)s)
    ORDER BY %(ord)s;
END
GO''' % dict(p=p, sel=sel(c), frm=frm(c), kp=kp, kw=kw, like=like,
             ord=('a.NUM_ORDEN, a.' + c['key'][0][0]) if any(n == 'NUM_ORDEN' for n, _, _ in c['cols']) else 'a.' + c['key'][0][0]))
    # INSERT / UPDATE
    params = ',\n    '.join(['@%s %s' % (n, u) for n, u in c['key']] + ['@%s %s%s' % (n, u, ' = NULL' if nl else '') for n, u, nl in c['cols']] +
                            ['@COD_TIPO_ESTADO COD_TIPO_ESTADO = NULL', '@COD_ESTADO COD_ESTADO = NULL', '@COD_USUARIO_REGISTRO COD_USUARIO', '@COD_ESTACION_REGISTRO COD_ESTACION'])
    ins_cols = [n for n, _ in c['key']] + [n for n, _, _ in c['cols']]
    w('''CREATE OR ALTER PROCEDURE dbo.%(p)s_INSERT
    %(params)s
AS
SET NOCOUNT ON
SET XACT_ABORT ON
BEGIN
    DECLARE @FEC_REGISTRO FEC_DATE_TIME = GETDATE()
    DECLARE @DES_EXISTE DES_2XL = dbo.FNCN_MENSAJE_DESCRIPCION('KEY_REGISTRO_EXISTENTE')
    BEGIN TRY
        BEGIN TRANSACTION
        IF EXISTS (SELECT 1 FROM [%(s)s].[%(t)s] a WHERE %(kw)s)
        BEGIN
            RAISERROR(@DES_EXISTE, 16, 1);
            RETURN;
        END
        INSERT INTO [%(s)s].[%(t)s] (%(ic)s, [COD_TIPO_ESTADO], [COD_ESTADO], [COD_USUARIO_REGISTRO], [COD_ESTACION_REGISTRO], [FEC_REGISTRO])
        VALUES (%(iv)s, ISNULL(@COD_TIPO_ESTADO, 54), ISNULL(@COD_ESTADO, 0), @COD_USUARIO_REGISTRO, @COD_ESTACION_REGISTRO, @FEC_REGISTRO)
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
        BEGIN
            SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage, ERROR_LINE() AS ErrorLine, ERROR_PROCEDURE() AS ErrorProcedure;
            ROLLBACK TRANSACTION;
            THROW;
        END
    END CATCH
END
GO
CREATE OR ALTER PROCEDURE dbo.%(p)s_UPDATE
    %(params)s
AS
SET NOCOUNT ON
SET XACT_ABORT ON
BEGIN
    DECLARE @FEC_REGISTRO FEC_DATE_TIME = GETDATE()
    DECLARE @DES_INEXISTE DES_2XL = dbo.FNCN_MENSAJE_DESCRIPCION('KEY_REGISTRO_INEXISTENTE')
    BEGIN TRY
        BEGIN TRANSACTION
        UPDATE [%(s)s].[%(t)s]
        SET %(sets)s,
            [COD_TIPO_ESTADO] = ISNULL(@COD_TIPO_ESTADO, [COD_TIPO_ESTADO]),
            [COD_ESTADO] = ISNULL(@COD_ESTADO, [COD_ESTADO]),
            [COD_USUARIO_ACTUALIZACION] = @COD_USUARIO_REGISTRO,
            [COD_ESTACION_ACTUALIZACION] = @COD_ESTACION_REGISTRO,
            [FEC_ACTUALIZACION] = @FEC_REGISTRO
        WHERE %(kw2)s;
        IF @@ROWCOUNT = 0
        BEGIN
            RAISERROR(@DES_INEXISTE, 16, 1);
            RETURN;
        END
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
        BEGIN
            SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage, ERROR_LINE() AS ErrorLine, ERROR_PROCEDURE() AS ErrorProcedure;
            ROLLBACK TRANSACTION;
            THROW;
        END
    END CATCH
END
GO
CREATE OR ALTER PROCEDURE dbo.%(p)s_DELETE
    %(kp)s
AS
SET NOCOUNT ON
SET XACT_ABORT ON
BEGIN
    DECLARE @DES_REF DES_2XL = dbo.FNCN_MENSAJE_DESCRIPCION('KEY_IMPOSIBLE_ELIMINAR_REFERENCIAS_TABLAS')
    DECLARE @DES_NOEXISTE DES_2XL = dbo.FNCN_MENSAJE_DESCRIPCION('KEY_IMPOSIBLE_ELIMINAR_REGISTRO_INEXISTENTE')
    DECLARE @DES_MSG DES_2XL = SPACE(0), @NUM_ERROR VAL_ENTERO, @DES_MOTOR DES_2XL
    BEGIN TRY
        BEGIN TRANSACTION
        DELETE FROM [%(s)s].[%(t)s] WHERE %(kw2)s;
        IF @@ROWCOUNT = 0
            RAISERROR(@DES_NOEXISTE, 16, 1);
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        SELECT @NUM_ERROR = ERROR_NUMBER(), @DES_MOTOR = ERROR_MESSAGE();
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF @NUM_ERROR = 547
        BEGIN
            SET @DES_MSG = @DES_REF + SPACE(1) + @DES_MOTOR;
            RAISERROR(@DES_MSG, 16, 1);
            RETURN;
        END
        SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage, ERROR_LINE() AS ErrorLine, ERROR_PROCEDURE() AS ErrorProcedure;
        THROW;
    END CATCH
END
GO
''' % dict(p=p, s=c['sch'], t=c['tab'], params=params, kw=kw, kw2=kw2, kp=kp,
           ic=', '.join('[%s]' % x for x in ins_cols), iv=', '.join('@%s' % x for x in ins_cols),
           sets=',\n            '.join('[%s] = @%s' % (n, n) for n, _, _ in c['cols'])))

w('/* ---------- 5. Datos iniciales ---------- */')
w('''DECLARE @CARGAR_DATOS BIT = 1;   -- 0 = solo la estructura, sin datos iniciales
IF @CARGAR_DATOS = 1
BEGIN
    DECLARE @F DATETIME = GETDATE();''')
for c in CATS:
    cols = [n for n, _ in c['key']] + [n for n, _, _ in c['cols']]
    for r in c['seed']:
        w("    IF NOT EXISTS (SELECT 1 FROM %s.%s WHERE %s = %s) INSERT %s.%s (%s, COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO, FEC_REGISTRO) VALUES (%s, N'SCRIPT', N'SCRIPT', @F);"
          % (c['sch'], c['tab'], c['key'][0][0], r[0], c['sch'], c['tab'], ', '.join(cols), ', '.join(r)))
for cod, des, cl, ca in TIPOS_OP:
    w("    IF NOT EXISTS (SELECT 1 FROM PLANEAMIENTO.TIPOS_OPERACION_PRODUCCION WHERE COD_TIPO_OPERACION_PRODUCCION = N'%s') INSERT PLANEAMIENTO.TIPOS_OPERACION_PRODUCCION (COD_TIPO_OPERACION_PRODUCCION, DES_TIPO_OPERACION_PRODUCCION, COD_CLASE_OPERACION_PRODUCCION, COD_CATEGORIA_OPERACION_PRODUCCION, FLG_CONTROL_CALIDAD) VALUES (N'%s', N'%s', N'%s', N'%s', 0);"
      % (cod, cod, des, cl, ca))
w('''    PRINT N'datos iniciales cargados (solo lo que faltaba)';
END
GO
PRINT N'119 listo: catalogos de operaciones creados';
GO''')
sys.stdout.write('\n'.join(o) + '\n')
