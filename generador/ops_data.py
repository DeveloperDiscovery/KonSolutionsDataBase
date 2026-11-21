# Datos de ejemplo de confeccion para las etapas O2, O3 y O4 de Operaciones y tiempos estandar.
# Operaciones hoja: (clave, descripcion, proceso, subproceso, tipo, categoria, maquina, tiempo base min, suplemento %, metodo)
# Los tiempos son de ejemplo (polo basico, camisa manga larga y pantalon jean): sirven para ver el modulo funcionando, no son los de tu planta.
HOJAS = [
    # corte
    ('tender',      'TENDER TELA',                       'CORTE', 'TNDDO', 'TENDI', 'D', 'TENDD', 0.300, 10, 'HISTO'),
    ('cortar',      'CORTAR PIEZAS',                     'CORTE', 'CORTE', 'CORTT', 'B', 'CORTV', 0.500, 10, 'HISTO'),
    ('habilitar',   'HABILITAR PIEZAS',                  'CORTE', 'HABIL', 'HABLT', 'D', 'SINMQ', 0.350, 10, 'ESTIM'),
    ('fusionar',    'FUSIONAR ENTRETELA',                'CORTE', 'HABIL', 'FUSNA', 'C', 'FUSIO', 0.400, 10, 'ESTIM'),
    # costura: polo
    ('hombros',     'UNIR HOMBROS',                      'COSTU', 'ARMDO', 'UNPZA', 'B', 'REMA5', 0.450, 12, 'CRONO'),
    ('manga',       'PEGAR MANGA',                       'COSTU', 'ARMDO', 'UNPZA', 'B', 'REMA5', 0.450, 12, 'CRONO'),
    ('costados',    'CERRAR COSTADOS',                   'COSTU', 'ARMDO', 'UNPZA', 'B', 'REMA5', 0.950, 12, 'CRONO'),
    ('collarete',   'COSER COLLARETE DE CUELLO',         'COSTU', 'PEGAD', 'PGCLL', 'A', 'RECUB', 0.400, 12, 'ESTIM'),
    ('cuello',      'PEGAR CUELLO AL CUERPO',            'COSTU', 'PEGAD', 'PGCLL', 'A', 'RECUB', 0.850, 12, 'CRONO'),
    ('dobmanga',    'DOBLADILLO DE MANGA',               'COSTU', 'ARMDO', 'DOBLD', 'C', 'RECUB', 0.280, 10, 'ESTIM'),
    ('dobbajo',     'DOBLADILLO DE BAJO',                'COSTU', 'ARMDO', 'DOBLD', 'C', 'RECUB', 0.600, 10, 'CRONO'),
    ('etimarca',    'PEGAR ETIQUETA DE MARCA',           'COSTU', 'ARMDO', 'ETIQT', 'D', 'RECT1', 0.300, 10, 'ESTIM'),
    ('etitalla',    'PEGAR ETIQUETA DE TALLA',           'COSTU', 'ARMDO', 'ETIQT', 'D', 'RECT1', 0.200, 10, 'ESTIM'),
    ('remate',      'REMATE Y LIMPIEZA',                 'COSTU', 'ARMDO', 'REMLP', 'D', 'SINMQ', 0.400, 10, 'HISTO'),
    # costura: camisa
    ('tapeta',      'PEGAR TAPETA DELANTERA',            'COSTU', 'ARMDO', 'UNPZA', 'B', 'RECT1', 0.550, 12, 'ESTIM'),
    ('bolsillo',    'PEGAR BOLSILLO',                    'COSTU', 'ARMDO', 'BOLPR', 'B', 'RECT1', 0.600, 12, 'ESTIM'),
    ('yugo',        'UNIR YUGO A ESPALDA',               'COSTU', 'ARMDO', 'UNPZA', 'B', 'RECT1', 0.500, 12, 'ESTIM'),
    ('cuelcam',     'COSER CUELLO DE CAMISA',            'COSTU', 'PEGAD', 'PGCLL', 'A', 'RECT1', 0.650, 12, 'ESTIM'),
    ('voltear',     'VOLTEAR Y PESPUNTAR CUELLO',        'COSTU', 'PEGAD', 'PGCLL', 'A', 'RECT1', 0.700, 12, 'ESTIM'),
    ('pegcuelcam',  'PEGAR CUELLO A CUERPO (CAMISA)',    'COSTU', 'PEGAD', 'PGCLL', 'A', 'RECT1', 0.900, 12, 'CRONO'),
    ('cospuno',     'COSER PUNO',                        'COSTU', 'PEGAD', 'PGCLL', 'A', 'RECT1', 0.500, 12, 'ESTIM'),
    ('pegpuno',     'PEGAR PUNO A MANGA',                'COSTU', 'PEGAD', 'PGCLL', 'A', 'RECT1', 0.600, 12, 'ESTIM'),
    ('abertura',    'HACER ABERTURA DE MANGA',           'COSTU', 'ARMDO', 'UNPZA', 'B', 'RECT1', 0.550, 12, 'ESTIM'),
    ('ojal',        'HACER OJAL',                        'COSTU', 'CIERR', 'OJALB', 'A', 'OJALA', 0.070, 10, 'CRONO'),
    ('boton',       'PEGAR BOTON',                       'COSTU', 'CIERR', 'OJALB', 'B', 'BOTON', 0.060, 10, 'CRONO'),
    # costura: pantalon
    ('bolsdel',     'PEGAR BOLSILLO DELANTERO',          'COSTU', 'ARMDO', 'BOLPR', 'B', 'RECT1', 0.550, 12, 'ESTIM'),
    ('bolstra',     'PEGAR BOLSILLO TRASERO',            'COSTU', 'ARMDO', 'BOLPR', 'B', 'RECT1', 0.650, 12, 'ESTIM'),
    ('entrepierna', 'CERRAR ENTREPIERNA',                'COSTU', 'ARMDO', 'UNPZA', 'B', 'REMA5', 0.800, 12, 'CRONO'),
    ('pretina',     'PEGAR PRETINA',                     'COSTU', 'ARMDO', 'BOLPR', 'A', 'RECT2', 1.100, 12, 'CRONO'),
    ('pasador',     'PASAR PASADOR',                     'COSTU', 'ARMDO', 'BOLPR', 'C', 'RECT1', 0.100, 10, 'ESTIM'),
    ('ojalbot',     'OJAL Y BOTON DE PRETINA',           'COSTU', 'CIERR', 'OJALB', 'A', 'OJALA', 0.450, 10, 'ESTIM'),
    ('basta',       'DOBLADILLO DE BASTA',               'COSTU', 'ARMDO', 'DOBLD', 'C', 'RECT1', 0.500, 10, 'ESTIM'),
    ('cierre',      'PEGAR CIERRE',                      'COSTU', 'ARMDO', 'UNPZA', 'A', 'RECT1', 0.950, 12, 'CRONO'),
    # acabado y empaque
    ('calidad',     'CONTROL DE CALIDAD FINAL',          'ACABD', 'CCALD', 'CCALD', 'B', 'SINMQ', 0.500, 10, 'HISTO'),
    ('planchar',    'PLANCHAR PRENDA',                   'ACABD', 'PLNCH', 'PLNCH', 'C', 'PLNCV', 0.550, 10, 'HISTO'),
    ('doblar',      'DOBLAR PRENDA',                     'EMPQE', 'DBLDO', 'DBLDO', 'D', 'SINMQ', 0.250, 10, 'HISTO'),
    ('embolsar',    'EMBOLSAR PRENDA',                   'EMPQE', 'EMBLS', 'EMBLS', 'D', 'SINMQ', 0.200, 10, 'HISTO'),
]
# Operaciones compuestas: (clave, descripcion, subproceso, tipo, [(hija, frecuencia, paralelo con la anterior)])
COMPUESTAS = [
    ('armcuello',  'ARMAR CUELLO POLO',            'PEGAD', 'PGCLL', [('collarete', 1, 0), ('cuello', 1, 0)]),
    ('armmangas',  'ARMAR MANGAS POLO',            'ARMDO', 'UNPZA', [('manga', 2, 0), ('dobmanga', 2, 0)]),
    ('armcuerpo',  'ARMAR CUERPO POLO',            'ARMDO', 'UNPZA', [('hombros', 1, 0), ('costados', 1, 0)]),
    ('termpolo',   'TERMINADO POLO',               'ARMDO', 'REMLP', [('dobbajo', 1, 0), ('etimarca', 1, 0), ('etitalla', 1, 0), ('remate', 1, 0)]),
    ('costpolo',   'COSTURA POLO BASICO',          'ARMDO', 'UNPZA', [('armcuello', 1, 0), ('armmangas', 1, 1), ('armcuerpo', 1, 0), ('termpolo', 1, 0)]),
    ('armdelcam',  'ARMAR DELANTERO CAMISA',       'ARMDO', 'UNPZA', [('tapeta', 2, 0), ('bolsillo', 1, 0)]),
    ('armcuelcam', 'ARMAR CUELLO CAMISA',          'PEGAD', 'PGCLL', [('cuelcam', 1, 0), ('voltear', 1, 0), ('pegcuelcam', 1, 0)]),
    ('armpunos',   'ARMAR PUNOS',                  'PEGAD', 'PGCLL', [('cospuno', 2, 0), ('pegpuno', 2, 0)]),
    ('armmancam',  'ARMAR MANGAS CAMISA',          'ARMDO', 'UNPZA', [('manga', 2, 0), ('abertura', 2, 0)]),
    ('termcam',    'CIERRE Y TERMINADO CAMISA',    'CIERR', 'OJALB', [('costados', 1, 0), ('dobbajo', 1, 0), ('ojal', 8, 0), ('boton', 8, 0), ('remate', 1, 0)]),
    ('costcam',    'COSTURA CAMISA MANGA LARGA',   'ARMDO', 'UNPZA', [('armdelcam', 1, 0), ('yugo', 1, 1), ('armcuelcam', 1, 1), ('armpunos', 1, 1), ('armmancam', 1, 0), ('termcam', 1, 0)]),
    ('armdelpan',  'ARMAR DELANTERO PANTALON',     'ARMDO', 'BOLPR', [('bolsdel', 2, 0), ('cierre', 1, 0)]),
    ('armtraspan', 'ARMAR TRASERO PANTALON',       'ARMDO', 'BOLPR', [('bolstra', 2, 0)]),
    ('cerrpan',    'CERRAR Y PRETINAR PANTALON',   'ARMDO', 'UNPZA', [('costados', 1, 0), ('entrepierna', 1, 0), ('pretina', 1, 0), ('pasador', 7, 0), ('ojalbot', 1, 0)]),
    ('termpan',    'TERMINADO PANTALON',           'ARMDO', 'DOBLD', [('basta', 2, 0), ('remate', 1, 0)]),
    ('costpan',    'COSTURA PANTALON JEAN',        'ARMDO', 'UNPZA', [('armdelpan', 1, 0), ('armtraspan', 1, 1), ('cerrpan', 1, 0), ('termpan', 1, 0)]),
]
# Rutas de ejemplo: (codigo, descripcion, [(proceso, [(subproceso, [operaciones por clave])])])
RUTAS = [
    ('RT0000163', 'RUTA POLO BASICO CUELLO REDONDO', [
        ('CORTE', [('TNDDO', ['tender']), ('CORTE', ['cortar']), ('HABIL', ['habilitar'])]),
        ('COSTU', [('ARMDO', ['costpolo'])]),
        ('ACABD', [('CCALD', ['calidad']), ('PLNCH', ['planchar'])]),
        ('EMPQE', [('DBLDO', ['doblar']), ('EMBLS', ['embolsar'])])]),
    ('RT0000164', 'RUTA CAMISA MANGA LARGA', [
        ('CORTE', [('TNDDO', ['tender']), ('CORTE', ['cortar']), ('HABIL', ['habilitar', 'fusionar'])]),
        ('COSTU', [('ARMDO', ['costcam'])]),
        ('ACABD', [('CCALD', ['calidad']), ('PLNCH', ['planchar'])]),
        ('EMPQE', [('DBLDO', ['doblar']), ('EMBLS', ['embolsar'])])]),
    ('RT0000165', 'RUTA PANTALON JEAN 5 BOLSILLOS', [
        ('CORTE', [('TNDDO', ['tender']), ('CORTE', ['cortar']), ('HABIL', ['habilitar'])]),
        ('COSTU', [('ARMDO', ['costpan'])]),
        ('ACABD', [('CCALD', ['calidad']), ('PLNCH', ['planchar'])]),
        ('EMPQE', [('DBLDO', ['doblar']), ('EMBLS', ['embolsar'])])]),
]
# Estudios de tiempo con elementos para algunas operaciones: clave -> (ritmo %, ciclos, [(elemento, proporcion del tiempo, frecuencia, maquina)])
ESTUDIOS = {
    'cuello':      (105, 10, [('Tomar cuello y cuerpo', 0.08, 1, 0), ('Posicionar y alinear', 0.20, 1, 0), ('Coser contorno del cuello', 0.56, 1, 1), ('Cortar hilos', 0.09, 1, 0), ('Dejar prenda', 0.07, 1, 0)]),
    'hombros':     (100, 10, [('Tomar piezas', 0.12, 1, 0), ('Alinear hombros', 0.18, 1, 0), ('Coser hombros', 0.60, 1, 1), ('Dejar prenda', 0.10, 1, 0)]),
    'costados':    (100, 12, [('Tomar prenda', 0.07, 1, 0), ('Alinear costado izquierdo', 0.10, 1, 0), ('Coser costado izquierdo', 0.32, 1, 1), ('Alinear costado derecho', 0.10, 1, 0), ('Coser costado derecho', 0.32, 1, 1), ('Cortar hilos y dejar', 0.09, 1, 0)]),
    'dobbajo':     (100, 10, [('Doblar el bajo', 0.20, 1, 0), ('Coser el bajo', 0.65, 1, 1), ('Cortar hilos', 0.15, 1, 0)]),
    'manga':       (100, 10, [('Tomar manga y cuerpo', 0.10, 1, 0), ('Posicionar', 0.20, 1, 0), ('Coser contorno', 0.60, 1, 1), ('Dejar', 0.10, 1, 0)]),
    'pretina':     (105, 10, [('Tomar pretina y prenda', 0.07, 1, 0), ('Posicionar y encuadrar', 0.20, 1, 0), ('Coser parte superior', 0.30, 1, 1), ('Coser parte inferior', 0.30, 1, 1), ('Cortar hilos', 0.07, 1, 0), ('Dejar prenda', 0.06, 1, 0)]),
    'cierre':      (105, 10, [('Tomar piezas', 0.08, 1, 0), ('Posicionar cierre', 0.22, 1, 0), ('Coser lado izquierdo', 0.30, 1, 1), ('Coser lado derecho', 0.30, 1, 1), ('Cortar hilos y dejar', 0.10, 1, 0)]),
    'entrepierna': (100, 10, [('Tomar prenda', 0.08, 1, 0), ('Alinear entrepierna', 0.17, 1, 0), ('Coser entrepierna', 0.65, 1, 1), ('Dejar', 0.10, 1, 0)]),
    'ojal':        (100, 30, [('Colocar tela', 0.30, 1, 0), ('Ojalar', 0.55, 1, 1), ('Retirar', 0.15, 1, 0)]),
}
# Operaciones con una version anterior (borrador estimado que quedo obsoleto) para mostrar el historial: clave -> tiempo base anterior
VERSION_PREVIA = {'cuello': 0.900, 'costados': 1.050, 'pretina': 1.200}
