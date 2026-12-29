# COMBATE CUERPO A CUERPO del superviviente (2026-11-08, KangooG): guardia, bloqueo, empujón y patada.
# Es el diseño (claves de animación, sin bpy): lo mismo se ve en Blender (ver_cc.py, sobre cuerpo.blend) y lo lee el
# juego (a_gd_cc.py -> scripts/jugador/combate_cc.gd, CombateCC; Animador._paso_cc).
#
# Marcos (todo en studs y radianes, ejes de Godot: X derecha, Y arriba, -Z delante):
#  - Brazos y arma: respecto al PECHO ("aim_base" del Animador: centro del UpperTorso, girado solo con el rumbo).
#    Hombros en (±0,92, 0,51, 0); la cabeza en (0, 1,13, 0); brazo hasta la muñeca 1,98.
#      mr_x/y/z, ml_x/y/z   mano derecha / izquierda (centro de la mano)
#      pr_x/y/z, pl_x/y/z   hacia dónde va cada codo (polo de la IK)
#      mr_d*, mr_b*, mr_rw  orientación de la mano: d = hacia dónde apuntan los dedos, b = hacia dónde mira el dorso,
#                           rw = cuánto se usa (0 = la mano sigue al antebrazo, como un puño)
#      a_p*, a_f*, a_u*     el arma (Handle): posición, hacia dónde apunta (hoja / cañón) y su "arriba"
#  - Cuerpo: cin_y/p/r (cintura), cue_y/p/r (cuello), cad_x/y/z (la cadera se desplaza; -z = adelante) y pel_p/y/r
#    (giro de la pelvis). Se SUMAN a lo que ya hace el cuerpo.
#    Signos (Rbx.ang): +y gira a la izquierda (el hombro derecho va adelante); +p echa hacia atrás; -p, hacia delante.
#  - Pierna que patea: pie_x/y/z = tobillo respecto a la articulación de la cadera de esa pierna (girado con el
#    rumbo; de pie, el tobillo está en (0, -2,53, -0,1)); pie_inc = inclinación del pie (+ = punta arriba, la planta
#    hacia delante); ro_x/y/z = hacia dónde va la rodilla; pie_w = cuánto manda la animación (0 = pie en el suelo).
#  - avance: cuánto avanza el cuerpo (studs, acumulado): el juego lo mueve de verdad.
#
# Clases (según el arma en la mano): manos (sin arma), corta (cuchillo), larga (machete, palanca, bate, hacha),
# fuego_corta (pistola, revólver, subfusil) y fuego_larga (rifle, escopeta, francotirador). Con armas de fuego no hay
# guardia (el clic derecho apunta), pero sí bloqueo, empujón y patada.
import math

D = math.pi / 180.0


def _n(v):
	l = math.sqrt(sum(x * x for x in v))
	return tuple(x / l for x in v) if l > 1e-9 else v


def mano(lado, p, polo, dedos=None, dorso=None, rw=1.0):
	"""canales de una mano: p = centro de la mano, polo = codo; dedos/dorso = orientación (si no, puño)"""
	k = "mr_" if lado == "R" else "ml_"
	kp = "pr_" if lado == "R" else "pl_"
	c = {k + "x": p[0], k + "y": p[1], k + "z": p[2], kp + "x": polo[0], kp + "y": polo[1], kp + "z": polo[2]}
	if dedos is not None:
		d = _n(dedos)
		b = _n(dorso)
		c.update({k + "dx": d[0], k + "dy": d[1], k + "dz": d[2], k + "bx": b[0], k + "by": b[1], k + "bz": b[2], k + "rw": rw})
	else:
		c[k + "rw"] = 0.0
	return c


def arma(p, f, u, polo=None):
	"""el Handle del arma: posición, dirección de la hoja / el cañón y su arriba (como Armas.at); polo = codo derecho"""
	f = _n(f)
	u = _n(u)
	c = {"a_px": p[0], "a_py": p[1], "a_pz": p[2], "a_fx": f[0], "a_fy": f[1], "a_fz": f[2], "a_ux": u[0], "a_uy": u[1], "a_uz": u[2]}
	if polo is not None:
		c.update({"pr_x": polo[0], "pr_y": polo[1], "pr_z": polo[2]})
	return c


