# -*- coding: utf-8 -*-
"""Genera SQL/90_CARGA_CATALOGO_TEXTIL.sql: ~1000 productos del rubro textil (prendas, telas, hilos y avios) con sus
grupos, familias, subfamilias, especificaciones tecnicas y plantillas, usando los procedimientos estandar.
Determinista (semilla fija). Uso: python3 gen_carga_textil.py > ../90_CARGA_CATALOGO_TEXTIL.sql"""
import random, unicodedata, sys
rng = random.Random(90)
def asc(s): return unicodedata.normalize('NFKD', s).encode('ascii', 'ignore').decode()
def q(s): return "N'" + asc(s).replace("'", "''") + "'"

# ---------------------------------------------------------------- colores (se suman a COLORES DE PRENDA, 00012)
COLORES_NUEVOS = [("NEGRO","#000000"),("ROJO","#cc0000"),("AZUL ROYAL","#1f3fbf"),("CELESTE","#87ceeb"),("VERDE","#2e8b57"),
 ("VERDE OLIVA","#6b8e23"),("VERDE BOTELLA","#06402b"),("AMARILLO","#ffd700"),("NARANJA","#ff8c00"),("MOSTAZA","#d4a017"),
 ("VINO","#722f37"),("TURQUESA","#30d5c8"),("LILA","#c8a2c8"),("CAMELLO","#c19a6b"),("ARENA","#e0cda9"),("CARBON","#36454f"),
 ("JASPE GRIS","#a9a9a9"),("ACERO","#71797e"),("CORAL","#ff7f50"),("MENTA","#98ff98"),("HUESO","#f2eadd"),("PLOMO OSCURO","#3b3b3b")]
COLORES_BASE = ["CREMA","VERDE LIMON","CAOBA","FUCSIA","BEIGE","MARRON","GRIS","PLOMO","MORADO","NAVY","BLANCO","PINK"]
COLORES = COLORES_BASE + [c for c,_ in COLORES_NUEVOS]
COLORES_BASICOS = ["BLANCO","NEGRO","NAVY","GRIS","JASPE GRIS","ROJO","AZUL ROYAL","CELESTE","VERDE OLIVA","BEIGE","CREMA","VINO","MOSTAZA","CARBON"]

# ---------------------------------------------------------------- catalogo de especificaciones nuevas
# (codigo, descripcion, singular, tipo, unidad, prefijo, sufijo, entero, decimal, items)
SPECS = [
 ("K_COMP","COMPOSICION","COMPOSICION","LST",None,None,None,None,None,
  ["100% ALGODON","100% POLIESTER","95% ALGODON 5% ELASTANO","97% ALGODON 3% ELASTANO","60% ALGODON 40% POLIESTER","65% POLIESTER 35% ALGODON",
   "50% ALGODON 50% POLIESTER","100% VISCOSA","70% VISCOSA 30% POLIESTER","100% NYLON","100% ACRILICO","92% POLIESTER 8% ELASTANO","100% ELASTANO"]),
 ("K_ANCHO","ANCHOS DE TELA","ANCHO DE TELA","LST",None,None,None,None,None,[("%d CM" % v, v) for v in (70,80,90,100,112,140,150,160,180,190)]),
 ("K_GRAM","GRAMAJES DE TELA","GRAMAJE DE TELA","LST",None,None,None,None,None,[("%d G/M2" % v, v) for v in (30,40,50,60,70,80,100,110,120,130,140,160,170,180,190,200,210,220,230,240,260,280,300,320,340,400)]),
 ("K_TIT","TITULOS DE HILO","TITULO DE HILO","LST",None,None,None,None,None,
  ["NE 10/1","NE 16/1","NE 20/1","NE 24/1","NE 26/1","NE 30/1","NE 36/1","NE 40/1","NE 50/1","NE 60/1","NE 20/2","NE 30/2","NE 40/2","NE 60/2",
   "75/36 DTEX","100/48 DTEX","150/48 DTEX","150/96 DTEX","20 DENIER","40 DENIER","70 DENIER"]),
 ("K_TEX","TEX DE HILO DE COSER","TEX DE HILO DE COSER","LST",None,None,None,None,None,
  ["TEX 18","TEX 24","TEX 27","TEX 30","TEX 35","TEX 40","TEX 50","TEX 60","TEX 70","TEX 80","TEX 105"]),
 ("K_MET","METRAJES DE CONO","METRAJE DE CONO","LST",None,None,None,None,None,["1000 M","2000 M","3000 M","5000 M","10000 M"]),
 ("K_MAT","MATERIALES DE AVIO","MATERIAL DE AVIO","LST",None,None,None,None,None,
  ["POLIESTER","NACAR","METAL","MADERA","COROZO","ABS","PLASTICO RECICLADO","ALUMINIO","LATON","ACERO INOXIDABLE"]),
 ("K_DBOT","DIAMETROS DE BOTON","DIAMETRO DE BOTON","LST",None,None,None,None,None,
  ["14 LIGNES","16 LIGNES","18 LIGNES","20 LIGNES","22 LIGNES","24 LIGNES","28 LIGNES","32 LIGNES","36 LIGNES","40 LIGNES"]),
 ("K_ORIF","TIPOS DE ORIFICIO","TIPO DE ORIFICIO","LST",None,None,None,None,None,["2 HUECOS","4 HUECOS","CON PIE"]),
 ("K_LONG","LONGITUDES DE CIERRE","LONGITUD DE CIERRE","LST",None,None,None,None,None,
  ["10 CM","12 CM","15 CM","18 CM","20 CM","25 CM","30 CM","35 CM","40 CM","45 CM","50 CM","60 CM","70 CM","80 CM"]),
 ("K_TOPE","TIPOS DE TOPE","TIPO DE TOPE","LST",None,None,None,None,None,["ABIERTO","CERRADO","ABIERTO DOBLE CURSOR"]),
 ("K_METI","MATERIALES DE ETIQUETA","MATERIAL DE ETIQUETA","LST",None,None,None,None,None,
  ["SATEN","TAFETA","POLIESTER LISO","ALGODON","TYVEK","PAPEL COUCHE","CUERO SINTETICO","TERMOADHESIVA"]),
 ("K_ACIN","ANCHOS DE CINTA","ANCHO DE CINTA","LST",None,None,None,None,None,
  ["6 MM","8 MM","10 MM","12 MM","15 MM","20 MM","25 MM","30 MM","38 MM","40 MM","50 MM"]),
 ("K_DBRO","DIAMETROS DE BROCHE","DIAMETRO DE BROCHE","LST",None,None,None,None,None,["10 MM","12 MM","15 MM","17 MM","20 MM"]),
 ("K_TPAN","TALLAS DE PANTALON","TALLA DE PANTALON","LST",None,None,None,None,None,["28","30","32","34","36","38","40","42"]),
]
# especificaciones ya existentes que se reutilizan
S_TALLA, S_USUARIO, S_COLOR, S_GRAMAJE = "00010", "00011", "00012", "K_GRAM"
EXTRA = {"K_ANCHO": "CMT", "K_GRAM": "GRM"}   # especificaciones cuyos items llevan valor numerico y unidad (como TACONES)
S_COMP, S_ANCHO, S_TITULO, S_TEX, S_METRAJE, S_MAT, S_DIAM_BOT, S_ORIF, S_LONG, S_TOPE, S_MAT_ETI, S_ANCHO_CINTA, S_DIAM_BRO, S_TALLA_PAN = \
    "K_COMP","K_ANCHO","K_TIT","K_TEX","K_MET","K_MAT","K_DBOT","K_ORIF","K_LONG","K_TOPE","K_METI","K_ACIN","K_DBRO","K_TPAN"

