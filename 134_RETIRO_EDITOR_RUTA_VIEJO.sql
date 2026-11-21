/* =====================================================================
   134_RETIRO_EDITOR_RUTA_VIEJO.sql
   Matrices de operaciones, cierre: se RETIRA el editor viejo de la ruta de produccion de la version (script 112), que reemplazan las matrices y la
   "Ruta de operaciones" (scripts 130 a 133). Se eliminan los procedimientos que solo usaba ese editor:
     PROC_INGENIERIA_DISENOS_RUTA_DE_VERSION      (lo reemplaza ..._RUTA_OPERACIONES_INFO, script 132)
     PROC_INGENIERIA_DISENOS_RUTA_ELEMENTOS
     PROC_INGENIERIA_DISENOS_RUTA_ELEMENTO_GUARDAR / _ELIMINAR / _MOVER / _DUPLICAR   (el arbol se edita con las RUTAS_* del script 122)
   Siguen: RUTA_CREAR, RUTA_ASIGNAR, RUTA_COPIAR (los usa la Ruta de operaciones) y RUTA_CATALOGOS, que ahora devuelve solo lo que se usa:
   los tipos de ruta y las rutas (antes tambien procesos, subprocesos, tipos de operacion y unidades de tiempo, que pedia el editor viejo).
   Corre despues del 130. Se puede volver a correr. Publica la API de esta entrega ANTES o junto con este script: la API anterior pide RUTA_DE_VERSION.
   ===================================================================== */
SET NOCOUNT ON
GO
DROP PROCEDURE IF EXISTS dbo.PROC_INGENIERIA_DISENOS_RUTA_DE_VERSION;
DROP PROCEDURE IF EXISTS dbo.PROC_INGENIERIA_DISENOS_RUTA_ELEMENTOS;
DROP PROCEDURE IF EXISTS dbo.PROC_INGENIERIA_DISENOS_RUTA_ELEMENTO_GUARDAR;
DROP PROCEDURE IF EXISTS dbo.PROC_INGENIERIA_DISENOS_RUTA_ELEMENTO_ELIMINAR;
DROP PROCEDURE IF EXISTS dbo.PROC_INGENIERIA_DISENOS_RUTA_ELEMENTO_MOVER;
DROP PROCEDURE IF EXISTS dbo.PROC_INGENIERIA_DISENOS_RUTA_ELEMENTO_DUPLICAR;
GO
CREATE OR ALTER PROCEDURE dbo.PROC_INGENIERIA_DISENOS_RUTA_CATALOGOS
AS
BEGIN
    SET NOCOUNT ON;
    SELECT COD_TIPO_RUTA_PRODUCCION AS Id, DES_TIPO_RUTA_PRODUCCION AS Texto FROM INGENIERIA.TIPOS_RUTA_PRODUCCION ORDER BY DES_TIPO_RUTA_PRODUCCION;
    SELECT r.COD_RUTA_PRODUCCION AS Id, r.DES_RUTA_PRODUCCION AS Texto FROM INGENIERIA.PRODUCCION_RUTAS r ORDER BY r.DES_RUTA_PRODUCCION;
END
GO
PRINT N'134 listo: editor viejo de la ruta retirado'