def cuerpo(cin=(0, 0, 0), cue=(0, 0, 0), cad=(0, 0, 0), pel=(0, 0, 0)):
	return {"cin_y": cin[0], "cin_p": cin[1], "cin_r": cin[2], "cue_y": cue[0], "cue_p": cue[1], "cue_r": cue[2],
		"cad_x": cad[0], "cad_y": cad[1], "cad_z": cad[2], "pel_p": pel[0], "pel_y": pel[1], "pel_r": pel[2]}


def pie(p, inc, rodilla, w=1.0):
	return {"pie_x": p[0], "pie_y": p[1], "pie_z": p[2], "pie_inc": inc, "ro_x": rodilla[0], "ro_y": rodilla[1], "ro_z": rodilla[2], "pie_w": w}


def une(*ds):
	r = {}
	for d in ds:
		r.update(d)
	return r


# Guardia asimétrica. Los pies los planta Godot con la velocidad real del paso.
def puno_alto(lado, altura=0.81, largo=1.02):
	s = 1 if lado == "R" else -1
	return mano(lado, (s*.52, altura, -largo), (s*1.16, -1.22, -.37))


def tronco(giro, pitch, balance, baja, avance, carga=0):
	"""Pelvis, cintura y mirada distribuyen el esfuerzo. El cuello compensa el giro."""
	return cuerpo(cin=(giro, pitch, -.31*balance), cue=(-.78*giro, -.59*pitch, .19*balance),
		cad=(balance, -baja, -avance), pel=(pitch*.18, carga, -.15*balance))


def empunar(p, frente, arriba=(0, 1, 0)):
	f = _n(frente)
	d = sum(a*b for a, b in zip(f, arriba))
	u = _n(tuple(a - d*b for a, b in zip(arriba, f)))
	return arma(p, f, u, (1.52, -.92, .18))


GUARDIA = {
	"manos": une(puno_alto("L", .73, 1.38), puno_alto("R", .87, .87),
		tronco(-.20, -.056, -.07, .11, .035, -.075)),
	"corta": une(empunar((.69, .06, -.97), (.08, .45, -.87)), puno_alto("L", .65, 1.30),
		tronco(-.19, -.07, -.04, .133, .04, -.07)),
	"larga": une(empunar((.72, .26, -.86), (.26, .82, -.51)), puno_alto("L", .54, 1.14),
		tronco(-.25, -.045, .05, .12, .0, -.09)),
}


def cubrir(clase):
	larga = clase in ("larga", "fuego_larga")
	izq = mano("L", (-.28, 1.07, -1.14), (-.92, -.91, -.86), (.5, .85, -.05), (0, 0, -1), .82)
	if clase == "manos":
		der = mano("R", (.24, .98, -.94), (1, -.96, -.75))
	elif larga:
		der = empunar((.71, .87, -1.09), (-1, .21, -.08))
		izq = {"pl_x": -1.45, "pl_y": -.96, "pl_z": -.36}
	elif clase == "corta":
		der = empunar((.48, .76, -1.03), (.38, .53, -.86))
	else:
		der = empunar((.53, .04, -.78), (.06, -.24, -1))
	return une(izq, der, tronco(-.16, -.21, .064, .255, .055, .04))


BLOQUEO = {c: cubrir(c) for c in (*GUARDIA, "fuego_corta", "fuego_larga")}


def accion(nombre, cuadros, contacto, claves, **datos):
	"""Tiempo en fotogramas a 60 Hz. El avance es acumulado y siempre físico."""
	assert claves[0][0] == 0 and claves[-1][0] == cuadros
	assert all(a[0] < b[0] and a[2] <= b[2] for a, b in zip(claves, claves[1:]))
	assert any(t == contacto for t, _, _ in claves)
	return dict(nombre=nombre, dur=cuadros/60, golpe=contacto/cuadros,
		claves=[(t/cuadros, une(p, {"avance": av})) for t,p,av in claves], **datos)


