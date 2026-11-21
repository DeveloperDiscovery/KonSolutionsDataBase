SET NOCOUNT ON
SET XACT_ABORT ON
GO
/* ============================================================================
   CATEGORIAS Y JERARQUIA DE LOS ROLES DE PROYECTO (script 71)
   - Tipo de usuario COD_CATEGORIA_ROL y tabla PROYECTOS.PROYECTOS_ROLES_CATEGORIAS (Codigo, Categoria, Descripcion).
   - PROYECTOS.PROYECTOS_ROLES recibe COD_CATEGORIA_ROL (categoria) y COD_ROL_PADRE (rol del que depende, para el organigrama).
   - Codigo de rol de 3 caracteres: letra de la categoria (E estrategico, D direccion, G gestion, P especialistas, T tecnico, O operativo, U usuario, X externo, C control, S soporte) + 2 digitos.
   Carga las 10 categorias y una lista de roles posibles con su categoria y su rol padre.
   Corre despues del 56. Se puede volver a correr: no duplica ni pisa lo que ya tengas (un rol que ya existe con el mismo codigo solo recibe categoria y padre si no los tenia).
   ============================================================================ */
IF TYPE_ID(N'COD_CATEGORIA_ROL') IS NULL CREATE TYPE COD_CATEGORIA_ROL FROM NVARCHAR(3) NOT NULL
GO
IF OBJECT_ID(N'PROYECTOS.PROYECTOS_ROLES_CATEGORIAS') IS NULL
CREATE TABLE PROYECTOS.PROYECTOS_ROLES_CATEGORIAS
(
	COD_CATEGORIA_ROL		COD_CATEGORIA_ROL		NOT NULL,
	DES_CATEGORIA_ROL		DES_MEDIUM				NOT NULL,
	DES_DESCRIPCION			DES_LARGE				NULL,
	NUM_ORDEN_PRESENTACION	NUM_ORDEN_PRESENTACION	NULL,
	COD_USUARIO_REGISTRO	COD_USUARIO				NULL,
	COD_ESTACION_REGISTRO	COD_ESTACION			NULL,
	FEC_REGISTRO			FEC_DATE_TIME			NULL,
	CONSTRAINT PK_PROYECTOS_ROLES_CATEGORIAS PRIMARY KEY CLUSTERED (COD_CATEGORIA_ROL)
)
GO
IF COL_LENGTH(N'PROYECTOS.PROYECTOS_ROLES', N'COD_CATEGORIA_ROL') IS NULL ALTER TABLE PROYECTOS.PROYECTOS_ROLES ADD COD_CATEGORIA_ROL COD_CATEGORIA_ROL NULL
GO
IF COL_LENGTH(N'PROYECTOS.PROYECTOS_ROLES', N'COD_ROL_PADRE') IS NULL ALTER TABLE PROYECTOS.PROYECTOS_ROLES ADD COD_ROL_PADRE COD_ROL_TAREA NULL
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_PROYECTOS_ROLES_CATEGORIAS')
	ALTER TABLE PROYECTOS.PROYECTOS_ROLES ADD CONSTRAINT FK_PROYECTOS_ROLES_CATEGORIAS FOREIGN KEY (COD_CATEGORIA_ROL) REFERENCES PROYECTOS.PROYECTOS_ROLES_CATEGORIAS (COD_CATEGORIA_ROL)
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_PROYECTOS_ROLES_PADRE')
	ALTER TABLE PROYECTOS.PROYECTOS_ROLES ADD CONSTRAINT FK_PROYECTOS_ROLES_PADRE FOREIGN KEY (COD_ROL_PADRE) REFERENCES PROYECTOS.PROYECTOS_ROLES (COD_ROL_TAREA)
