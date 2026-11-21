#!/usr/bin/env python3
"""Genera SQL/123_MENU_OPERACIONES.sql: registra en Seguridad las opciones de menu de las pantallas de operaciones y tiempos
(mismo mecanismo del script 57: la opcion se crea junto a una opcion MODELO de su aplicacion, con sus botones comunes, y nadie la ve hasta darle roles)."""
import re, sys
blk = open('/tmp/blk57.sql', encoding='utf8').read()

# (descripcion, objeto, formulario, formulario de la opcion modelo, nombre del grupo para el comentario)
OPCIONES = [
    ('Categorías ocupacionales', 'INGENIERIA.CATEGORIAS_OCUPACIONALES', 'Ingenieria/CategoriasOcupacionales.razor', 'Ingenieria/TiposMerma.razor'),
    ('Tipos de máquina', 'INGENIERIA.TIPOS_MAQUINA', 'Ingenieria/TiposMaquina.razor', 'Ingenieria/TiposMerma.razor'),
    ('Métodos de tiempo', 'INGENIERIA.METODOS_TIEMPO', 'Ingenieria/MetodosTiempo.razor', 'Ingenieria/TiposMerma.razor'),
    ('Tipos de distribución de línea', 'PRODUCCION.TIPOS_DISTRIBUCION_LINEA', 'Produccion/TiposDistribucionLinea.razor', 'Produccion/TiposLineaProduccion.razor'),
    ('Operaciones', 'INGENIERIA.OPERACIONES', 'Ingenieria/Operaciones.razor', 'Ingenieria/TiposMerma.razor'),
    ('Rutas con tiempos', 'INGENIERIA.RUTAS_TIEMPOS', 'Ingenieria/RutasTiempos.razor', 'Ingenieria/TiposMerma.razor'),
]

def ascii_(s):
    return (s.replace('á', 'a').replace('é', 'e').replace('í', 'i').replace('ó', 'o').replace('ú', 'u').replace('ñ', 'n')
             .replace('Á', 'A').replace('É', 'E').replace('Í', 'I').replace('Ó', 'O').replace('Ú', 'U'))

