# Pruebas del script 46: la bandeja de pendientes, el resumen por estado y el alta del flujo. uso: python3 t_aprobaciones_46.py (entorno de pruebas: sqlx.sh)
import subprocess, os, re, sys
SC = os.environ.get('SC', '/tmp/claude-0/-home-user-Allice/5947354e-9edb-5294-8ec5-bc298563ed8a/scratchpad'); DB = os.environ.get('DB', 'KON45')
def sql(t):
    open('/tmp/_t46.sql', 'w').write(t)
    r = subprocess.run(['bash', SC + '/sqlx.sh', '/tmp/_t46.sql'], capture_output=True, text=True, env={**os.environ, 'DB': DB}); return r.stdout + r.stderr
def conjuntos(out):
    L = [l.rstrip('\r') for l in out.split('\n') if l.strip() and not re.match(r'^\(\d+ rows? affected\)', l)]
    res = []
    for k, ln in enumerate(L):
        if set(ln.replace(' ', '')) == {'-'} and k > 0: res.append((L[k - 1].split(), []))
        elif ln.startswith('Msg '): res.append((['ERROR'], [[ln]]))
        elif res and not (k + 1 < len(L) and set(L[k + 1].replace(' ', '')) == {'-'}): res[-1][1].append(ln.split())
    return res
LIMPIA = """DELETE ENTORNO.NOTIFICACIONES_FLUJO WHERE NUM_NOTIFICACION IN (9201, 9202)
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES ON
DELETE ENTORNO.NOTIFICACIONES WHERE NUM_NOTIFICACION IN (9201, 9202)
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES OFF
DELETE ENTORNO.TIPOS_NOTIFICACION_ACCIONES WHERE COD_TIPO_NOTIFICACION IN (N'ZZ1', N'ZZ2')
DELETE ENTORNO.TIPOS_NOTIFICACION WHERE COD_TIPO_NOTIFICACION IN (N'ZZ1', N'ZZ2')
DELETE SEGURIDAD.USUARIOS WHERE COD_USUARIO IN ('noti', 'ana', 'beto', 'carla')
"""
def fixture():
    return LIMPIA + """
INSERT SEGURIDAD.USUARIOS (COD_USUARIO, DES_USUARIO) VALUES ('noti', N'Notificador'), ('ana', N'Ana'), ('beto', N'Beto'), ('carla', N'Carla')
INSERT ENTORNO.TIPOS_NOTIFICACION (COD_TIPO_NOTIFICACION) VALUES (N'ZZ1'), (N'ZZ2')
INSERT ENTORNO.TIPOS_NOTIFICACION_ACCIONES (COD_TIPO_NOTIFICACION, NUM_SECUENCIA, DES_ACCION, FLG_LECTURA, FLG_APROBAR, FLG_RECHAZO, FLG_OBSERVAR, COD_TIPO_ESTADO, COD_ESTADO) VALUES (N'ZZ1', 1, N'FIRMAR', 0, 1, 0, 0, 7, 20)
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES ON
INSERT ENTORNO.NOTIFICACIONES (NUM_NOTIFICACION, DES_NOTIFICACION, COD_TIPO_NOTIFICACION, COD_TIPO_ESTADO, COD_ESTADO, COD_USUARIO_NOTIFICADOR) VALUES (9201, N'A', N'ZZ1', 7, 0, 'noti'), (9202, N'B', N'ZZ2', 7, 0, 'noti')
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES OFF
-- 9201: ana (nivel 1, vigente), beto (nivel 2, aun no), carla (solo notificada, no vigente)
INSERT ENTORNO.NOTIFICACIONES_FLUJO (NUM_NOTIFICACION, NUM_SECUENCIA, COD_USUARIO, NUM_ORDEN_APROBACION, FLG_APROBADOR, FLG_ULTIMO, FLG_VIGENTE, COD_TIPO_ESTADO, COD_ESTADO, DES_COMMANDSQL_APROBAR) VALUES
 (9201, 1, 'ana', 1, 1, 0, 1, 7, 0, N'SELECT 1'), (9201, 2, 'beto', 2, 1, 1, 0, 7, 0, N'SELECT 1'), (9201, 3, 'carla', 0, 0, 0, 0, 7, 0, NULL),
 (9202, 1, 'ana', 1, 0, 0, 1, 7, 0, NULL)
"""
ok = mal = 0
def caso(n, c, d=''):
    global ok, mal
    if c: ok += 1; print('OK  ' + n)
    else: mal += 1; print('MAL ' + n + (' -> ' + str(d)[:260] if d else ''))
