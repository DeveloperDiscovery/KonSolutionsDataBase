# Pruebas de PROC_NOTIFICACIONES_APROBACIONES_SHOWBYID (script 45). Usa sqlx.sh del entorno de pruebas: uso  python3 t_notificaciones_ficha_45.py
import subprocess, os, re, sys
SC = os.environ.get('SC', '/tmp/claude-0/-home-user-Allice/5947354e-9edb-5294-8ec5-bc298563ed8a/scratchpad')
DB = os.environ.get('DB', 'KON45')
def sql(t):
    open('/tmp/_t45.sql', 'w').write(t)
    r = subprocess.run(['bash', SC + '/sqlx.sh', '/tmp/_t45.sql'], capture_output=True, text=True, env={**os.environ, 'DB': DB})
    return r.stdout + r.stderr
def conjuntos(out):
    """los resultados de un EXEC: lista de (columnas, filas). sqlcmd no separa los conjuntos: cada uno empieza con su encabezado y una linea de guiones"""
    lineas = [l.rstrip('\r') for l in out.split('\n') if l.strip() and not re.match(r'^\(\d+ rows? affected\)', l)]
    res = []
    for k, ln in enumerate(lineas):
        if set(ln.replace(' ', '')) == {'-'} and k > 0:
            res.append((lineas[k - 1].split(), []))
        elif ln.startswith('Msg '):
            res.append((['ERROR'], [[ln]]))
        elif res and not (k + 1 < len(lineas) and set(lineas[k + 1].replace(' ', '')) == {'-'}):
            res[-1][1].append(ln.split())
    return res
LIMPIA = """DELETE ENTORNO.NOTIFICACIONES_EJECUCION WHERE NUM_NOTIFICACION = 9101
DELETE ENTORNO.NOTIFICACIONES_FLUJO WHERE NUM_NOTIFICACION = 9101
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES ON
DELETE ENTORNO.NOTIFICACIONES WHERE NUM_NOTIFICACION = 9101
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES OFF
DELETE ENTORNO.TIPOS_NOTIFICACION_ACCIONES WHERE COD_TIPO_NOTIFICACION = N'ZZ1'
DELETE ENTORNO.TIPOS_NOTIFICACION WHERE COD_TIPO_NOTIFICACION = N'ZZ1'
DELETE ESTANDAR.ESTADOS WHERE COD_TIPO_ESTADO = 7 AND COD_ESTADO IN (1, 20, 30, 40)
DELETE SEGURIDAD.USUARIOS WHERE COD_USUARIO IN ('noti', 'ana', 'beto', 'zeta')
"""
def fixture(cmd_a="N'SELECT 1'", cmd_r="N'SELECT 2'", cmd_o="N'SELECT 3'", ana_ultimo=1, beto_vig=0):
    return LIMPIA + f"""
INSERT SEGURIDAD.USUARIOS (COD_USUARIO, DES_USUARIO) VALUES ('noti', N'Notificador'), ('ana', N'Ana'), ('beto', N'Beto'), ('zeta', N'Ajeno')
INSERT ESTANDAR.ESTADOS (COD_TIPO_ESTADO, COD_ESTADO, DES_ESTADO) VALUES (7, 1, N'Pendiente'), (7, 20, N'Aprobado'), (7, 30, N'Rechazado'), (7, 40, N'Observado')
INSERT ENTORNO.TIPOS_NOTIFICACION (COD_TIPO_NOTIFICACION) VALUES (N'ZZ1')
INSERT ENTORNO.TIPOS_NOTIFICACION_ACCIONES (COD_TIPO_NOTIFICACION, NUM_SECUENCIA, DES_ACCION, FLG_LECTURA, FLG_APROBAR, FLG_RECHAZO, FLG_OBSERVAR, COD_TIPO_ESTADO, COD_ESTADO) VALUES
 (N'ZZ1', 1, N'FIRMAR', 0, 1, 0, 0, 7, 20), (N'ZZ1', 2, N'RECHAZAR', 0, 0, 1, 0, 7, 30), (N'ZZ1', 3, N'OBSERVAR', 0, 0, 0, 1, 7, 40)
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES ON
INSERT ENTORNO.NOTIFICACIONES (NUM_NOTIFICACION, DES_NOTIFICACION, COD_TIPO_NOTIFICACION, COD_TIPO_ESTADO, COD_ESTADO, COD_USUARIO_NOTIFICADOR) VALUES (9101, N'ZZ', N'ZZ1', 7, 1, 'noti')
SET IDENTITY_INSERT ENTORNO.NOTIFICACIONES OFF
INSERT ENTORNO.NOTIFICACIONES_FLUJO (NUM_NOTIFICACION, NUM_SECUENCIA, COD_USUARIO, NUM_ORDEN_APROBACION, FLG_APROBADOR, FLG_ULTIMO, FLG_VIGENTE, COD_TIPO_ESTADO, COD_ESTADO, DES_COMMANDSQL_APROBAR, DES_COMMANDSQL_RECHAZAR, DES_COMMANDSQL_OBSERVAR) VALUES
 (9101, 1, 'ana', 1, 1, {ana_ultimo}, 1, 7, 1, {cmd_a}, {cmd_r}, {cmd_o}),
 (9101, 2, 'beto', 2, 1, 1, {beto_vig}, 7, 1, N'SELECT 1', N'SELECT 2', N'SELECT 3')
"""
def ficha(usr=None):
    arg = f", @COD_USUARIO = '{usr}'" if usr else ""
    return conjuntos(sql(f"EXEC dbo.PROC_NOTIFICACIONES_APROBACIONES_SHOWBYID @NUM_NOTIFICACION = 9101{arg}"))