def boxeo(nombre, lado, tipo, dur, golpe, danio):
	s = 1 if lado == "R" else -1
	otra = "L" if s > 0 else "R"
	# Cada serie describe repliegue, salida, contacto, continuación y recepción.
	# El codo se abre en el gancho y se queda bajo la mano en el ascendente.
	trazo = {
		"recto": [(.62,.72,.91), (.47,.67,1.49), (.22,.76,2.24), (.18,.70,2.04), (.51,.74,1.21)],
		"gancho": [(.90,.28,.75), (1.21,.54,1.34), (.21,.67,1.84), (-.39,.58,1.43), (.24,.52,.94)],
		"costado": [(.77,-.13,.72), (.86,-.35,1.19), (.27,-.13,2.04), (.03,.08,1.87), (.43,.44,1.13)],
		"ascendente": [(.65,-.39,.74), (.53,-.32,1.43), (.22,.49,1.8), (.27,1.02,1.33), (.47,.92,.88)],
	}[tipo]
	amplio = tipo == "gancho"
	bajo = tipo in ("costado", "ascendente")
	vuelta = .54 if amplio else (.34 if bajo else .29)
	avance = .18 if amplio or tipo == "ascendente" else .245
	claves = [(0, GUARDIA["manos"], 0)]
	for i, (x,y,z) in enumerate(trazo):
		t = (golpe-6, golpe-3, golpe, golpe+3, dur-6)[i]
		g = (-.28, -.085, vuelta, vuelta*1.12, .03)[i]
		balance = (.12, .035, -.095, -.15, -.03)[i]
		flex = (.31 if bajo else .16, .28 if bajo else .14, .15, .155, .13)[i]
		proy = (-.07, .072, .265, .235, .047)[i]
		codo = (s*(1.94 if amplio else 1.34), .15 if amplio and i in (1,2,3) else -1.12, -.34)
		brazo = mano(lado, (s*x,y,-z), codo)
		reserva = puno_alto(otra, (.82,.91,.92,.87,.73)[i], (1.17,1,.85,.93,1.1)[i])
		torso = tronco(s*g, -.055-.34*proy-(.13 if bajo and i < 2 else 0), s*balance, flex, proy,
			s*(-.074,.084,.16,.105,-.04)[i])
		claves.append((t, une(brazo,reserva,torso), avance*(0,.34,.93,1,1)[i]))
	claves.append((dur, GUARDIA["manos"], avance))
	return accion(nombre,dur,golpe,claves,lado=lado,danio=danio,
		pieza="UpperTorso" if tipo == "costado" else "Head")


PUNOS = [
	boxeo("Entrada", "L", "recto", 23, 9, 8),
	boxeo("Cruzado", "R", "recto", 26, 11, 11),
	boxeo("GanchoIzq", "L", "gancho", 28, 12, 13),
	boxeo("GanchoDer", "R", "gancho", 30, 13, 14),
	boxeo("Costado", "L", "costado", 26, 11, 10),
	boxeo("Ascendente", "R", "ascendente", 29, 13, 13),
]