# ---------------------------------------------------------------- estructura: (grupo, fam_desc, fam_alias, tipo, unidad, subs[(desc, alias)])
GRUPO_NUEVO = ("00011","TELA ACABADA","TAC","KGM")
FAMILIAS_NUEVAS = [  # grupo, desc, alias, tipo, unidad, subs
 ("00011","JERSEY","JER","COM","KGM",[("ALGODON","ALG"),("ALGODON ELASTANO","ALE"),("POLIESTER ALGODON","PAL"),("POLIESTER","POL")]),
 ("00011","PIQUE","PIQ","COM","KGM",[("ALGODON","ALG"),("POLIESTER ALGODON","PAL"),("POLIESTER","POL")]),
 ("00011","RIB","RIB","COM","KGM",[("ALGODON","ALG"),("ALGODON ELASTANO","ALE")]),
 ("00011","FRENCH TERRY","FTE","COM","KGM",[("ALGODON","ALG"),("POLIESTER ALGODON","PAL")]),
 ("00011","POPELINA","POP","COM","KGM",[("ALGODON","ALG"),("POLIESTER ALGODON","PAL")]),
 ("00011","DENIM","DEN","COM","KGM",[("ALGODON","ALG"),("ALGODON ELASTANO","ALE")]),
 ("00011","DRILL","DRI","COM","KGM",[("ALGODON","ALG"),("ALGODON ELASTANO","ALE")]),
 ("00011","FRANELA","FRA","COM","KGM",[("ALGODON","ALG")]),
 ("00008","BOTONES","BOT","COM","NIU",[("CAMISERO","CAM"),("PANTALONERO","PAN"),("DE PRESION","PRS"),("ESTILIZADO","EST")]),
 ("00008","CIERRES","CIE","COM","NIU",[("METAL","MET"),("NYLON COIL","NYL"),("INVISIBLE","INV"),("INJERTADO VISLON","INJ")]),
 ("00008","ENTRETELAS","ENT","COM","MTR",[("TEJIDA","TEJ"),("NO TEJIDA","NTE"),("DE PUNTO","PUN")]),
 ("00008","ETIQUETAS","ETI","COM","NIU",[("DE MARCA","MAR"),("DE TALLA","TAL"),("DE COMPOSICION Y CUIDADO","CUI"),("DE ORIGEN","ORI"),("COLGANTE HANG TAG","HAN")]),
 ("00008","ELASTICOS Y CINTAS","ELA","COM","MTR",[("ELASTICO PLANO","PLA"),("ELASTICO TEJIDO","TEJ"),("CINTA GROSGRAIN","GRO"),("CINTA DE ALGODON","ALG"),("CORDON","COR")]),
 ("00008","BROCHES Y REMACHES","BRO","COM","NIU",[("BROCHE DE PRESION","PRE"),("REMACHE","REM"),("OJALILLO","OJA")]),
 ("00001","POLO","POL","IND","NIU",[("PIQUE MANGA CORTA","PMC"),("PIQUE MANGA LARGA","PML"),("CON BOLSILLO","CBO")]),
 ("00001","CAMISA","CMS","IND","NIU",[("MANGA LARGA CASUAL","MLC"),("MANGA CORTA","MCO"),("OXFORD","OXF")]),
 ("00001","PANTALON","PAN","IND","NIU",[("JEAN 5 BOLSILLOS","J5B"),("DRILL CHINO","CHI"),("JOGGER","JOG"),("CARGO","CAR")]),
 ("00001","SHORT","SHO","IND","NIU",[("BERMUDA","BER"),("DEPORTIVO","DEP")]),
 ("00001","POLERA","PLR","IND","NIU",[("CON CAPUCHA","CAP"),("CUELLO REDONDO","CRE"),("CON CIERRE","CCI")]),
 ("00001","CASACA","CSC","IND","NIU",[("BOMBER","BOM"),("JEAN","JEA"),("CORTAVIENTO","COR")]),
 ("00001","VESTIDO","VES","IND","NIU",[("CASUAL","CAS"),("DE PUNTO","PUN")]),
 ("00001","FALDA","FAL","IND","NIU",[("EVASE","EVA"),("LAPIZ","LAP")]),
]
SUBS_EN_FAMILIAS_EXISTENTES = [  # grupo, fam_alias (existente), subs nuevas, tipo, unidad
 ("00001","TSH",[("MANGA LARGA","MLA"),("SIN MANGAS","SMA"),("CUELLO PICO","CPI")],"IND","NIU"),
 ("00008","HIL",[("POLIESTER 100%","POL"),("POLIESTER CORE SPUN","COR"),("ALGODON MERCERIZADO","ALG"),("NYLON","NYL"),("POLIESTER TEXTURIZADO","TEX")],"COM","NIU"),
]

# ---------------------------------------------------------------- plantillas por subfamilia: (grupo, fam_alias, sub_alias) -> [(spec, tipoReg)]
TPL = {}
def tpl(g, f, s, specs): TPL[(g, f, s)] = specs
PRENDA_TPL = [(S_COLOR,"FIL"),(S_TALLA,"COL"),(S_USUARIO,"DAT")]
PANT_TPL = [(S_COLOR,"FIL"),(S_TALLA_PAN,"COL"),(S_USUARIO,"DAT")]

# ---------------------------------------------------------------- productos
PRODUCTOS = []   # dict(g,f,s,unidad,tipo,prop,specs=[(spec,valor)])
def add(g, f, s, unidad, tipo, prop, specs): PRODUCTOS.append(dict(g=g, f=f, s=s, u=unidad, t=tipo, p=prop, specs=specs))
def lotes_ps(filas, k=400):
    return ("\n").join(("INSERT @ps VALUES\n" if i else "") + ",\n".join(filas[i:i+k]) for i in range(0, len(filas), k))
def lotes(cabecera, filas, k=400):
    return "\n".join(cabecera + "\n" + ",\n".join(filas[i:i+k]) for i in range(0, len(filas), k))
def reparte(total, n):  # reparte total entre n grupos
    b, r = divmod(total, n); return [b + (1 if i < r else 0) for i in range(n)]
def combos(listas, n):  # n combinaciones distintas, sin repetir, de producto cartesiano de listas
    import itertools
    todas = list(itertools.product(*listas)); rng.shuffle(todas); return todas[:n]

# --- TELA ACABADA (190)
TA = [("JER","ALG",[140,160,180,200,220],[150,160,180,190]),("JER","ALE",[160,180,200,220],[150,160,180]),("JER","PAL",[140,160,180,200],[150,160,180]),("JER","POL",[120,140,160],[150,160,180]),
      ("PIQ","ALG",[190,210,230],[150,160,180]),("PIQ","PAL",[190,210,230],[150,160,180]),("PIQ","POL",[170,190,210],[150,160,180]),
      ("RIB","ALG",[220,260,300],[70,80,90]),("RIB","ALE",[240,280,320],[70,80,90]),("FTE","ALG",[240,280,320],[150,160,180]),("FTE","PAL",[240,280,320],[150,160,180]),
      ("POP","ALG",[110,120,130],[140,150,160]),("POP","PAL",[110,120,130],[140,150,160]),("DEN","ALG",[280,340,400],[140,150,160]),("DEN","ALE",[280,340,400],[140,150,160]),
      ("DRI","ALG",[220,260,280],[140,150,160]),("DRI","ALE",[220,260,280],[140,150,160]),("FRA","ALG",[140,160,180],[150,160,180])]
for (f, s, gr, an), n in zip(TA, reparte(190, len(TA))):
    tpl("00011", f, s, [(S_COLOR,"FIL"),(S_GRAMAJE,"FIL"),(S_ANCHO,"FIL")])
    for c, g_, a in combos([COLORES, gr, an], n): add("00011", f, s, "KGM", "COM", None, [(S_COLOR,c),(S_GRAMAJE,"%d G/M2" % g_),(S_ANCHO,"%d CM" % a)])