out = ['''/* =====================================================================
   123_MENU_OPERACIONES.sql
   Operaciones y tiempos estandar: MENU Y PERMISOS de las pantallas (scripts 119 a 122).

   Registra seis opciones nuevas, cada una junto a una opcion MODELO de su aplicacion (de ella copia el tipo de opcion y los botones comunes: alta,
   modificar, eliminar y consultar):
     INGENIERIA  (junto a "Tipos de Merma")      Categorias ocupacionales, Tipos de maquina, Metodos de tiempo, Operaciones y Rutas con tiempos
     PRODUCCION  (junto a "Tipos de Linea")      Tipos de distribucion de linea
   Las cuatro primeras abren la pantalla de catalogos (OperacionesCatalogos) en su pestana; Operaciones y Rutas con tiempos tienen su propia pantalla.
   La API exige estos permisos (DES_OBJETO): INGENIERIA.CATEGORIAS_OCUPACIONALES, INGENIERIA.TIPOS_MAQUINA, INGENIERIA.METODOS_TIEMPO,
   PRODUCCION.TIPOS_DISTRIBUCION_LINEA, INGENIERIA.OPERACIONES (ver = GET, crear = POST, modificar = PUT, borrar = DELETE; el tiempo y la composicion de una
   operacion se graban con esos mismos verbos) e INGENIERIA.RUTAS_TIEMPOS (ver = GET, armar la ruta y generar precedencias = POST, guardarlas a mano = PUT).

   QUIEN LO VE: nadie, hasta que se lo des. Escribe los roles (separados por coma) en @ROLES de CADA bloque y vuelve a correr el script (se puede correr las veces
   que haga falta), o dalos desde Seguridad > Rol. Ejemplo:   DECLARE @ROLES NVARCHAR(MAX) = N'ADM,ING';
   Tambien registra los tipos de estado de las tablas nuevas (ESTANDAR.TABLAS_TIPOS_ESTADO) para que sus listas muestren el estado.
   El menu se guarda en el navegador y la API guarda los permisos 30 minutos: para verlo de inmediato, vuelve a iniciar sesion.
   Corre despues del 119, 120, 121 y 122. Se puede volver a correr.
   ===================================================================== */
SET NOCOUNT ON
SET XACT_ABORT ON
GO
/* ---------- Tipo de estado de las tablas nuevas (todas usan el mismo que PRODUCCION.PROCESOS: activo / inactivo) ---------- */
DECLARE @T SMALLINT = (SELECT COD_TIPO_ESTADO FROM ESTANDAR.TABLAS_TIPOS_ESTADO WHERE DES_TABLA = N'PRODUCCION.PROCESOS')
IF @T IS NOT NULL
BEGIN
    INSERT ESTANDAR.TABLAS_TIPOS_ESTADO (DES_TABLA, COD_TIPO_ESTADO)
    SELECT v.t, @T FROM (VALUES (N'INGENIERIA.CATEGORIAS_OCUPACIONALES'), (N'INGENIERIA.TIPOS_MAQUINA'), (N'INGENIERIA.METODOS_TIEMPO'),
                                (N'PRODUCCION.TIPOS_DISTRIBUCION_LINEA'), (N'INGENIERIA.OPERACIONES')) v(t)
    WHERE NOT EXISTS (SELECT 1 FROM ESTANDAR.TABLAS_TIPOS_ESTADO x WHERE x.DES_TABLA = v.t)
    PRINT N'tipos de estado de las tablas nuevas registrados'
END
GO''']
for i, (des, obj, form, modelo) in enumerate(OPCIONES, 1):
    b = blk
    b = re.sub(r'^-- =+ 1\. CATALOGO DE ROLES DE TAREA', '-- ============================================================================ %d. %s' % (i, ascii_(des).upper()), b, flags=re.M)
    b = b.replace("N'Roles de tarea'", "N'%s'" % ascii_(des))
    b = b.replace("N'PROYECTOS.PROYECTOS_ROLES'", "N'%s'" % obj)
    b = b.replace("N'Proyectos/ProyectosRoles.razor'", "N'%s'" % form)
    # la opcion modelo se busca por su formulario
    b = b.replace("WHERE DES_OBJETO = N'PROYECTOS.TIPOS_PROYECTO' OR DES_FORMULARIO LIKE N'%TiposProyecto%'", "WHERE DES_FORMULARIO = N'%s'" % modelo)
    b = b.replace("""	IF @MOD_OPC IS NULL
		SELECT TOP 1 @MOD_APP = COD_APLICACION, @MOD_OPC = COD_OPCION_APLICACION, @MOD_PADRE = COD_OPCION_APLICACION_PADRE
		FROM SEGURIDAD.APLICACIONES_OPCIONES WHERE DES_OBJETO LIKE N'PROYECTOS.%' AND DES_FORMULARIO IS NOT NULL ORDER BY COD_APLICACION, COD_OPCION_APLICACION
""", '')
    b = b.replace("No encontre la opcion modelo (Proyectos/TiposProyecto.razor)", "No encontre la opcion modelo (%s)" % modelo)
    b = b.replace("-- 1. LA OPCION MODELO: la de Tipos de Proyecto (de ella se copian los botones y el tipo de opcion); si no esta, cualquier opcion del esquema PROYECTOS con formulario",
                  "-- 1. LA OPCION MODELO: %s (de ella se copian los botones y el tipo de opcion)" % modelo)
    assert 'PROYECTOS' not in b, 'quedo una referencia a PROYECTOS en el bloque %d' % i
    out.append(b.rstrip() + '\nGO')
out.append("PRINT N'123 listo: opciones de menu de operaciones y tiempos registradas (sin roles hasta que los escribas en @ROLES)'\nGO")
sys.stdout.write('\n'.join(out) + '\n')