def empujon(clase, alto):
	guardia = BLOQUEO[clase]
	dos = clase in ("larga", "fuego_larga")
	golpe = 15 if dos else 12
	dur = 37 if dos else 33
	claves = [(0, guardia, 0)]
	for i,t in enumerate((golpe-7, golpe-3, golpe, golpe+4, dur-8)):
		alcance = (.76,1.41,2.09,2.02,1.08)[i]
		y = (.24,.33,.41,.37,.32)[i] + (.2 if alto else -.12)
		manos = {}
		if dos:
			manos = une(empunar((.65,y,-alcance*.95), (-1,.13,-.09)), {"pl_x":-1.35,"pl_y":-.81,"pl_z":-.16})
		else:
			for lado,s in (("L",-1),("R",1)):
				if lado == "R" and clase != "manos":
					manos.update(empunar((.79,.06,-.82), (.25,.16,-1)))
				else:
					manos.update(mano(lado,(s*.57,y,-alcance),(s*1.55,-1.11,.025),(0,1,-.23),(0,.23,1)))
		torso = tronco((-.26 if not dos else .085)*(0,.58,1,.92,.35)[i],
			(.045,-.074,-.23,-.26,-.091)[i], -.085, (.29,.21,.14,.21,.17)[i],
			(-.11,.095,.44,.48,.107)[i], -.09)
		claves.append((t,une(torso,manos),(0,.14,.37,.42,.42)[i]))
	claves.append((dur,guardia,.42))
	return accion("Empujon_"+clase+("_alto" if alto else "_centro"),dur,golpe,claves)


EMPUJON = {c:[empujon(c, False),empujon(c, True)] for c in BLOQUEO}


def pierna(nombre, lado, altura, dur, golpe, danio, pisar=False):
	s = 1 if lado == "R" else -1
	rodilla = (.17*s,.42,-3.65)
	salida = une(GUARDIA["manos"],pie((0,-2.52,-.08),0,rodilla,0))
	claves = [(0,salida,0)]
	# Apoyar, recoger el talón, extender, amortiguar, plegar y plantar.
	if pisar:
		puntos = [(.08,-2.26,-.28,.04), (.16,-1.1,-.61,.01), (.06,-.65,-1.37,.08),
			(0,-2.01,-1.64,-.12), (0,-2.13,-1.66,-.09), (.06,-1.58,-1.02,0), (.04,-2.34,-.28,0)]
	else:
		largo = math.sqrt(2.48**2 - altura**2)
		puntos = [(.08,-2.24,-.31,.12), (.13,-1.25,-.63,.36), (.12,altura-.41,-1.54,.74),
			(-.08,altura,-largo,1.14), (-.11,altura+.04,-largo,1.2), (.09,-1.17,-.89,.47), (.05,-2.25,-.38,.16)]
	for i,(x,y,z,a) in enumerate(puntos):
		t = (4,golpe-9,golpe-5,golpe,golpe+3,dur-11,dur-5)[i]
		k = (.13,.57,.82,1,1,.43,.09)[i]
		carga = -.224*s*(.52,.92,1,1,.94,.68,.25)[i]
		avance = (0,.055,.17,.34,.37,.37,.37)[i] * (.57 if pisar else 1)
		flex = (.15,.18,.23,.72,.75,.32,.12)[i] if pisar else (.15,.14,.09,.09,.10,.13,.12)[i]
		torso = tronco(.21*s*k, -.44*k if pisar else .32*k, carga, flex,
			k*(.23 if pisar else .49), s*k*.24)
		brazos = une(mano(lado,(s*(.5+.48*k),.71-.78*k,-1.09+.89*k),(1.5*s,-1.07,.69)),
			puno_alto("L" if s>0 else "R",.81,1.14))
		claves.append((t,une(torso,brazos,pie((x*s,y,z),a,rodilla,(.28,.91,1,1,1,.98,.43)[i])),avance))
	claves.append((dur,salida,claves[-1][2]))
	return accion(nombre,dur,golpe,claves,lado=lado,danio=danio,pieza="LowerTorso")


PATADA = [pierna("PlantaDer","R",-.26,40,17,15), pierna("PlantaIzq","L",-.39,38,16,15),
	pierna("Muslo","L",-.95,36,15,13), pierna("Pecho","R",.04,43,18,18)]
PISOTON = [pierna("Pisoton","R",0,46,23,30,True)]