# --- TELA CRUDA (80)  (familias/subfamilias existentes): sin color
TC = [("TPL","DNM","100% ALGODON",[280,340,400],[140,150]),("TPL","DRL","100% ALGODON",[220,260,280],[140,150]),("TPL","POP","65% POLIESTER 35% ALGODON",[110,120,130],[140,150]),
      ("TPL","TWL","100% ALGODON",[180,220,260],[140,150]),("TPL","OXF","100% ALGODON",[120,140,160],[140,150]),("TPL","GAB","65% POLIESTER 35% ALGODON",[200,240,280],[140,150]),
      ("TPL","BTS","100% ALGODON",[60,70,80],[140,150]),("TPL","PER","60% ALGODON 40% POLIESTER",[100,110,120],[140,150]),
      ("TPN","JSM","100% ALGODON",[140,160,180,200],[150,180]),("TPN","JDB","100% ALGODON",[180,200,220],[150,180]),("TPN","INT","100% ALGODON",[180,200,220],[150,180]),
      ("TPN","FTE","60% ALGODON 40% POLIESTER",[240,280,320],[150,180]),("TPN","PIQ","100% ALGODON",[190,210,230],[150,180]),("TPN","RIB","95% ALGODON 5% ELASTANO",[220,260,300],[70,80]),
      ("TPN","FLP","100% POLIESTER",[260,300,340],[150,180]),("TPN","FRN","100% ALGODON",[140,160,180],[150,180])]
for (f, s, comp, gr, an), n in zip(TC, reparte(80, len(TC))):
    tpl("00003", f, s, [(S_COMP,"FIL"),(S_GRAMAJE,"FIL"),(S_ANCHO,"FIL")])
    for g_, a in combos([gr, an], min(n, len(gr)*len(an))) + [(rng.choice(gr), rng.choice(an)) for _ in range(max(0, n - len(gr)*len(an)))]:
        add("00003", f, s, "KGM", "COM", None, [(S_COMP,comp),(S_GRAMAJE,"%d G/M2" % g_),(S_ANCHO,"%d CM" % a)])
# (si faltan combinaciones distintas se repite la combinacion con otro correlativo: son lotes distintos del mismo articulo)

# --- HILO DE TEJER (100): subfamilias existentes
HT = [("SPU","CRD",["100% ALGODON","60% ALGODON 40% POLIESTER"],["NE 10/1","NE 16/1","NE 20/1","NE 24/1"]),
      ("SPU","PEI",["100% ALGODON","95% ALGODON 5% ELASTANO"],["NE 24/1","NE 26/1","NE 30/1","NE 36/1","NE 40/1","NE 50/1","NE 60/1"]),
      ("SPU","CMP",["100% ALGODON"],["NE 20/1","NE 24/1","NE 30/1","NE 36/1","NE 40/1"]),
      ("SPU","AIJ",["100% POLIESTER","65% POLIESTER 35% ALGODON"],["NE 20/1","NE 30/1","NE 40/1"]),
      ("HTC","ELA",["100% ELASTANO"],["20 DENIER","40 DENIER","70 DENIER"]),
      ("HFL","DTY",["100% POLIESTER","100% NYLON"],["75/36 DTEX","100/48 DTEX","150/48 DTEX","150/96 DTEX"]),
      ("HFL","ATY",["100% POLIESTER"],["150/48 DTEX","150/96 DTEX"]),
      ("HFL","TXT",["100% POLIESTER","100% NYLON"],["75/36 DTEX","100/48 DTEX","150/48 DTEX"]),
      ("HCO","SPU",["100% POLIESTER"],["NE 20/2","NE 30/2","NE 40/2"]),
      ("HCO","RET",["100% ALGODON"],["NE 20/2","NE 30/2","NE 40/2","NE 60/2"])]
for (f, s, comps, tit), n in zip(HT, reparte(100, len(HT))):
    tpl("00002", f, s, [(S_COMP,"FIL"),(S_TITULO,"FIL"),(S_COLOR,"FIL")])
    for cm, t_, c in combos([comps, tit, COLORES_BASICOS + ["CREMA","BEIGE","MARRON"]], n): add("00002", f, s, "KGM", "COM", None, [(S_COMP,cm),(S_TITULO,t_),(S_COLOR,c)])

# --- AVIOS: hilo de costura (110)
HC = [("POL","POLIESTER 100%"),("COR","POLIESTER CORE SPUN"),("ALG","ALGODON MERCERIZADO"),("NYL","NYLON"),("TEX","POLIESTER TEXTURIZADO")]
for (s, _), n in zip(HC, reparte(110, len(HC))):
    tpl("00008", "HIL", s, [(S_TEX,"FIL"),(S_METRAJE,"FIL"),(S_COLOR,"FIL")])
    tex = {"POL":["TEX 24","TEX 27","TEX 30","TEX 40","TEX 60","TEX 70"],"COR":["TEX 24","TEX 27","TEX 35","TEX 40","TEX 50","TEX 60"],"ALG":["TEX 18","TEX 24","TEX 30","TEX 40","TEX 60"],
           "NYL":["TEX 35","TEX 40","TEX 70","TEX 80","TEX 105"],"TEX":["TEX 27","TEX 30","TEX 40"]}[s]
    for tx, m, c in combos([tex, ["1000 M","3000 M","5000 M","10000 M"], COLORES], n): add("00008", "HIL", s, "NIU", "COM", None, [(S_TEX,tx),(S_METRAJE,m),(S_COLOR,c)])

# --- AVIOS: botones (70)
BO = [("CAM",["POLIESTER","NACAR","COROZO"],["14 LIGNES","16 LIGNES","18 LIGNES"]),("PAN",["METAL","POLIESTER","LATON"],["24 LIGNES","28 LIGNES","32 LIGNES","36 LIGNES"]),
      ("PRS",["METAL","LATON","ABS"],["16 LIGNES","18 LIGNES","20 LIGNES","24 LIGNES"]),("EST",["MADERA","NACAR","METAL","PLASTICO RECICLADO"],["20 LIGNES","22 LIGNES","28 LIGNES","32 LIGNES","40 LIGNES"])]
for (s, mats, dia), n in zip(BO, reparte(70, len(BO))):
    tpl("00008", "BOT", s, [(S_MAT,"FIL"),(S_DIAM_BOT,"FIL"),(S_ORIF,"FIL"),(S_COLOR,"FIL")])
    for m, d, o, c in combos([mats, dia, ["2 HUECOS","4 HUECOS","CON PIE"], COLORES_BASICOS], n): add("00008", "BOT", s, "NIU", "COM", None, [(S_MAT,m),(S_DIAM_BOT,d),(S_ORIF,o),(S_COLOR,c)])

# --- AVIOS: cierres (60)
CI = [("MET",["15 CM","18 CM","20 CM","50 CM","60 CM","70 CM","80 CM"],["ABIERTO","CERRADO"]),("NYL",["12 CM","15 CM","18 CM","20 CM","25 CM","30 CM","40 CM","50 CM","60 CM"],["ABIERTO","CERRADO","ABIERTO DOBLE CURSOR"]),
      ("INV",["12 CM","15 CM","18 CM","20 CM","25 CM"],["CERRADO"]),("INJ",["40 CM","50 CM","60 CM","70 CM","80 CM"],["ABIERTO","ABIERTO DOBLE CURSOR"])]
for (s, lo, to), n in zip(CI, reparte(60, len(CI))):
    tpl("00008", "CIE", s, [(S_LONG,"FIL"),(S_TOPE,"FIL"),(S_COLOR,"FIL")])
    for l_, t_, c in combos([lo, to, COLORES_BASICOS], n): add("00008", "CIE", s, "NIU", "COM", None, [(S_LONG,l_),(S_TOPE,t_),(S_COLOR,c)])

# --- AVIOS: entretelas (30)
for s, n in zip(["TEJ","NTE","PUN"], reparte(30, 3)):
    tpl("00008", "ENT", s, [(S_GRAMAJE,"FIL"),(S_ANCHO,"FIL"),(S_COLOR,"FIL")])
    for g_, a, c in combos([[30,40,50,60,70,80],[90,100,112,150],["BLANCO","NEGRO"]], n): add("00008", "ENT", s, "MTR", "COM", None, [(S_GRAMAJE,"%d G/M2" % g_),(S_ANCHO,"%d CM" % a),(S_COLOR,c)])