ok = mal = 0
def caso(nombre, cond, detalle=''):
    global ok, mal
    if cond: ok += 1; print('OK  ' + nombre)
    else: mal += 1; print('MAL ' + nombre + (' -> ' + str(detalle)[:300] if detalle else ''))
def acciones(c): return c[3][1] if len(c) > 3 else []
def cod(c): return [f[1] if len(f) > 1 else None for f in acciones(c)]
def hay_ficha(c): return len(c) > 0 and len(c[0][1]) == 1 and 'NUM_NOTIFICACION' in c[0][0]
def filas_historial(c): return len(c[2][1]) if len(c) > 2 else 0

sql(fixture())
c = ficha('ana')
caso('el aprobador vigente ve la ficha', hay_ficha(c), c[:1])
caso('el aprobador vigente ve las 3 acciones, en el orden del tipo', [x for x in cod(c)] and cod(c) == ['APROBAR', 'RECHAZAR', 'OBSERVAR'], c)
caso('las acciones no traen texto SQL', all('SELECT' not in ' '.join(f) for f in acciones(c)), acciones(c))
caso('trae el historial de los dos del flujo', filas_historial(c) == 2, c)
c = ficha('zeta')
caso('quien no participa no ve la ficha ni nada', not hay_ficha(c) and all(len(s[1]) == 0 for s in c[1:]), c)
c = ficha('noti')
caso('el notificador ve la ficha', hay_ficha(c))
caso('el notificador no tiene acciones (no es aprobador)', cod(c) == [], c)
c = ficha('beto')
caso('un aprobador que aun no es vigente ve la ficha', hay_ficha(c))
caso('...pero sin acciones', cod(c) == [], c)
sql(fixture(cmd_r="NULL"))
caso('una accion sin comando guardado no se ofrece', cod(ficha('ana')) == ['APROBAR', 'OBSERVAR'], ficha('ana'))
sql(fixture(cmd_r="N'   '"))
caso('un comando en blanco tampoco', cod(ficha('ana')) == ['APROBAR', 'OBSERVAR'], ficha('ana'))
sql(fixture(cmd_a="NULL", ana_ultimo=0))
caso('aprobar en un nivel intermedio se ofrece aunque no tenga comando (solo pasa el turno)', cod(ficha('ana')) == ['APROBAR', 'RECHAZAR', 'OBSERVAR'], ficha('ana'))
sql(fixture(cmd_a="NULL", ana_ultimo=1))
caso('aprobar en el ultimo nivel sin comando no se ofrece', cod(ficha('ana')) == ['RECHAZAR', 'OBSERVAR'], ficha('ana'))
sql(fixture())
sql("INSERT ENTORNO.NOTIFICACIONES_EJECUCION (NUM_NOTIFICACION, NUM_SECUENCIA, DES_ACCION, DES_COMMANDSQL, COD_TIPO_ESTADO, COD_ESTADO) VALUES (9101, 1, N'LEER', N'UPDATE X SET A=9', 7, 1)")
c = ficha(None)
caso('sin usuario se comporta como antes (lee NOTIFICACIONES_EJECUCION)', hay_ficha(c) and len(acciones(c)) == 1 and 'UPDATE' in ' '.join(acciones(c)[0]), c)
sql("EXEC dbo.PROC_NOTIFICACIONES_APROBACIONES_ACCION 9101, 'APROBAR', 'ana', 'pc' ")
c = ficha('ana')
caso('despues de actuar ya no tiene acciones', cod(c) == [], c)
sql(LIMPIA + "DELETE ENTORNO.NOTIFICACIONES_EJECUCION WHERE NUM_NOTIFICACION = 9101")
print('OK:', ok, 'MAL:', mal)
sys.exit(1 if mal else 0)