def pend(u): return conjuntos(sql(f"EXEC dbo.PROC_ENTORNO_NOTIFICACIONES_FLUJO_USUARIO_PENDIENTE @COD_USUARIO = '{u}'"))
def nums(c): return sorted(f[0] for f in c[0][1]) if c else []
sql(fixture())
c = pend('ana'); caso('el aprobador del primer nivel ve su pendiente (y la que solo le notifican)', nums(c) == ['9201', '9202'], c)
c = pend('beto'); caso('el aprobador del segundo nivel NO la ve hasta que sea su turno', nums(c) == [], c)
c = pend('carla'); caso('quien solo es notificado la ve aunque no sea vigente', nums(c) == ['9201'], c)
caso('el resumen por tipo cuenta lo mismo que el detalle', sum(int(f[2]) for f in pend('ana')[1][1]) == 2 if len(pend('ana')) > 1 else False)
sql("EXEC dbo.PROC_NOTIFICACIONES_APROBACIONES_ACCION 9201, 'APROBAR', 'ana', 'pc' WITH RESULT SETS ((a BIGINT, b VARCHAR(10), c BIT))")
c = pend('beto'); caso('al aprobar el primer nivel, el segundo la ve', nums(c) == ['9201'], c)
c = pend('ana'); caso('quien ya actuo ya no la ve', nums(c) == ['9202'], c)
e = conjuntos(sql("EXEC dbo.PROC_ENTORNO_NOTIFICACIONES_FLUJO_USUARIO_ESTADO @COD_USUARIO = 'ana', @COD_ESTADO = 0"))
resumen = e[1][1] if len(e) > 1 else []
caso('el resumen por estado trae una fila por tipo, no repetida por cada tipo que exista', len(resumen) == 1, e)
# alta del flujo (se modifica la ULTIMA secuencia: con el defecto original el INSERT corria igual y agregaba una fila mas): con la secuencia de una fila existente no la duplica; sin secuencia agrega la siguiente
def n_filas(): return int(re.findall(r'^(\d+)\s*$', sql("SELECT COUNT(*) FROM ENTORNO.NOTIFICACIONES_FLUJO WHERE NUM_NOTIFICACION = 9201"), re.M)[0])
antes = n_filas()
sql("EXEC dbo.PROC_ENTORNO_NOTIFICACIONES_FLUJO_INSERT @NUM_NOTIFICACION = 9201, @NUM_SECUENCIA = 3, @COD_USUARIO = 'carla', @NUM_ORDEN_APROBACION = 0, @FEC_NOTIFICACION = '2026-01-01', @FEC_VENCIMIENTO = '2026-01-02', @FLG_APROBADOR = 1, @FLG_ULTIMO = 0, @FLG_VIGENTE = 1, @DES_COMMANDSQL_APROBAR = N'SELECT 1', @DES_COMMANDSQL_RECHAZAR = NULL, @DES_COMMANDSQL_OBSERVAR = NULL, @DES_OBSERVACION = N'x', @COD_TIPO_ESTADO = 7, @COD_ESTADO = 0, @COD_USUARIO_REGISTRO = 'zz', @COD_ESTACION_REGISTRO = 'pc'")
caso('FLUJO_INSERT con una secuencia que existe la modifica y no agrega otra fila', n_filas() == antes, (antes, n_filas()))
sql("EXEC dbo.PROC_ENTORNO_NOTIFICACIONES_FLUJO_INSERT @NUM_NOTIFICACION = 9201, @NUM_SECUENCIA = NULL, @COD_USUARIO = 'noti', @NUM_ORDEN_APROBACION = 3, @FEC_NOTIFICACION = '2026-01-01', @FEC_VENCIMIENTO = '2026-01-02', @FLG_APROBADOR = 0, @FLG_ULTIMO = 0, @FLG_VIGENTE = 0, @DES_COMMANDSQL_APROBAR = NULL, @DES_COMMANDSQL_RECHAZAR = NULL, @DES_COMMANDSQL_OBSERVAR = NULL, @DES_OBSERVACION = N'x', @COD_TIPO_ESTADO = 7, @COD_ESTADO = 0, @COD_USUARIO_REGISTRO = 'zz', @COD_ESTACION_REGISTRO = 'pc'")
caso('FLUJO_INSERT sin secuencia agrega una fila nueva', n_filas() == antes + 1, (antes, n_filas()))
sql(LIMPIA)
print('OK:', ok, 'MAL:', mal); sys.exit(1 if mal else 0)