def barrido(nombre, variante, dur, contacto, peso, extension, altura):
	"""La empuñadura guía el arco y el extremo alcanza su máxima velocidad más tarde."""
	corto = nombre == "Cuchillo"
	s = -1 if variante == 1 else 1
	lista = GUARDIA["corta" if corto else "larga"]
	if variante < 2:
		# La vuelta sale del hombro opuesto y cruza a distinta altura.
		altura -= .31 if s < 0 else 0
		recorrido = [
			((.86*s,.31+.49*peso,-.52),(.46*s,.82,.17*peso)),
			((1.02*s,.24+.41*peso,-.82),(.88*s,.39,-.21)),
			((.67*s,altura+.10,-extension*.89),(.68*s,.16,-.74)),
			((.08+.13*s,altura,-extension),(-.11*s,-.17,-1)),
			((-.52*s,altura-.28,-extension*.74),(-.91*s,-.27,-.41)),
			((-.28*s,.01,-.98),(-.66*s,.14,-.73)),
			((.43,.21,-.97),(.08,.61,-.83)),
		]
	elif corto:
		recorrido = [
			((.74,-.31,-.58),(.16,.28,-1)), ((.81,-.21,-.66),(.13,.17,-1)),
			((.54,-.06,-1.29),(-.05,.12,-1)), ((.24,.11,-2.04),(-.09,.08,-1)),
			((.23,.16,-1.92),(-.1,.14,-1)), ((.55,.06,-1.13),(.03,.21,-1)),
			((.68,.15,-.84),(.09,.44,-1)),
		]
	else:
		recorrido = [
			((.68,.86,-.43),(.26,1,.3)), ((.5,1.21,-.68),(.09,1,.09)),
			((.39,.86,-1.27),(.17,.58,-.84)), ((.23,.23,-extension),(-.1,-.28,-1)),
			((.02,-.32,-1.26),(-.32,-.76,-.64)), ((.18,-.41,-.96),(-.29,-.38,-.92)),
			((.54,.04,-.92),(.14,.53,-.83)),
		]
	claves = [(0,lista,0)]
	avance = .25 + .12*peso
	for i, (p,f) in enumerate(recorrido):
		t = (round(contacto*.37),contacto-5,contacto-2,contacto,contacto+4,dur-9,dur-5)[i]
		giro = s*(-.34,-.45,-.12,.27,.53,.37,-.04)[i]*(.76+.32*peso)
		centro = (0,.0,.51,.88,1,1,1)[i]
		inclina = (.024,.06,-.074,-.19,-.25,-.16,-.08)[i]
		balance = s*(.12,.14,.045,-.11,-.17,-.07,.03)[i]
		c = tronco(giro,inclina,balance,.12+.07*peso,-inclina*1.21,s*(-.14,-.04,.13,.20,.17,.01,-.07)[i])
		b = empunar(p,f)
		apoyo = puno_alto("L", .77-.38*centro, .89+.19*centro)
		claves.append((t,une(c,b,apoyo),avance*centro))
	claves.append((dur,lista,avance))
	return accion(nombre+"_"+str(variante+1),dur,contacto,claves,pieza="UpperTorso")


# Duración, contacto, reparto de peso, radio de la empuñadura y altura.
ARMAS = {
	"Cuchillo": (28,11,.16,1.98,.39),
	"Machete": (40,16,.57,1.72,.51),
	"Bate": (48,19,.89,1.51,.31),
	"Hacha": (56,23,1.0,1.58,.55),
	"Palanca": (44,18,.69,1.74,.32),
}
GOLPES = {n:[barrido(n,i,d+i,g+i,p,r,h) for i in range(3)] for n,(d,g,p,r,h) in ARMAS.items()}