# --- AVIOS: etiquetas (40)
for s, n in zip(["MAR","TAL","CUI","ORI","HAN"], reparte(40, 5)):
    esp = [(S_MAT_ETI,"FIL"),(S_COLOR,"FIL")] + ([(S_TALLA,"COL")] if s == "TAL" else [])
    tpl("00008", "ETI", s, esp)
    listas = [["SATEN","TAFETA","POLIESTER LISO","ALGODON","TERMOADHESIVA"] if s != "HAN" else ["PAPEL COUCHE","CUERO SINTETICO","TYVEK"], COLORES_BASICOS]
    if s == "TAL": listas.append(["XS","S","M","L","XL","2XL"])
    for cb in combos(listas, n):
        sp = [(S_MAT_ETI,cb[0]),(S_COLOR,cb[1])] + ([(S_TALLA,cb[2])] if s == "TAL" else [])
        add("00008", "ETI", s, "NIU", "COM", None, sp)

# --- AVIOS: elasticos y cintas (40)
for s, n in zip(["PLA","TEJ","GRO","ALG","COR"], reparte(40, 5)):
    tpl("00008", "ELA", s, [(S_ANCHO_CINTA,"FIL"),(S_COLOR,"FIL")])
    for w, c in combos([["6 MM","8 MM","10 MM","12 MM","15 MM","20 MM","25 MM","30 MM","38 MM","40 MM","50 MM"], COLORES_BASICOS], n): add("00008", "ELA", s, "MTR", "COM", None, [(S_ANCHO_CINTA,w),(S_COLOR,c)])

# --- AVIOS: broches y remaches (30)
for s, n in zip(["PRE","REM","OJA"], reparte(30, 3)):
    tpl("00008", "BRO", s, [(S_DIAM_BRO,"FIL"),(S_MAT,"FIL"),(S_COLOR,"FIL")])
    for d, m, c in combos([["10 MM","12 MM","15 MM","17 MM","20 MM"], ["METAL","LATON","ALUMINIO","ACERO INOXIDABLE"], ["NEGRO","BLANCO","GRIS","CARBON","ACERO"]], n): add("00008", "BRO", s, "NIU", "COM", None, [(S_DIAM_BRO,d),(S_MAT,m),(S_COLOR,c)])

# --- PRENDAS (250)
PR = [("TSH","MCO"),("TSH","MLA"),("TSH","SMA"),("TSH","CPI"),("POL","PMC"),("POL","PML"),("POL","CBO"),("CMS","MLC"),("CMS","MCO"),("CMS","OXF"),
      ("PAN","J5B"),("PAN","CHI"),("PAN","JOG"),("PAN","CAR"),("SHO","BER"),("SHO","DEP"),("PLR","CAP"),("PLR","CRE"),("PLR","CCI"),
      ("CSC","BOM"),("CSC","JEA"),("CSC","COR"),("VES","CAS"),("VES","PUN"),("FAL","EVA"),("FAL","LAP")]
TALLAS = ["XS","S","M","L","XL","2XL"]
for (f, s), n in zip(PR, reparte(250, len(PR))):
    pant = f in ("PAN","SHO","FAL") and f != "FAL"
    tpl("00001", f, s, PANT_TPL if pant else PRENDA_TPL)
    usu = {"PAN":["HOMBRE","MUJER","UNISEX"],"SHO":["HOMBRE","MUJER","NINO"],"FAL":["MUJER","NINA"],"VES":["MUJER","NINA"],"CMS":["HOMBRE","MUJER"],"POL":["HOMBRE","MUJER","UNISEX"]}.get(f, ["HOMBRE","MUJER","UNISEX","NINO","NINA"])
    for c, t_, u in combos([COLORES_BASICOS, ["28","30","32","34","36","38","40"] if pant else TALLAS, usu], n):
        add("00001", f, s, "NIU", "IND", 2, [(S_COLOR,c),(S_TALLA_PAN if pant else S_TALLA,t_),(S_USUARIO,u)])

assert len(PRODUCTOS) == 1000, len(PRODUCTOS)

# ---------------------------------------------------------------- emision del SQL
o = []
w = o.append
w("""/* ============================================================================
   90 - CARGA DEL CATALOGO TEXTIL (~1000 productos) - generado por SQL/generador/gen_carga_textil.py
   ----------------------------------------------------------------------------
   Carga, SOLO con los procedimientos estandar (los mismos de las pantallas):
     1) 22 colores nuevos en COLORES DE PRENDA (00012);
     2) 15 especificaciones tecnicas nuevas (00058 a 00072; gramaje y ancho de tela son listas con valor numerico, como TACONES) con sus items (composicion, ancho, titulo de hilo, tex, metraje, material,
        diametro de boton, tipo de orificio, longitud de cierre, tipo de tope, material de etiqueta, ancho de cinta, diametro de broche, tallas de pantalon);
     3) el grupo TELA ACABADA (00011) y las familias y subfamilias nuevas (prendas, telas acabadas, botones, cierres, entretelas, etiquetas, elasticos y cintas, broches),
        con su ESTRUCTURA_PRODUCTO; y subfamilias nuevas en T-SHIRT y en HILO DE COSTURA;
     4) las plantillas de especificaciones por subfamilia (GRUPOS_FAMILIAS_SUB_FAMILIAS_ESPECIFICACION_TECNICA);
     5) 1000 productos (250 prendas, 190 telas acabadas, 110 hilo de coser, 100 hilo de tejer, 80 tela cruda, 70 botones, 60 cierres, 40 etiquetas,
        40 elasticos y cintas, 30 entretelas, 30 broches) con sus especificaciones; el codigo lo arma el procedimiento (alias grupo + familia + subfamilia + correlativo)
        y la descripcion se genera con FNC_PRODUCTO_MAKE_DESCRIPCION;
     6) elimina el producto FININTINT000000000000002 (INTERESES duplicado, sin referencias) si nadie lo usa.
   NO toca las cajas, prepack ni texanos (no son duplicados: tienen otras especificaciones y estan en uso).
   Se puede ejecutar mas de una vez: cada paso se salta si ya esta hecho (los productos llevan la marca DES_DETALLADA = 'CARGA TEXTIL 90').
   ============================================================================ */
SET NOCOUNT ON
GO
DECLARE @USR COD_USUARIO = 'CARGA_TEXTIL', @EST COD_ESTACION = 'CARGA_TEXTIL'
DECLARE @i INT, @n INT, @msg NVARCHAR(400)
---------------------------------------------------------------------------- 1) colores
DECLARE @col TABLE (DES NVARCHAR(60), HEX NVARCHAR(20))
INSERT @col VALUES""")
w(",\n".join("(%s,%s)" % (q(c), q(h)) for c, h in COLORES_NUEVOS))
w("""
DECLARE @c1 TABLE (a SQL_VARIANT)
DECLARE @des NVARCHAR(60), @hex NVARCHAR(20)
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT DES, HEX FROM @col
OPEN cur FETCH NEXT FROM cur INTO @des, @hex
WHILE @@FETCH_STATUS = 0
BEGIN
	IF NOT EXISTS (SELECT 1 FROM INGENIERIA.ESPECIFICACIONES_ITEMS_TECNICOS WHERE COD_ESPECIFICACION_TECNICA = '00012' AND DES_ITEM_TECNICO = @des)
		INSERT @c1 EXEC dbo.PROC_INGENIERIA_ESPECIFICACIONES_ITEMS_TECNICOS_INSERT @COD_ESPECIFICACION_TECNICA='00012', @COD_ITEM_TECNICO=NULL, @DES_ITEM_TECNICO=@des, @COD_ENTIDAD_DEPENDIENTE=NULL,
			@COD_ESPECIFICACION_TECNICA_DEPENDIENTE=NULL, @COD_ITEM_TECNICO_DEPENDIENTE=NULL, @FLG_HABILITADO=1, @FLG_DEFAULT=0, @VAL_NUMERICO=NULL, @DES_COLOR=@hex, @NUM_ORDEN_PRESENTACION=NULL,
			@COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
	FETCH NEXT FROM cur INTO @des, @hex
END
CLOSE cur DEALLOCATE cur
SELECT @msg = '1) colores: ' + CONVERT(VARCHAR(10), COUNT(*)) + ' en la lista' FROM INGENIERIA.ESPECIFICACIONES_ITEMS_TECNICOS WHERE COD_ESPECIFICACION_TECNICA = '00012'
PRINT @msg
---------------------------------------------------------------------------- 2) especificaciones nuevas y sus items
DECLARE @sm TABLE (K NVARCHAR(10), COD NVARCHAR(5))   -- clave de la carga -> codigo real de la especificacion (el procedimiento numera solo)
INSERT @sm VALUES ('00010','00010'), ('00011','00011'), ('00012','00012')
DECLARE @sp TABLE (COD NVARCHAR(10), DES NVARCHAR(100), SING NVARCHAR(100), TIPO NVARCHAR(3), UNI NVARCHAR(10), SUF NVARCHAR(20), ENT INT, DEC INT, LIST BIT, UNIITEM NVARCHAR(10), CONVAL BIT)
INSERT @sp VALUES""")
w(",\n".join("(%s,%s,%s,%s,%s,%s,%s,%s,%d,%s,%d)" % (q(c), q(d), q(sg), q(t), q(u) if u else "NULL", q(sf) if sf else "NULL", e if e is not None else "NULL", dc if dc is not None else "NULL", 1 if t == "LST" else 0, q(EXTRA[c]) if c in EXTRA else "NULL", 1 if c in EXTRA else 0) for c, d, sg, t, u, pf, sf, e, dc, it in SPECS))
w("""
DECLARE @it TABLE (COD NVARCHAR(10), DES NVARCHAR(60), ORD INT, VAL DECIMAL(18,4))
INSERT @it VALUES""")
filas = []
for c, d, sg, t, u, pf, sf, e, dc, items in SPECS:
    for k, it in enumerate(items):
        nom, val = it if isinstance(it, tuple) else (it, None)
        filas.append("(%s,%s,%d,%s)" % (q(c), q(nom), k + 1, val if val is not None else "NULL"))
