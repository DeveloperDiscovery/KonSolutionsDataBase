# KonSolutionsDataBase

Scripts SQL del ERP Hal (SQL Server): un script numerado por cambio (`NNN_NOMBRE.sql`), en orden, y sus pruebas en `pruebas/` (`t_<tema>_<N>.sql`).

- Cada script es idempotente (se puede ejecutar varias veces).
- Las pruebas crean datos de prueba (TST...) y los borran al final: correrlas en una copia de la base.
- No incluye el script completo de la base (`SCRIPTdb_vNN.sql`); ese se guarda aparte.