def suelo():
	# Un solo remate. La izquierda estabiliza el tronco en el descenso.
	claves = []
	for t,p,f,baja,inclina,giro,av in [
		(0,(.61,.51,-.97),(.29,.62,-.7),.12,-.06,-.18,0),
		(7,(.97,.96,-.53),(.26,.94,.08),.48,-.11,-.39,0),
		(12,(.81,.51,-1.13),(.18,.51,-.86),1.14,-.41,-.19,.07),
		(17,(.33,-.82,-1.69),(.04,-.81,-.6),1.85,-.64,.16,.19),
		(20,(.18,-1.61,-1.64),(-.08,-.96,-.27),2.03,-.73,.32,.26),
		(24,(.12,-1.39,-1.51),(-.17,-.94,-.36),1.96,-.65,.34,.27),
		(31,(.58,-.21,-1.21),(.01,-.33,-.95),1.12,-.41,.08,.27),
		(43,(.61,.51,-.97),(.29,.62,-.7),.12,-.06,-.18,.27),
	]:
		c = tronco(giro,inclina,-.16*baja,baja,.13*baja,.13*giro)
		c["cue_p"] = -.19*baja
		b = une(empunar(p,f),mano("R",p,(1.36,-.64,.04)),mano("L",(-.76,.51-.67*baja,-1.22),(-1.61,-1.31,.13)))
		claves.append((t,une(c,b),av))
	return accion("Suelo",43,20,claves,lado="R",danio=12,pieza="UpperTorso")


SUELO = suelo()


def acciones():
	for lista in [PUNOS, PATADA, PISOTON, [SUELO], *EMPUJON.values(), *GOLPES.values()]:
		yield from lista


# ---------------------------------------------------------------- muestreo (lo mismo que hace el juego)


def canales(claves):
	"""todos los canales que aparecen en alguna clave"""
	vistos = []
	for _, c in claves:
		for k in c:
			if k not in vistos:
				vistos.append(k)
	return vistos


def _rellenar(claves, k):
	"""valores del canal k en cada clave: si falta, el de la clave anterior (o el de la primera que lo tenga)"""
	vals = []
	ult = None
	for _, c in claves:
		if k in c:
			ult = c[k]
		vals.append(ult)
	primero = next(v for v in vals if v is not None)
	return [primero if v is None else v for v in vals]


_ORIENTACION = ("a_fx", "a_fy", "a_fz", "a_ux", "a_uy", "a_uz")


def muestra(accion, k, u):
	"""canal k de la acción en u (0..1): curva de Hermite que pasa por las claves (tangentes de Catmull-Rom; en los
	extremos, parada: empieza y acaba sin tirones). La orientación del arma (a_f*, a_u*) va aparte: ver _orientacion"""
	if k in _ORIENTACION:
		return _orientacion(accion, u)[_ORIENTACION.index(k)]
	cl = accion["claves"]
	return _hermite([t for t, _ in cl], _rellenar(cl, k), u)


# (2026-11-09: "con el arma blanca larga, al golpear hacia el piso da un giro extraño") la orientación del arma NO se
# interpola canal a canal: entre dos claves casi opuestas (el arma apuntando arriba-atrás y luego abajo-delante) la
# dirección pasaba por casi cero y su "arriba" quedaba paralelo a ella, y el arma daba vueltas sola. Ahora cada clave es
# un giro (cuaternión) y entre claves se gira por el camino más corto (slerp), con el mismo ritmo que las posiciones.
def _q_de_fu(f, up):
	z = _n(tuple(-x for x in f))
	upn = _n(up)
	x = _n((upn[1] * z[2] - upn[2] * z[1], upn[2] * z[0] - upn[0] * z[2], upn[0] * z[1] - upn[1] * z[0]))
	y = (z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0])
	m = ((x[0], y[0], z[0]), (x[1], y[1], z[1]), (x[2], y[2], z[2]))   # columnas x, y, z
	tr = m[0][0] + m[1][1] + m[2][2]
	if tr > 0:
		S = math.sqrt(tr + 1.0) * 2
		return (0.25 * S, (m[2][1] - m[1][2]) / S, (m[0][2] - m[2][0]) / S, (m[1][0] - m[0][1]) / S)
	if m[0][0] > m[1][1] and m[0][0] > m[2][2]:
		S = math.sqrt(1.0 + m[0][0] - m[1][1] - m[2][2]) * 2
		return ((m[2][1] - m[1][2]) / S, 0.25 * S, (m[0][1] + m[1][0]) / S, (m[0][2] + m[2][0]) / S)
	if m[1][1] > m[2][2]:
		S = math.sqrt(1.0 + m[1][1] - m[0][0] - m[2][2]) * 2
		return ((m[0][2] - m[2][0]) / S, (m[0][1] + m[1][0]) / S, 0.25 * S, (m[1][2] + m[2][1]) / S)
	S = math.sqrt(1.0 + m[2][2] - m[0][0] - m[1][1]) * 2
	return ((m[1][0] - m[0][1]) / S, (m[0][2] + m[2][0]) / S, (m[1][2] + m[2][1]) / S, 0.25 * S)