w(",\n".join(filas))
w("""
DECLARE @cod NVARCHAR(10), @sing NVARCHAR(100), @tipo NVARCHAR(3), @uni NVARCHAR(10), @suf NVARCHAR(20), @ent INT, @dec INT, @lst BIT, @ord INT, @uit NVARCHAR(10), @cv BIT, @ival DECIMAL(18,4), @real NVARCHAR(5), @next NVARCHAR(5)
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT COD, DES, SING, TIPO, UNI, SUF, ENT, DEC, LIST, UNIITEM, CONVAL FROM @sp
OPEN cur FETCH NEXT FROM cur INTO @cod, @des, @sing, @tipo, @uni, @suf, @ent, @dec, @lst, @uit, @cv
WHILE @@FETCH_STATUS = 0
BEGIN
	SET @real = NULL
	SELECT @real = MIN(COD_ESPECIFICACION_TECNICA) FROM INGENIERIA.ESPECIFICACIONES_TECNICAS WHERE DES_ESPECIFICACION_TECNICA = @des
	IF @real IS NULL
	BEGIN
		SELECT @next = RIGHT('00000' + CONVERT(VARCHAR(5), ISNULL(MAX(CONVERT(INT, COD_ESPECIFICACION_TECNICA)), 0) + 1), 5) FROM INGENIERIA.ESPECIFICACIONES_TECNICAS
		EXEC dbo.PROC_INGENIERIA_ESPECIFICACIONES_TECNICAS_INSERT @COD_ESPECIFICACION_TECNICA=@next, @DES_ESPECIFICACION_TECNICA=@des, @DES_ESPECIFICACION_TECNICA_SINGULAR=@sing, @COD_ESPECIFICACION_TECNICA_PADRE='00000',
			@COD_TIPO_ESPECIFICACION_TECNICA=@tipo, @FLG_HAS_CHILDREN=0, @FLG_LIST=@lst, @FLG_IS_CHILDREN=0, @FLG_DEPENDS_ENTITY=0, @FLG_MULTIPLE_CHOICE=0, @FLG_ITEMS_WITH_VALUE=@cv, @FLG_PRODUCT_ASSEMBLY=0,
			@FLG_QUALITY_CONTROL=0, @FLG_OBSERVACION=0, @FLG_RANGE=0, @FLG_EDITABLE_ORDER_TAKING=0, @FLG_IS_COLOR=0, @COD_CLASE_DEFECTO_TECNICO=NULL, @COD_TIPO_DEFECTO_TECNICO_DEFECTO=NULL, @DES_PREFIJO=NULL,
			@DES_SUFIJO=@suf, @CAN_ENTERO=@ent, @CAN_DECIMAL=@dec, @COD_UNIDAD_MEDIDA=@uni, @COD_UNIDAD_MEDIDA_DIVISORA=NULL, @COD_UNIDAD_MEDIDA_ITEM=@uit, @NUM_ORDEN_PRESENTACION=NULL, @IMG_ICONO=NULL,
			@COD_TIPO_ESTADO=22, @COD_ESTADO=1, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
		SELECT @real = MIN(COD_ESPECIFICACION_TECNICA) FROM INGENIERIA.ESPECIFICACIONES_TECNICAS WHERE DES_ESPECIFICACION_TECNICA = @des
	END
	INSERT @sm VALUES (@cod, @real)
	FETCH NEXT FROM cur INTO @cod, @des, @sing, @tipo, @uni, @suf, @ent, @dec, @lst, @uit, @cv
END
CLOSE cur DEALLOCATE cur
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT COD, DES, ORD, VAL FROM @it
OPEN cur FETCH NEXT FROM cur INTO @cod, @des, @ord, @ival
WHILE @@FETCH_STATUS = 0
BEGIN
	SELECT @cod = COD FROM @sm WHERE K = @cod
	IF NOT EXISTS (SELECT 1 FROM INGENIERIA.ESPECIFICACIONES_ITEMS_TECNICOS WHERE COD_ESPECIFICACION_TECNICA = @cod AND DES_ITEM_TECNICO = @des)
		INSERT @c1 EXEC dbo.PROC_INGENIERIA_ESPECIFICACIONES_ITEMS_TECNICOS_INSERT @COD_ESPECIFICACION_TECNICA=@cod, @COD_ITEM_TECNICO=NULL, @DES_ITEM_TECNICO=@des, @COD_ENTIDAD_DEPENDIENTE=NULL,
			@COD_ESPECIFICACION_TECNICA_DEPENDIENTE=NULL, @COD_ITEM_TECNICO_DEPENDIENTE=NULL, @FLG_HABILITADO=1, @FLG_DEFAULT=0, @VAL_NUMERICO=@ival, @DES_COLOR=NULL, @NUM_ORDEN_PRESENTACION=@ord,
			@COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
	FETCH NEXT FROM cur INTO @cod, @des, @ord, @ival
END
CLOSE cur DEALLOCATE cur
SELECT @msg = '2) especificaciones nuevas resueltas: ' + CONVERT(VARCHAR(10), COUNT(*)) + ' de 18 (15 nuevas + 3 existentes)' FROM @sm
PRINT @msg
""")
# 3) estructura
w("---------------------------------------------------------------------------- 3) grupo, familias y subfamilias")
w("DECLARE @fam TABLE (G NVARCHAR(5), DES NVARCHAR(60), ALIAS NVARCHAR(3), TIPO NVARCHAR(3), UNI NVARCHAR(10))")
w("INSERT @fam VALUES")
w(",\n".join("(%s,%s,%s,%s,%s)" % (q(g), q(d), q(a), q(t), q(u)) for g, d, a, t, u, _ in FAMILIAS_NUEVAS))
w("DECLARE @sub TABLE (G NVARCHAR(5), FALIAS NVARCHAR(3), DES NVARCHAR(60), ALIAS NVARCHAR(3), TIPO NVARCHAR(3), UNI NVARCHAR(10))")
w("INSERT @sub VALUES")
filas = []
for g, d, a, t, u, subs in FAMILIAS_NUEVAS:
    for sd, sa in subs: filas.append("(%s,%s,%s,%s,%s,%s)" % (q(g), q(a), q(sd), q(sa), q(t), q(u)))