GO
-- CATEGORIAS ------------------------------------------------------------------------------------------------------------------
INSERT PROYECTOS.PROYECTOS_ROLES_CATEGORIAS (COD_CATEGORIA_ROL, DES_CATEGORIA_ROL, DES_DESCRIPCION, NUM_ORDEN_PRESENTACION, COD_USUARIO_REGISTRO, COD_ESTACION_REGISTRO, FEC_REGISTRO)
SELECT	V.COD, V.DES, V.DSC, V.ORD, N'SCRIPT71', N'SCRIPT71', GETDATE()
FROM (VALUES
	(N'EST', N'Estrategico',   N'Patrocinio y decisiones de alto nivel', 1),
	(N'DIR', N'Direccion',     N'Direccion y conduccion del proyecto', 2),
	(N'GES', N'Gestion',       N'Planificacion, seguimiento y administracion', 3),
	(N'ESP', N'Especialistas', N'Conocimientos profesionales especificos', 4),
	(N'TEC', N'Tecnico',       N'Desarrollo y ejecucion tecnica', 5),
	(N'OPE', N'Operativo',     N'Ejecucion de actividades operativas', 6),
	(N'USU', N'Usuario',       N'Participacion y validacion del negocio', 7),
	(N'EXT', N'Externo',       N'Clientes, proveedores y contratistas', 8),
	(N'CON', N'Control',       N'Auditoria, calidad y cumplimiento', 9),
	(N'SOP', N'Soporte',       N'Asistencia, capacitacion y documentacion', 10)
) V (COD, DES, DSC, ORD)
WHERE NOT EXISTS (SELECT 1 FROM PROYECTOS.PROYECTOS_ROLES_CATEGORIAS C WHERE C.COD_CATEGORIA_ROL = V.COD)
GO
-- ROLES (codigo, descripcion, categoria, rol padre) ---------------------------------------------------------------------
DECLARE @R TABLE (COD NVARCHAR(3), DES NVARCHAR(100), CAT NVARCHAR(3), PADRE NVARCHAR(3))
INSERT @R VALUES
	(N'E01', N'Sponsor / Patrocinador',            N'EST', NULL),
	(N'E02', N'Comite directivo',                  N'EST', N'E01'),
	(N'E03', N'Gerente de portafolio',             N'EST', N'E01'),
	(N'D01', N'Director de programa',              N'DIR', N'E03'),
	(N'D02', N'Gerente de proyecto',               N'DIR', N'D01'),
	(N'D03', N'Director de obra',                  N'DIR', N'D01'),
	(N'G01', N'Coordinador de proyecto',           N'GES', N'D02'),
	(N'G02', N'Planificador / Programador',        N'GES', N'D02'),
	(N'G03', N'Administrador de contratos',        N'GES', N'D02'),
	(N'G04', N'Control de costos',                 N'GES', N'D02'),
	(N'G05', N'Gestor de riesgos',                 N'GES', N'D02'),
	(N'G06', N'Gestor de cambios',                 N'GES', N'D02'),
	(N'P01', N'Arquitecto de solucion',            N'ESP', N'D02'),
	(N'P02', N'Ingeniero especialista',            N'ESP', N'D02'),
	(N'P03', N'Analista de negocio',               N'ESP', N'D02'),
	(N'P04', N'Consultor',                         N'ESP', N'D02'),
	(N'T01', N'Lider tecnico',                     N'TEC', N'P01'),
	(N'T02', N'Ingeniero residente',               N'TEC', N'D03'),
	(N'T03', N'Desarrollador',                     N'TEC', N'T01'),
	(N'T04', N'Disenador / Proyectista',           N'TEC', N'T01'),
	(N'T05', N'Tecnico instalador',                N'TEC', N'T01'),
	(N'O01', N'Supervisor de campo',               N'OPE', N'T02'),
	(N'O02', N'Jefe de produccion',                N'OPE', N'D02'),
	(N'O03', N'Operario',                          N'OPE', N'O01'),
	(N'O04', N'Almacenero',                        N'OPE', N'O01'),
	(N'O05', N'Logistica y compras del proyecto',  N'OPE', N'G03'),
	(N'U01', N'Usuario clave',                     N'USU', N'G01'),
	(N'U02', N'Dueno del proceso',                 N'USU', N'E01'),
	(N'U03', N'Usuario final',                     N'USU', N'U01'),
	(N'X01', N'Cliente',                           N'EXT', NULL),
	(N'X02', N'Proveedor',                         N'EXT', N'G03'),
	(N'X03', N'Contratista / Subcontratista',      N'EXT', N'G03'),
	(N'X04', N'Supervision externa',               N'EXT', N'X01'),
	(N'C01', N'Auditor',                           N'CON', N'E02'),
	(N'C02', N'Aseguramiento de la calidad',       N'CON', N'D02'),
	(N'C03', N'Control de calidad',                N'CON', N'C02'),
	(N'C04', N'Seguridad y salud (SSOMA)',         N'CON', N'D02'),
	(N'C05', N'Cumplimiento / Legal',              N'CON', N'E02'),
	(N'S01', N'Oficina de proyectos (PMO)',        N'SOP', N'E03'),
	(N'S02', N'Capacitador',                       N'SOP', N'G01'),
	(N'S03', N'Documentacion / Secretaria tecnica',N'SOP', N'G01'),
	(N'S04', N'Soporte tecnico / Mesa de ayuda',   N'SOP', N'T01')
-- altas
INSERT PROYECTOS.PROYECTOS_ROLES (COD_ROL_TAREA, DES_ROL_TAREA)
SELECT R.COD, R.DES FROM @R R WHERE NOT EXISTS (SELECT 1 FROM PROYECTOS.PROYECTOS_ROLES X WHERE X.COD_ROL_TAREA = R.COD)
-- categoria y padre (solo si el rol no los tenia)
UPDATE X SET COD_CATEGORIA_ROL = ISNULL(X.COD_CATEGORIA_ROL, R.CAT), COD_ROL_PADRE = ISNULL(X.COD_ROL_PADRE, CASE WHEN R.PADRE <> X.COD_ROL_TAREA THEN R.PADRE END)
FROM PROYECTOS.PROYECTOS_ROLES X INNER JOIN @R R ON R.COD = X.COD_ROL_TAREA
DECLARE @N INT = (SELECT COUNT(*) FROM PROYECTOS.PROYECTOS_ROLES WHERE COD_CATEGORIA_ROL IS NOT NULL)
PRINT 'Roles con categoria: ' + CONVERT(NVARCHAR(10), @N)
GO
