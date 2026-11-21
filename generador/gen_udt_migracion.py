# -*- coding: utf-8 -*-
"""Genera SQL/91_MIGRACION_TIPOS_USUARIO.sql: pasa las columnas que usan tipos base (nvarchar, int, datetime...) a tipos de usuario (UDT).
Entradas (exportadas de la base con sqlcmd; ver LEEME): cols_base.txt, udts.txt, cols_udt.txt.   Uso: python3 gen_udt_migracion.py DIR_ENTRADAS > ../91_MIGRACION_TIPOS_USUARIO.sql"""
import sys, re, unicodedata, collections
D = sys.argv[1]
def asc(s): return unicodedata.normalize('NFKD', s).encode('ascii', 'ignore').decode()
# ---- entradas
UDT = {}      # nombre -> (base, chars/len, prec, scale)
def forma(base, ml, p, s):
    ml, p, s = int(ml), int(p), int(s)
    if base == 'sysname': return ('nvarchar', 128, 0, 0)
    if base in ('nvarchar', 'nchar'): return (base, -1 if ml == -1 else ml // 2, 0, 0)
    if base in ('varchar', 'char', 'varbinary', 'binary'): return (base, ml, 0, 0)
    if base in ('time', 'datetime2', 'datetimeoffset'): return (base, 0, 0, s)   # la precision de fracciones de segundo es parte de la forma
    if base in ('decimal', 'numeric'): return ('numeric', 0, p, s)   # decimal y numeric son el mismo tipo
    return (base, 0, 0, 0)
for l in open(D + '/udts.txt', encoding='utf-8'):
    n, b, ml, p, s, nu = l.strip().split('|'); UDT[n] = forma(b, ml, p, s)
POR_FORMA = collections.defaultdict(list)
for n, f in UDT.items(): POR_FORMA[f].append(n)
USO = collections.Counter(); MISMO_NOMBRE = collections.defaultdict(collections.Counter)
for l in open(D + '/cols_udt.txt', encoding='utf-8'):
    sch, t, c, u = l.strip().split('|'); USO[u] += 1; MISMO_NOMBRE[c][u] += 1
COLS = []
for l in open(D + '/cols_base.txt', encoding='utf-8'):
    sch, t, c, ty, ml, p, s, nu, idn, comp, col, df = l.strip().split('|')
    COLS.append(dict(sch=sch, t=t, c=c, ty=ty, f=forma(ty, ml, p, s), nu=int(nu), idn=int(idn), comp=int(comp), df=df))

# ---- tipos base de cada familia (para saber si una conversion es "segura": crece o se queda igual)
ENT = {'tinyint': 1, 'smallint': 2, 'int': 3, 'bigint': 4}
def segura(act, dst):
    """True si pasar de la forma fisica act a dst no pierde datos (mismo tipo, o ensancha). Devuelve (ok, igual_fisico)"""
    if act == dst: return True, True
    ta, tb = act[0], dst[0]
    if ta in ENT and tb in ENT: return ENT[tb] >= ENT[ta], False
    if ta in ('nvarchar', 'nchar', 'varchar', 'char') and tb in ('nvarchar', 'varchar'):
        la, lb = act[1], dst[1]
        if lb == -1: return True, False
        if la == -1: return False, False
        # n -> n/varchar y varchar -> n/varchar: ensanchar o igual; n -> varchar exige revisar datos (se comprueba en el script)
        return lb >= la, False
    if ta in ('numeric', 'decimal') and tb in ('numeric', 'decimal'): return (dst[2] - dst[3] >= act[2] - act[3] and dst[3] >= act[3]), False
    return False, False

def sql_tipo(f):
    t = f[0]
    if t in ('nvarchar', 'varchar', 'nchar', 'char', 'varbinary', 'binary'): return "%s(%s)" % (t, 'max' if f[1] == -1 else f[1])
    if t in ('numeric', 'decimal'): return "%s(%d,%d)" % (t, f[2], f[3])
    if t in ('time', 'datetime2', 'datetimeoffset'): return "%s(%d)" % (t, f[3])
    return t

PREFIJO_FECHA = {('datetime',): 'FEC_DATE_TIME', ('date',): 'FEC_DATE'}   # time: solo si coincide la precision (se resuelve por forma exacta)
CONCEPTO = [(re.compile(r'^COD_USUARIO_(REGISTRO|ACTUALIZACION)$'), 'COD_USUARIO'), (re.compile(r'^COD_ESTACION_(REGISTRO|ACTUALIZACION)$'), 'COD_ESTACION'),
            (re.compile(r'^FEC_(REGISTRO|ACTUALIZACION)$'), 'FEC_DATE_TIME')]
NUEVOS = {}       # nombre -> forma  (UDT a crear)
PLAN = []
def nombre_nuevo(col, f):
    """nombre de un UDT nuevo: el de la columna; si ese nombre ya existe/se uso con otra forma, se le agrega la forma"""
    base = col
    def libre(n): return (n not in UDT and n not in NUEVOS) or UDT.get(n) == f or NUEVOS.get(n) == f
    if libre(base): return base
    suf = {'int': 'INT', 'smallint': 'SI', 'tinyint': 'TI', 'bigint': 'BI', 'numeric': 'N%d_%d' % (f[2], f[3]), 'decimal': 'N%d_%d' % (f[2], f[3]), 'nvarchar': 'V%s' % f[1], 'varchar': 'V%s' % f[1], 'nchar': 'C%s' % f[1], 'char': 'C%s' % f[1]}.get(f[0], f[0].upper())
    n = base + '_' + suf
    k = 2
    while not libre(n): n = base + '_' + suf + str(k); k += 1
    return n
for c in COLS:
    f, destino, motivo = c['f'], None, None
    if c['comp']: PLAN.append((c, None, 'columna calculada: no se toca')); continue
    # 1) concepto de auditoria
    for rx, u in CONCEPTO:
        if rx.match(c['c']):
            ok, igual = segura(f, UDT[u]); 
            if ok: destino, motivo = u, 'auditoria'
            break
    # 2) UDT que ya usan otras columnas con el mismo nombre (el mas usado) si la forma es igual o la conversion es segura
    if not destino:
        for u, _ in MISMO_NOMBRE[c['c']].most_common():
            ok, igual = segura(f, UDT[u])
            if igual: destino, motivo = u, 'mismo nombre en otras tablas'; break
    # 3) UDT con el nombre de la columna
    if not destino and c['c'] in UDT:
        ok, igual = segura(f, UDT[c['c']])
        if igual: destino, motivo = c['c'], 'UDT con el nombre de la columna'
    # 4) UDT existente de la MISMA forma fisica, por convencion de prefijo
    if not destino:
        pre = c['c'].split('_')[0]
        cand = POR_FORMA.get(f, [])
        if f == ('bit', 0, 0, 0) and 'FLG_LOGICO' in UDT: destino, motivo = 'FLG_LOGICO', 'bit'
        elif f[0] in ('datetime', 'date', 'time') and (f[0],) in PREFIJO_FECHA and PREFIJO_FECHA[(f[0],)] in UDT: destino, motivo = PREFIJO_FECHA[(f[0],)], 'fecha/hora'
        elif pre == 'DES' and f[0] == 'nvarchar':
            for u in ('DES_XS', 'DES_SMALL', 'DES_MEDIUM', 'DES_LARGE', 'DES_XL', 'DES_2XL', 'DES_3XL', 'DES_TEXTO'):
                if u in UDT and UDT[u] == f: destino, motivo = u, 'texto estandar DES_*'; break
        elif pre in ('VAL', 'TAS', 'PRE', 'CAN') and f[0] in ('numeric', 'decimal'):
            pref = [u for u in cand if u.split('_')[0] in ('VAL', 'TAS', 'PRE', 'CAN')]
            if pref: destino, motivo = sorted(pref, key=lambda u: -USO[u])[0], 'numerico estandar'
    # 5) UDT nuevo con la forma exacta
    if not destino:
        destino = nombre_nuevo(c['c'], f); NUEVOS[destino] = f; motivo = 'UDT nuevo'
    PLAN.append((c, destino, motivo))
# destinos que coinciden por nombre con una forma distinta ya se resolvieron arriba; recalcula forma destino
def forma_destino(n): return UDT.get(n) or NUEVOS[n]

# ---- emision
out = []; w = out.append
w("""/* ============================================================================
   91 - MIGRACION A TIPOS DE DATO DE USUARIO (UDT)  - generado por SQL/generador/gen_udt_migracion.py
   ----------------------------------------------------------------------------
   Pasa a tipos de usuario las %d columnas que usaban tipos base (nvarchar, int, datetime...), en %d tablas (no toca aspnet_* ni tablas que empiezan con _).
   Criterio (convencion de la base: COD_*, NUM_*, DES_*, FEC_*, VAL_*, FLG_*):
     1) columnas de auditoria -> COD_USUARIO, COD_ESTACION, FEC_DATE_TIME;  2) el UDT que ya usan otras columnas del mismo nombre;
     3) un UDT con el nombre de la columna;  4) un UDT existente de la misma forma fisica (FLG_LOGICO, FEC_DATE, DES_*, VAL_*...);
     5) si no hay, se CREA un UDT con el nombre de la columna y su forma exacta.
   Seguridad: cada columna se cambia con ALTER COLUMN conservando NULL / NOT NULL; en casi todas la forma fisica NO cambia (solo metadatos; ningun tipo de la API cambia). Solo las
   columnas de auditoria COD_ESTACION_ACTUALIZACION (nchar(10) -> varchar(50), como el resto de la base) cambian de forma: se verifica antes que no se pierdan datos, se quita y se vuelve a crear el DEFAULT, y si la columna esta en un indice, llave foranea o check
   se SALTA y se informa (no se fuerza nada). Idempotente: una columna que ya es UDT se ignora. Al final imprime el resumen.
   ============================================================================ */
SET NOCOUNT ON
GO""" % (len(COLS), len({(c['sch'], c['t']) for c, _, _ in PLAN})))
# tipos nuevos
w("-- 1) tipos de usuario nuevos")
for n, f in sorted(NUEVOS.items()):
    w("IF NOT EXISTS (SELECT 1 FROM sys.types WHERE name = N'%s' AND is_user_defined = 1) CREATE TYPE dbo.[%s] FROM %s NOT NULL" % (n, n, sql_tipo(f)))
w("GO")
w("-- 2) columnas")
w("""DECLARE @m TABLE (SCH SYSNAME, TBL SYSNAME, COL SYSNAME, UDT SYSNAME, NUL BIT, FISICO NVARCHAR(40), ORIGEN NVARCHAR(40), MOTIVO NVARCHAR(60))
INSERT @m VALUES""")
filas = []
for c, d, mot in PLAN:
    if not d: continue
    filas.append("(N'%s',N'%s',N'%s',N'%s',%d,N'%s',N'%s',N'%s')" % (c['sch'], c['t'], c['c'], d, c['nu'], sql_tipo(forma_destino(d)), sql_tipo(c['f']), asc(mot)))
for i in range(0, len(filas), 300):
    if i: w("INSERT @m VALUES")
    w(",\n".join(filas[i:i+300]))
w("""DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @udt SYSNAME, @nul BIT, @fis NVARCHAR(40), @ori NVARCHAR(40), @mot NVARCHAR(60)
DECLARE @tb NVARCHAR(600), @dChk NVARCHAR(MAX), @aChk NVARCHAR(MAX), @dIdx NVARCHAR(MAX), @aIdx NVARCHAR(MAX), @dCmp NVARCHAR(MAX), @aCmp NVARCHAR(MAX)
DECLARE @sql NVARCHAR(MAX), @def NVARCHAR(MAX), @dfn SYSNAME, @obj INT, @colid INT, @ok INT = 0, @salt INT = 0, @ya INT = 0, @msg NVARCHAR(600), @perdida INT, @dep INT
DECLARE @res TABLE (TBL NVARCHAR(300), COL SYSNAME, RESULTADO NVARCHAR(400))
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT SCH, TBL, COL, UDT, NUL, FISICO, ORIGEN, MOTIVO FROM @m
OPEN cur FETCH NEXT FROM cur INTO @sch, @tbl, @col, @udt, @nul, @fis, @ori, @mot
WHILE @@FETCH_STATUS = 0
BEGIN
	BEGIN TRY
		SET @obj = OBJECT_ID(QUOTENAME(@sch) + '.' + QUOTENAME(@tbl))
		SELECT @colid = c.column_id FROM sys.columns c WHERE c.object_id = @obj AND c.name = @col
		IF @obj IS NULL OR @colid IS NULL BEGIN INSERT @res VALUES (@sch + '.' + @tbl, @col, 'SALTADA: la columna no existe'); SET @salt += 1 END
		ELSE IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.types t ON t.user_type_id = c.user_type_id WHERE c.object_id = @obj AND c.column_id = @colid AND t.is_user_defined = 1) SET @ya += 1
		ELSE
		BEGIN
			SET @perdida = 0
			-- si la forma fisica cambia (ensancha o nchar -> varchar) se comprueba que no se pierdan datos
			IF @fis <> @ori
			BEGIN
				IF @fis LIKE 'varchar%' AND @ori LIKE 'nchar%' OR @fis LIKE 'varchar%' AND @ori LIKE 'nvarchar%'
				BEGIN
					SET @sql = N'SELECT @p = COUNT(*) FROM ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' WHERE ' + QUOTENAME(@col) + N' IS NOT NULL AND CAST(CAST(' + QUOTENAME(@col) + N' AS VARCHAR(8000)) AS NVARCHAR(4000)) <> ' + QUOTENAME(@col)
					EXEC sp_executesql @sql, N'@p INT OUTPUT', @p = @perdida OUTPUT
				END
			END
			SELECT @dep = COUNT(*) FROM (
				SELECT 1 x FROM sys.index_columns ic WHERE ic.object_id = @obj AND ic.column_id = @colid
				UNION ALL SELECT 1 FROM sys.foreign_key_columns f WHERE (f.parent_object_id = @obj AND f.parent_column_id = @colid) OR (f.referenced_object_id = @obj AND f.referenced_column_id = @colid)
				UNION ALL SELECT 1 FROM sys.check_constraints k WHERE k.parent_object_id = @obj AND (k.parent_column_id = @colid OR k.definition LIKE '%' + QUOTENAME(@col) + '%')
				UNION ALL SELECT 1 FROM sys.sql_expression_dependencies d WHERE d.referenced_id = @obj AND d.referenced_minor_id = @colid AND d.is_schema_bound_reference = 1) z
			IF @perdida > 0
			BEGIN INSERT @res VALUES (@sch + '.' + @tbl, @col, 'SALTADA: ' + CONVERT(VARCHAR(10), @perdida) + ' valores perderian caracteres al pasar a ' + @fis); SET @salt += 1 END
			ELSE IF @fis <> @ori AND @dep > 0
			BEGIN INSERT @res VALUES (@sch + '.' + @tbl, @col, 'SALTADA: cambia la forma fisica (' + @ori + ' -> ' + @fis + ') y la columna esta en un indice, llave foranea o check: hacerla a mano'); SET @salt += 1 END
			ELSE
			BEGIN
				SET @tb = QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl)
				BEGIN TRANSACTION
				-- objetos que dependen de la columna y que ALTER COLUMN no deja pasar: se guardan, se quitan y se vuelven a crear igual
				SET @dChk = N'' SET @aChk = N'' SET @dIdx = N'' SET @aIdx = N'' SET @dCmp = N'' SET @aCmp = N''
				SELECT @dChk += N'ALTER TABLE ' + @tb + N' DROP CONSTRAINT ' + QUOTENAME(k.name) + N';',
				       @aChk += N'ALTER TABLE ' + @tb + CASE WHEN k.is_not_trusted = 1 OR k.is_disabled = 1 THEN N' WITH NOCHECK' ELSE N' WITH CHECK' END + N' ADD CONSTRAINT ' + QUOTENAME(k.name) + N' CHECK ' + k.definition + N';'
				                + CASE WHEN k.is_disabled = 1 THEN N' ALTER TABLE ' + @tb + N' NOCHECK CONSTRAINT ' + QUOTENAME(k.name) + N';' ELSE N'' END
				FROM sys.check_constraints k WHERE k.parent_object_id = @obj AND (k.parent_column_id = @colid OR k.definition LIKE N'%' + QUOTENAME(@col) + N'%')
				SELECT @dIdx += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON ' + @tb + N';',
				       @aIdx += N'CREATE ' + CASE WHEN i.is_unique = 1 THEN N'UNIQUE ' ELSE N'' END + N'NONCLUSTERED INDEX ' + QUOTENAME(i.name) + N' ON ' + @tb + N' (' + kk.k + N') '
				                + CASE WHEN ii.i IS NOT NULL THEN N'INCLUDE (' + ii.i + N') ' ELSE N'' END + N'WHERE ' + i.filter_definition + N';'
				FROM sys.indexes i
				CROSS APPLY (SELECT STRING_AGG(CAST(QUOTENAME(c2.name) + CASE WHEN ic.is_descending_key = 1 THEN N' DESC' ELSE N'' END AS NVARCHAR(MAX)), N',') WITHIN GROUP (ORDER BY ic.key_ordinal) k
				             FROM sys.index_columns ic JOIN sys.columns c2 ON c2.object_id = ic.object_id AND c2.column_id = ic.column_id WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 0) kk
				CROSS APPLY (SELECT STRING_AGG(CAST(QUOTENAME(c2.name) AS NVARCHAR(MAX)), N',') i
				             FROM sys.index_columns ic JOIN sys.columns c2 ON c2.object_id = ic.object_id AND c2.column_id = ic.column_id WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 1) ii
				WHERE i.object_id = @obj AND i.filter_definition IS NOT NULL AND i.filter_definition LIKE N'%' + QUOTENAME(@col) + N'%'
				SELECT @dCmp += N'ALTER TABLE ' + @tb + N' DROP COLUMN ' + QUOTENAME(cc.name) + N';',
				       @aCmp += N'ALTER TABLE ' + @tb + N' ADD ' + QUOTENAME(cc.name) + N' AS ' + cc.definition + CASE WHEN cc.is_persisted = 1 THEN N' PERSISTED' ELSE N'' END + N';'
				FROM sys.computed_columns cc WHERE cc.object_id = @obj AND cc.definition LIKE N'%' + QUOTENAME(@col) + N'%'
				-- el DEFAULT depende de la columna: se guarda, se quita y se vuelve a crear con el mismo nombre (solo si cambia la forma fisica)
				SET @dfn = NULL SET @def = NULL
				SELECT @dfn = d.name, @def = d.definition FROM sys.default_constraints d WHERE d.parent_object_id = @obj AND d.parent_column_id = @colid
				IF @dIdx <> N'' EXEC (@dIdx)
				IF @dChk <> N'' EXEC (@dChk)
				IF @dCmp <> N'' EXEC (@dCmp)
				IF @dfn IS NOT NULL AND @fis <> @ori BEGIN SET @sql = N'ALTER TABLE ' + @tb + N' DROP CONSTRAINT ' + QUOTENAME(@dfn) EXEC (@sql) END
				SET @sql = N'ALTER TABLE ' + @tb + N' ALTER COLUMN ' + QUOTENAME(@col) + N' ' + QUOTENAME(@udt) + CASE WHEN @nul = 1 THEN N' NULL' ELSE N' NOT NULL' END
				EXEC (@sql)
				-- nchar rellenaba con espacios al final: al pasar a varchar se recortan (si no, 'LOCALHOST     ' seguiria con sus espacios)
				IF @ori LIKE 'nchar%' AND @fis LIKE 'varchar%'
				BEGIN SET @sql = N'UPDATE ' + @tb + N' SET ' + QUOTENAME(@col) + N' = RTRIM(' + QUOTENAME(@col) + N') WHERE DATALENGTH(' + QUOTENAME(@col) + N') <> DATALENGTH(RTRIM(' + QUOTENAME(@col) + N'))' EXEC (@sql) END
				IF @dfn IS NOT NULL AND @fis <> @ori BEGIN SET @sql = N'ALTER TABLE ' + @tb + N' ADD CONSTRAINT ' + QUOTENAME(@dfn) + N' DEFAULT ' + @def + N' FOR ' + QUOTENAME(@col) EXEC (@sql) END
				IF @aCmp <> N'' EXEC (@aCmp)
				IF @aChk <> N'' EXEC (@aChk)
				IF @aIdx <> N'' EXEC (@aIdx)
				COMMIT TRANSACTION
				SET @ok += 1
			END
		END
	END TRY
	BEGIN CATCH
		IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION   -- cada columna es atomica: si algo falla queda como estaba
		INSERT @res VALUES (@sch + '.' + @tbl, @col, 'SALTADA: ' + LEFT(ERROR_MESSAGE(), 300)); SET @salt += 1
	END CATCH
	FETCH NEXT FROM cur INTO @sch, @tbl, @col, @udt, @nul, @fis, @ori, @mot
END
CLOSE cur DEALLOCATE cur
SET @msg = 'Migracion a UDT: ' + CONVERT(VARCHAR(10), @ok) + ' columnas cambiadas, ' + CONVERT(VARCHAR(10), @ya) + ' ya eran UDT, ' + CONVERT(VARCHAR(10), @salt) + ' saltadas'
PRINT @msg
IF EXISTS (SELECT 1 FROM @res) SELECT TBL AS TABLA, COL AS COLUMNA, RESULTADO FROM @res ORDER BY 1, 2
GO""")
sys.stdout.write(asc("\n".join(out)) + "\n")
# resumen a stderr
sys.stderr.write("columnas=%d  UDT_nuevos=%d\n" % (len(COLS), len(NUEVOS)))
c = collections.Counter(m for _, d, m in PLAN); [sys.stderr.write("  %-32s %d\n" % (k, v)) for k, v in c.most_common()]
sys.stderr.write("conversiones con cambio de forma fisica: %d\n" % sum(1 for cc, d, m in PLAN if d and forma_destino(d) != cc['f']))
