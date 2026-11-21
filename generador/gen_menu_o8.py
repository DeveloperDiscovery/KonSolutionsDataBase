#!/usr/bin/env python3
"""Genera SQL/129_MENU_MIGRACION.sql: registra en Seguridad las opciones de menu de las pantallas de operaciones y tiempos
(mismo mecanismo del script 57: la opcion se crea junto a una opcion MODELO de su aplicacion, con sus botones comunes, y nadie la ve hasta darle roles)."""
import re, sys
blk = open('/tmp/blk57.sql', encoding='utf8').read()

# (descripcion, objeto, formulario, formulario de la opcion modelo, nombre del grupo para el comentario)
OPCIONES = [
    ('Migración de operaciones', 'INGENIERIA.OPERACIONES_MIGRACION', 'Ingenieria/MigracionOperaciones.razor', 'Ingenieria/TiposMerma.razor'),
]

def ascii_(s):
    return (s.replace('á', 'a').replace('é', 'e').replace('í', 'i').replace('ó', 'o').replace('ú', 'u').replace('ñ', 'n')
             .replace('Á', 'A').replace('É', 'E').replace('Í', 'I').replace('Ó', 'O').replace('Ú', 'U'))

out = ['''/* =====================================================================
   129_MENU_MIGRACION.sql
   Operaciones y tiempos estandar: MENU Y PERMISOS de la pantalla de la etapa O8 (script 128).

   Registra una opcion nueva en INGENIERIA, junto a la opcion MODELO "Tipos de Merma" (de ella copia el tipo de opcion y los botones comunes):
     Migracion de operaciones (INGENIERIA.OPERACIONES_MIGRACION)   ver = GET (resumen y propuesta), migrar = POST, deshacer = DELETE
   La pantalla de armado de lineas ya tenia su permiso (INGENIERIA.LINEAS_ARMADOS, script 126): el personal del armado y la comparacion de disposiciones (etapa O7) lo usan.
   QUIEN LO VE: nadie, hasta que se lo des. Escribe los roles (separados por coma) en @ROLES y vuelve a correr el script (se puede correr las veces que haga falta),
   o dalos desde Seguridad > Rol. Ejemplo:   DECLARE @ROLES NVARCHAR(MAX) = N'ADM,ING';
   Esta pantalla cambia muchas filas de rutas de una vez: dasela solo a quien debe migrar.
   El menu se guarda en el navegador y la API guarda los permisos 30 minutos: para verlo de inmediato, vuelve a iniciar sesion.
   Corre despues del 126 y del 128. Se puede volver a correr.
   ===================================================================== */
SET NOCOUNT ON
SET XACT_ABORT ON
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
out.append("PRINT N'129 listo: opcion de menu de migracion de operaciones registrada (sin roles hasta que los escribas en @ROLES)'\nGO")
sys.stdout.write('\n'.join(out) + '\n')