def _fu_de_q(q):
	w, x, y, z = q
	# columnas y (arriba) y z (= -dirección) de la matriz del cuaternión
	col_y = (2 * (x * y - w * z), 1 - 2 * (x * x + z * z), 2 * (y * z + w * x))
	col_z = (2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y))
	return (-col_z[0], -col_z[1], -col_z[2], col_y[0], col_y[1], col_y[2])


def _slerp(a, b, t):
	d = sum(a[i] * b[i] for i in range(4))
	if d < 0:
		b = tuple(-x for x in b)
		d = -d
	if d > 0.9995:
		r = tuple(a[i] + (b[i] - a[i]) * t for i in range(4))
	else:
		th = math.acos(d)
		sa, sb = math.sin((1 - t) * th) / math.sin(th), math.sin(t * th) / math.sin(th)
		r = tuple(sa * a[i] + sb * b[i] for i in range(4))
	l = math.sqrt(sum(x * x for x in r))
	return tuple(x / l for x in r)


def _q_mul(a, b):
	w1, x1, y1, z1 = a
	w2, x2, y2, z2 = b
	return (w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2, w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2,
		w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2, w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2)


def _angulo(a, b):
	return 2 * math.acos(min(1.0, abs(sum(a[i] * b[i] for i in range(4)))))


_CACHE_Q = {}


def _transporta(up, f0, f1):
	"""el "arriba" del arma cuando su dirección pasa de f0 a f1 por el giro más corto (sin girar sobre su eje)"""
	ax = (f0[1] * f1[2] - f0[2] * f1[1], f0[2] * f1[0] - f0[0] * f1[2], f0[0] * f1[1] - f0[1] * f1[0])
	sn = math.sqrt(sum(x * x for x in ax))
	cs = max(-1.0, min(1.0, sum(f0[i] * f1[i] for i in range(3))))
	if sn < 1e-6:
		r = up
	else:
		k = tuple(x / sn for x in ax)
		ang = math.atan2(sn, cs)
		kv = (k[1] * up[2] - k[2] * up[1], k[2] * up[0] - k[0] * up[2], k[0] * up[1] - k[1] * up[0])
		kd = sum(k[i] * up[i] for i in range(3))
		r = tuple(up[i] * math.cos(ang) + kv[i] * math.sin(ang) + k[i] * kd * (1 - math.cos(ang)) for i in range(3))
	d = sum(r[i] * f1[i] for i in range(3))
	return _n(tuple(r[i] - f1[i] * d for i in range(3)))