for g, fa, subs, t, u in SUBS_EN_FAMILIAS_EXISTENTES:
    for sd, sa in subs: filas.append("(%s,%s,%s,%s,%s,%s)" % (q(g), q(fa), q(sd), q(sa), q(t), q(u)))
w(",\n".join(filas))
w("""
DECLARE @g NVARCHAR(5), @fa NVARCHAR(3), @sa NVARCHAR(3), @fc NVARCHAR(5), @sc NVARCHAR(5), @c1msg NVARCHAR(400)
DECLARE @e1 TABLE (m NVARCHAR(MAX))
DECLARE @e4 TABLE (a SQL_VARIANT, b SQL_VARIANT, c SQL_VARIANT, d SQL_VARIANT)
IF NOT EXISTS (SELECT 1 FROM ESTANDAR.GRUPOS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = '00011')
BEGIN
	INSERT @e1 EXEC dbo.PROC_ESTANDAR_GRUPOS_PRODUCTO_INSERT @COD_GRUPO_PRODUCTO='00011', @DES_GRUPO_PRODUCTO='TELA ACABADA', @FLG_BIEN=1, @COD_CUBSO=NULL, @COD_GRUPO_PRODUCTO_ALIAS='TAC',
		@COD_PARTIDA_ARANCELARIA=NULL, @COD_TIPO_VALOR_CALCULO=NULL, @COD_UNIDAD_MEDIDA='KGM', @COD_UNIDAD_MEDIDA_SECUNDARIA=NULL, @COD_TIPO_ESTADO=19, @COD_ESTADO=0, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
END
IF NOT EXISTS (SELECT 1 FROM ESTANDAR.ESTRUCTURA_PRODUCTO WHERE COD_GRUPO_PRODUCTO = '00011')
	EXEC dbo.PROC_ESTANDAR_ESTRUCTURA_PRODUCTO_INSERT @COD_GRUPO_PRODUCTO='00011', @FLG_INCLUIR_ALIAS_GRUPO_PRODUCTO=1, @FLG_INCLUIR_FAMILIA_PRODUCTO=1, @FLG_INCLUIR_ALIAS_FAMILIA_PRODUCTO=1,
		@FLG_INCLUIR_SUB_FAMILIA_PRODUCTO=1, @FLG_INCLUIR_ALIAS_SUB_FAMILIA_PRODUCTO=1, @LNG_CORRELATIVO=15
-- familias nuevas
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT G, DES, ALIAS, TIPO, UNI FROM @fam
OPEN cur FETCH NEXT FROM cur INTO @g, @des, @fa, @tipo, @uni
WHILE @@FETCH_STATUS = 0
BEGIN
	IF NOT EXISTS (SELECT 1 FROM ESTANDAR.FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO_ALIAS = @fa)
	BEGIN
		SELECT @fc = RIGHT('00000' + CONVERT(VARCHAR(5), ISNULL(MAX(CONVERT(INT, COD_FAMILIA_PRODUCTO)), 0) + 1), 5) FROM ESTANDAR.FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g
		INSERT @e1 EXEC dbo.PROC_ESTANDAR_FAMILIAS_PRODUCTO_INSERT @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @DES_FAMILIA_PRODUCTO=@des, @FLG_BIEN=1, @COD_CUBSO=NULL, @COD_FAMILIA_PRODUCTO_ALIAS=@fa,
			@COD_TIPO_PRODUCTO=@tipo, @COD_PARTIDA_ARANCELARIA=NULL, @COD_TIPO_VALOR_CALCULO=NULL, @COD_UNIDAD_MEDIDA=@uni, @COD_UNIDAD_MEDIDA_SECUNDARIA=NULL, @COD_TIPO_ESTADO=20, @COD_ESTADO=1,
			@COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
		-- toda familia nueva lleva su subfamilia GENERICO (00000), como las existentes
		INSERT @e4 EXEC dbo.PROC_ESTANDAR_SUB_FAMILIAS_PRODUCTO_INSERT @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @COD_SUB_FAMILIA_PRODUCTO='00000', @DES_SUB_FAMILIA_PRODUCTO='GENERICO', @COD_CUBSO=NULL,
			@COD_SUB_FAMILIA_PRODUCTO_ALIAS='GNR', @COD_TIPO_PRODUCTO='GNR', @COD_TIPO_LECTURA=NULL, @COD_PARTIDA_ARANCELARIA=NULL, @COD_TIPO_VALOR_CALCULO=NULL, @COD_UNIDAD_MEDIDA=@uni, @COD_UNIDAD_MEDIDA_SECUNDARIA=NULL,
			@COD_UNIDAD_MEDIDA_DESPACHO_ALMACEN=@uni, @COD_TIPO_ESTADO=21, @COD_ESTADO=1, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
	END
	FETCH NEXT FROM cur INTO @g, @des, @fa, @tipo, @uni
END
CLOSE cur DEALLOCATE cur
-- subfamilias nuevas
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT G, FALIAS, DES, ALIAS, TIPO, UNI FROM @sub
OPEN cur FETCH NEXT FROM cur INTO @g, @fa, @des, @sa, @tipo, @uni
WHILE @@FETCH_STATUS = 0
BEGIN
	SELECT @fc = COD_FAMILIA_PRODUCTO FROM ESTANDAR.FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO_ALIAS = @fa
	IF @fc IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ESTANDAR.SUB_FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO = @fc AND COD_SUB_FAMILIA_PRODUCTO_ALIAS = @sa)
	BEGIN
		SELECT @sc = RIGHT('00000' + CONVERT(VARCHAR(5), ISNULL(MAX(CONVERT(INT, COD_SUB_FAMILIA_PRODUCTO)), 0) + 1), 5) FROM ESTANDAR.SUB_FAMILIAS_PRODUCTO WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO = @fc
		INSERT @e4 EXEC dbo.PROC_ESTANDAR_SUB_FAMILIAS_PRODUCTO_INSERT @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @COD_SUB_FAMILIA_PRODUCTO=@sc, @DES_SUB_FAMILIA_PRODUCTO=@des, @COD_CUBSO=NULL,
			@COD_SUB_FAMILIA_PRODUCTO_ALIAS=@sa, @COD_TIPO_PRODUCTO=@tipo, @COD_TIPO_LECTURA=NULL, @COD_PARTIDA_ARANCELARIA=NULL, @COD_TIPO_VALOR_CALCULO=NULL, @COD_UNIDAD_MEDIDA=@uni, @COD_UNIDAD_MEDIDA_SECUNDARIA=NULL,
			@COD_UNIDAD_MEDIDA_DESPACHO_ALMACEN=@uni, @COD_TIPO_ESTADO=21, @COD_ESTADO=1, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
	END
	FETCH NEXT FROM cur INTO @g, @fa, @des, @sa, @tipo, @uni
END
CLOSE cur DEALLOCATE cur
SELECT TOP 1 @msg = '   ATENCION: algun grupo/familia devolvio mensaje: ' + CONVERT(NVARCHAR(300), m) FROM @e1 WHERE m IS NOT NULL AND LEN(m) > 0
IF @@ROWCOUNT > 0 PRINT @msg
SELECT @msg = '3) subfamilias: ' + CONVERT(VARCHAR(10), COUNT(*)) FROM ESTANDAR.SUB_FAMILIAS_PRODUCTO
PRINT @msg
""")
# 4) plantillas
w("---------------------------------------------------------------------------- 4) plantillas de especificaciones por subfamilia")
w("DECLARE @tp TABLE (G NVARCHAR(5), F NVARCHAR(3), S NVARCHAR(3), SPEC NVARCHAR(10), ORD INT, REG NVARCHAR(3))")
w("INSERT @tp VALUES")
filas = []
for (g, f, s), specs in TPL.items():
    for k, (sc, reg) in enumerate(specs): filas.append("(%s,%s,%s,%s,%d,%s)" % (q(g), q(f), q(s), q(sc), k + 1, q(reg)))
w(",\n".join(filas))
w("""
DECLARE @spec NVARCHAR(10), @reg NVARCHAR(3)
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT G, F, S, SPEC, ORD, REG FROM @tp
OPEN cur FETCH NEXT FROM cur INTO @g, @fa, @sa, @spec, @ord, @reg
WHILE @@FETCH_STATUS = 0
BEGIN
	SET @fc = NULL SET @sc = NULL
	SELECT @spec = COD FROM @sm WHERE K = @spec
	SELECT @fc = F.COD_FAMILIA_PRODUCTO, @sc = S.COD_SUB_FAMILIA_PRODUCTO FROM ESTANDAR.FAMILIAS_PRODUCTO F INNER JOIN ESTANDAR.SUB_FAMILIAS_PRODUCTO S ON S.COD_GRUPO_PRODUCTO = F.COD_GRUPO_PRODUCTO AND S.COD_FAMILIA_PRODUCTO = F.COD_FAMILIA_PRODUCTO
		WHERE F.COD_GRUPO_PRODUCTO = @g AND F.COD_FAMILIA_PRODUCTO_ALIAS = @fa AND S.COD_SUB_FAMILIA_PRODUCTO_ALIAS = @sa
	IF @sc IS NOT NULL AND NOT EXISTS (SELECT 1 FROM INGENIERIA.GRUPOS_FAMILIAS_SUB_FAMILIAS_ESPECIFICACION_TECNICA WHERE COD_GRUPO_PRODUCTO = @g AND COD_FAMILIA_PRODUCTO = @fc AND COD_SUB_FAMILIA_PRODUCTO = @sc AND COD_ESPECIFICACION_TECNICA = @spec)
		EXEC dbo.PROC_INGENIERIA_GRUPOS_FAMILIAS_SUB_FAMILIAS_ESPECIFICACION_TECNICA_INSERT @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @COD_SUB_FAMILIA_PRODUCTO=@sc, @COD_ESPECIFICACION_TECNICA=@spec, @COD_ITEM_TECNICO=NULL,
			@VAL_ESPECIFICACION_TENICA=NULL, @VAL_MINIMO=NULL, @VAL_MAXIMO=NULL, @NUM_ORDEN_PRESENTACION=@ord, @FLG_INCLUIR_DESCRIPCION=1, @FLG_REGISTRO_COMERCIAL=1, @FLG_FICHA_TECNICA=1, @FLG_CONTROL_CALIDAD=0,
			@COD_TIPO_REGISTRO_DATOS=@reg, @COD_GRUPO_ESPECIFICACION_TECNICA=NULL, @COD_TIPO_ESTADO=154, @COD_ESTADO=0, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
	FETCH NEXT FROM cur INTO @g, @fa, @sa, @spec, @ord, @reg
END
CLOSE cur DEALLOCATE cur
SELECT @msg = '4) plantillas: ' + CONVERT(VARCHAR(10), COUNT(*)) + ' filas' FROM INGENIERIA.GRUPOS_FAMILIAS_SUB_FAMILIAS_ESPECIFICACION_TECNICA
PRINT @msg
""")
# 5) productos
w("---------------------------------------------------------------------------- 5) productos")
w("""IF EXISTS (SELECT 1 FROM ESTANDAR.PRODUCTOS WHERE DES_DETALLADA = 'CARGA TEXTIL 90')
BEGIN
	SELECT @msg = '5) productos: ya cargados (' + CONVERT(VARCHAR(10), COUNT(*)) + '), se salta' FROM ESTANDAR.PRODUCTOS WHERE DES_DETALLADA = 'CARGA TEXTIL 90'
	PRINT @msg
END
ELSE
BEGIN
-- El grupo PRENDA DE VESTIR (00001) arma su codigo con el DISENO (FLG_DISENO = 1). Para las prendas de esta carga (sin diseno) se usa temporalmente el
-- mismo esquema que los demas grupos (alias grupo + familia + subfamilia + correlativo, como los T-SHIRT existentes) y al terminar se RESTAURA la configuracion original.
-- (Ningun procedimiento estandar cambia FLG_DISENO, por eso es el unico UPDATE directo de este script.)
DECLARE @eDis BIT, @eAG BIT, @eF BIT, @eAF BIT, @eS BIT, @eAS BIT, @eLng INT
SELECT @eDis = FLG_DISENO, @eAG = FLG_INCLUIR_ALIAS_GRUPO_PRODUCTO, @eF = FLG_INCLUIR_FAMILIA_PRODUCTO, @eAF = FLG_INCLUIR_ALIAS_FAMILIA_PRODUCTO, @eS = FLG_INCLUIR_SUB_FAMILIA_PRODUCTO, @eAS = FLG_INCLUIR_ALIAS_SUB_FAMILIA_PRODUCTO, @eLng = LNG_CORRELATIVO
	FROM ESTANDAR.ESTRUCTURA_PRODUCTO WHERE COD_GRUPO_PRODUCTO = '00001'
UPDATE ESTANDAR.ESTRUCTURA_PRODUCTO SET FLG_DISENO = 0, FLG_INCLUIR_ALIAS_GRUPO_PRODUCTO = 1, FLG_INCLUIR_FAMILIA_PRODUCTO = 1, FLG_INCLUIR_ALIAS_FAMILIA_PRODUCTO = 1, FLG_INCLUIR_SUB_FAMILIA_PRODUCTO = 1, FLG_INCLUIR_ALIAS_SUB_FAMILIA_PRODUCTO = 1, LNG_CORRELATIVO = 15 WHERE COD_GRUPO_PRODUCTO = '00001'
DECLARE @pr TABLE (N INT, G NVARCHAR(5), F NVARCHAR(3), S NVARCHAR(3), UNI NVARCHAR(10), TIPO NVARCHAR(3), PROP INT)
DECLARE @ps TABLE (N INT, ORD INT, SPEC NVARCHAR(10), VAL NVARCHAR(60))
INSERT @pr VALUES""")
w(",\n".join("(%d,%s,%s,%s,%s,%s,%s)" % (i + 1, q(p['g']), q(p['f']), q(p['s']), q(p['u']), q(p['t']), p['p'] if p['p'] else "NULL") for i, p in enumerate(PRODUCTOS[:400])))
for ini in (400, 800):
    w("INSERT @pr VALUES")
    w(",\n".join("(%d,%s,%s,%s,%s,%s,%s)" % (i + 1, q(p['g']), q(p['f']), q(p['s']), q(p['u']), q(p['t']), p['p'] if p['p'] else "NULL") for i, p in enumerate(PRODUCTOS[ini:ini+400], ini)))
w("INSERT @ps VALUES")
filas = []
for i, p in enumerate(PRODUCTOS):
    for k, (sc, v) in enumerate(p['specs']): filas.append("(%d,%d,%s,%s)" % (i + 1, k + 1, q(sc), q(str(v))))