def _orientaciones_claves(accion):
	"""el giro del arma en cada clave. La dirección (a_f) es la de la clave; el "arriba" (a_u, hacia dónde mira el filo)
	solo manda en la clave del golpe y en la primera y la última (la pose de partida): en las demás se arrastra desde la
	del golpe sin girar el arma sobre su propio eje. Así el arma barre el aire como un golpe de verdad, sin dar vueltas
	sobre sí misma cuando el "arriba" de hoja() cambia de sentido (al cargar, al recoger)"""
	clave = id(accion)
	if clave in _CACHE_Q:
		return _CACHE_Q[clave]
	cl = accion["claves"]
	ts = [t for t, _ in cl]
	n = len(ts)
	vals = [_rellenar(cl, k) for k in _ORIENTACION]
	fs = [_n((vals[0][j], vals[1][j], vals[2][j])) for j in range(n)]
	ups = [_n((vals[3][j], vals[4][j], vals[5][j])) for j in range(n)]
	g = min(range(n), key=lambda j: abs(ts[j] - accion["golpe"]))
	for j in range(g + 1, n - 1):
		ups[j] = _transporta(ups[j - 1], fs[j - 1], fs[j])
	for j in range(g - 1, 0, -1):
		ups[j] = _transporta(ups[j + 1], fs[j + 1], fs[j])
	qs = [_q_de_fu(fs[j], ups[j]) for j in range(n)]
	# entre dos claves casi opuestas (más de ~165°) el camino corto es ambiguo: se elige el sentido en que, a mitad de
	# camino, el arma apunta hacia donde va la mano y hacia delante (la punta va por delante del movimiento)
	ps = [(_rellenar(cl, "a_px")[j], _rellenar(cl, "a_py")[j], _rellenar(cl, "a_pz")[j]) for j in range(n)]
	largo = []
	for j in range(n - 1):
		a, b = qs[j], qs[j + 1]
		if _angulo(a, b) < math.radians(165):
			largo.append(False)
			continue
		mov = _n(tuple(ps[j + 1][i] - ps[j][i] for i in range(3)))

		def nota(q):
			f = _fu_de_q(q)[:3]
			return f[0] * mov[0] + f[1] * mov[1] + f[2] * mov[2] - 0.5 * f[2]
		d = sum(a[i] * b[i] for i in range(4))
		b_largo = b if d < 0 else tuple(-x for x in b)
		largo.append(nota(_slerp_sin_atajo(a, b_largo, 0.5)) > nota(_slerp(a, b, 0.5)) + 0.05)
	_CACHE_Q[clave] = (qs, largo)
	return _CACHE_Q[clave]


def _slerp_sin_atajo(a, b, t):
	"""slerp sin cambiar el signo de b (para ir por el camino largo)"""
	d = max(-1.0, min(1.0, sum(a[i] * b[i] for i in range(4))))
	th = math.acos(d)
	if math.sin(th) < 1e-6:
		return a
	sa, sb = math.sin((1 - t) * th) / math.sin(th), math.sin(t * th) / math.sin(th)
	r = tuple(sa * a[i] + sb * b[i] for i in range(4))
	l = math.sqrt(sum(x * x for x in r))
	return tuple(x / l for x in r)


def _orientacion(accion, u):
	cl = accion["claves"]
	ts = [t for t, _ in cl]
	vals = [_rellenar(cl, k) for k in _ORIENTACION]
	qs, largo = _orientaciones_claves(accion)
	# progreso por las claves (0, 1, 2...) con el mismo ritmo de Hermite que las posiciones
	p = _hermite(ts, list(range(len(ts))), u)
	i = max(0, min(len(ts) - 2, int(p)))
	t = max(0.0, min(1.0, p - i))
	if largo[i]:
		a, b = qs[i], qs[i + 1]
		b = b if sum(a[k] * b[k] for k in range(4)) < 0 else tuple(-x for x in b)
		return _fu_de_q(_slerp_sin_atajo(a, b, t))
	return _fu_de_q(_slerp(qs[i], qs[i + 1], t))


def _hermite(ts, vs, u):
	n = len(ts)
	u = max(0.0, min(1.0, u))
	i = 0
	while i < n - 2 and u > ts[i + 1]:
		i += 1
	t0, t1 = ts[i], ts[i + 1]
	h = max(1e-6, t1 - t0)
	s = (u - t0) / h

	def tg(j):
		if j == 0 or j == n - 1:
			return 0.0
		return (vs[j + 1] - vs[j - 1]) / (ts[j + 1] - ts[j - 1])

	m0, m1 = tg(i) * h, tg(i + 1) * h
	s2, s3 = s * s, s * s * s
	return (2 * s3 - 3 * s2 + 1) * vs[i] + (s3 - 2 * s2 + s) * m0 + (-2 * s3 + 3 * s2) * vs[i + 1] + (s3 - s2) * m1


def pose_accion(accion, u):
	return {k: muestra(accion, k, u) for k in canales(accion["claves"])}