w(lotes_ps(filas))
w("""DECLARE @p INT, @cp NVARCHAR(40), @val NVARCHAR(60), @item INT, @num DECIMAL(18,4), @esnum BIT, @dp NVARCHAR(400), @ok INT = 0, @mal INT = 0
DECLARE @e1p TABLE (cod NVARCHAR(40))
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT N, G, F, S, UNI, TIPO, PROP FROM @pr ORDER BY N
DECLARE @prop INT
OPEN cur FETCH NEXT FROM cur INTO @p, @g, @fa, @sa, @uni, @tipo, @prop
WHILE @@FETCH_STATUS = 0
BEGIN
	BEGIN TRY
		SET @fc = NULL SET @sc = NULL
		SELECT @fc = F.COD_FAMILIA_PRODUCTO, @sc = S.COD_SUB_FAMILIA_PRODUCTO FROM ESTANDAR.FAMILIAS_PRODUCTO F INNER JOIN ESTANDAR.SUB_FAMILIAS_PRODUCTO S ON S.COD_GRUPO_PRODUCTO = F.COD_GRUPO_PRODUCTO AND S.COD_FAMILIA_PRODUCTO = F.COD_FAMILIA_PRODUCTO
			WHERE F.COD_GRUPO_PRODUCTO = @g AND F.COD_FAMILIA_PRODUCTO_ALIAS = @fa AND S.COD_SUB_FAMILIA_PRODUCTO_ALIAS = @sa
		IF @sc IS NULL THROW 50990, 'subfamilia inexistente', 1;
		DELETE @e1p
		INSERT @e1p EXEC dbo.PROC_ESTANDAR_PRODUCTOS_INSERT @COD_PRODUCTO='000000000000000000000000', @DES_PRODUCTO='PROVISIONAL', @DES_DETALLADA='CARGA TEXTIL 90', @COD_ENTIDAD_PROPIETARIA=@prop, @COD_DISENO=NULL, @NUM_VERSION=NULL,
			@COD_UNIDAD_MEDIDA=@uni, @COD_UNIDAD_MEDIDA_SECUNDARIA=NULL, @COD_UNIDAD_MEDIDA_DESPACHO_ALMACEN=@uni, @COD_GRUPO_PRODUCTO=@g, @COD_FAMILIA_PRODUCTO=@fc, @COD_SUB_FAMILIA_PRODUCTO=@sc, @COD_PARTIDA_ARANCELARIA=NULL,
			@COD_TIPO_VALOR_CALCULO=NULL, @COD_TIPO_PRODUCTO=@tipo, @COD_CUBSO=NULL, @FLG_INDIVISIBLE=0, @COD_TIPO_ESTADO=7, @COD_ESTADO=1, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
		SELECT @cp = cod FROM @e1p
		DECLARE cs CURSOR LOCAL FAST_FORWARD FOR SELECT ORD, SPEC, VAL FROM @ps WHERE N = @p ORDER BY ORD
		OPEN cs FETCH NEXT FROM cs INTO @ord, @spec, @val
		WHILE @@FETCH_STATUS = 0
		BEGIN
			SET @item = NULL SET @num = NULL
			SELECT @spec = COD FROM @sm WHERE K = @spec
			BEGIN
				SELECT @item = MIN(COD_ITEM_TECNICO) FROM INGENIERIA.ESPECIFICACIONES_ITEMS_TECNICOS WHERE COD_ESPECIFICACION_TECNICA = @spec AND DES_ITEM_TECNICO = @val COLLATE Latin1_General_CI_AI
				IF @item IS NULL BEGIN SET @msg = 'item inexistente: especificacion ' + @spec + ' valor ' + @val; THROW 50991, @msg, 1; END
			END
			EXEC dbo.PROC_ESTANDAR_PRODUCTOS_ESPECIFICACIONES_TECNICAS_INSERT @COD_PRODUCTO=@cp, @COD_ESPECIFICACION_TECNICA=@spec, @COD_ITEM_TECNICO=@item, @FEC_ESPECIFICACION_TENICA=NULL, @HOR_ESPECIFICACION_TENICA=NULL,
				@LOG_ESPECIFICACION_TENICA=NULL, @STR_ESPECIFICACION_TENICA=NULL, @VAL_ESPECIFICACION_TENICA=@num, @VAL_MINIMO=NULL, @VAL_MAXIMO=NULL, @NUM_ORDEN_PRESENTACION=@ord, @FLG_INCLUIR_DESCRIPCION=1,
				@COD_GRUPO_ESPECIFICACION_TECNICA=NULL, @FLG_REGISTRO_COMERCIAL=1, @FLG_FICHA_TECNICA=1, @FLG_CONTROL_CALIDAD=0, @COD_USUARIO_REGISTRO=@USR, @COD_ESTACION_REGISTRO=@EST
			FETCH NEXT FROM cs INTO @ord, @spec, @val
		END
		CLOSE cs DEALLOCATE cs
		-- la descripcion la arma el sistema con la familia, la subfamilia y las especificaciones
		SET @dp = dbo.FNC_PRODUCTO_MAKE_DESCRIPCION(@cp)
		UPDATE ESTANDAR.PRODUCTOS SET DES_PRODUCTO = LEFT(@dp, 250) WHERE COD_PRODUCTO = @cp
		SET @ok += 1
	END TRY
	BEGIN CATCH
		SET @mal += 1
		PRINT '   ERROR en el producto ' + CONVERT(VARCHAR(10), @p) + ': ' + ERROR_MESSAGE()
		IF CURSOR_STATUS('local', 'cs') >= 0 BEGIN CLOSE cs DEALLOCATE cs END
	END CATCH
	FETCH NEXT FROM cur INTO @p, @g, @fa, @sa, @uni, @tipo, @prop
END
CLOSE cur DEALLOCATE cur
UPDATE ESTANDAR.ESTRUCTURA_PRODUCTO SET FLG_DISENO = @eDis, FLG_INCLUIR_ALIAS_GRUPO_PRODUCTO = @eAG, FLG_INCLUIR_FAMILIA_PRODUCTO = @eF, FLG_INCLUIR_ALIAS_FAMILIA_PRODUCTO = @eAF, FLG_INCLUIR_SUB_FAMILIA_PRODUCTO = @eS, FLG_INCLUIR_ALIAS_SUB_FAMILIA_PRODUCTO = @eAS, LNG_CORRELATIVO = @eLng WHERE COD_GRUPO_PRODUCTO = '00001'
SET @msg = '5) productos creados: ' + CONVERT(VARCHAR(10), @ok) + ', con error: ' + CONVERT(VARCHAR(10), @mal) + ' (configuracion de codigo del grupo PRENDA DE VESTIR restaurada)'
PRINT @msg
END
---------------------------------------------------------------------------- 6) duplicado real
IF EXISTS (SELECT 1 FROM ESTANDAR.PRODUCTOS WHERE COD_PRODUCTO = 'FININTINT000000000000002')
	EXEC dbo.PROC_ESTANDAR_PRODUCTOS_DELETE @COD_PRODUCTO = 'FININTINT000000000000002'
SET @msg = CASE WHEN EXISTS (SELECT 1 FROM ESTANDAR.PRODUCTOS WHERE COD_PRODUCTO = 'FININTINT000000000000002') THEN '6) INTERESES duplicado: se conserva (tiene uso)' ELSE '6) INTERESES duplicado: eliminado' END
PRINT @msg
---------------------------------------------------------------------------- resumen
SELECT G.DES_GRUPO_PRODUCTO AS GRUPO, COUNT(*) AS PRODUCTOS
FROM ESTANDAR.PRODUCTOS P INNER JOIN ESTANDAR.GRUPOS_PRODUCTO G ON G.COD_GRUPO_PRODUCTO = P.COD_GRUPO_PRODUCTO
WHERE P.DES_DETALLADA = 'CARGA TEXTIL 90' GROUP BY G.DES_GRUPO_PRODUCTO ORDER BY 2 DESC
GO""")
sys.stdout.write(asc("\n".join(o)) + "\n")
