extends "res://scripts/nivel/mapa_libre.gd"
## Coordenadas en studs. Cada manzana agrupa visuales por material y usa
## cajas independientes como fuente común para física, acústica y navegación.
const SUPERFICIE := preload("res://scripts/nivel/superficie_barrio.gdshader")
const ATREZZO := preload("res://assets/canal/atrezzo.glb")
const AGUA := preload("res://scripts/nivel/agua_canal.gd")
const EQUIPO_CASAS := ["Revolver", "Subfusil", "Escopeta", "Francotirador"]
## El canal corta el plano en dos. El anillo exterior enlaza los dos puentes
## extremos. El resto de la red comparte una sola rasante por orilla.
const OESTE := -396.0
const ESTE := 624.0
const LARGO := 1040.0
const EJES := [-300, -200, -100, 0, 78, 150, 228, 328, 428, 528]
const PUENTES := [-480, -240, 0, 240, 480]
const RADIO := 130.0
const MOTOS := [
	Vector3(7, 0, 80), Vector3(-192, 0, -156), Vector3(236, 0, 160),
	Vector3(436, 0, -295), Vector3(-108, 0, 389)
]
const RONDAS := [
	Vector3(-6, 0, 3), Vector3(9, 0, -12), Vector3(-30, 0, 0), Vector3(78, 0, 44),
	Vector3(-4, 0, -62), Vector3(8, 0, -90), Vector3(-52, 0, 120), Vector3(45, 0, 118),
	Vector3(-101, 0, 53), Vector3(84, 0, -65), Vector3(-38, 0, -120), Vector3(30, 0, -117),
	Vector3(-211, 0, -240), Vector3(-300, 0, 215), Vector3(-148, 0, 360), Vector3(-109, 0, -364),
	Vector3(208, 0, -120), Vector3(228, 0, -71), Vector3(176, 0, 0), Vector3(159, 0, 68),
	Vector3(333, 0, 213), Vector3(412, 0, 242), Vector3(440, 0, 0), Vector3(503, 0, -360),
	Vector3(0, 0, -397), Vector3(150, 0, 338), Vector3(328, 0, -272), Vector3(240, 0, 480)
]
## Ficha de parcela [centro X, centro Z, rotación, programa, rótulo, revestimiento].
## Los primeros cuatro conservan sus identificadores para botiquines y objetivos.
const EDIFICIOS := [
	[-50, 60, PI / 2, 0, "MERCADO · LA RAMBLA", "ladrillo"],
	[39, 60, -PI / 2, 1, "CLÍNICA DEL CANAL", "verde"],
	[189, -60, -PI / 2, 2, "TALLER · DIQUE 3", "acero"],
	[-150, -180, PI / 2, 3, "RESIDENCIAS NORTE", "ocre"],
	[39, -180, PI / 2, 0, "LA LONJA", "verde"],
	[-250, 180, 0, 2, "MOTORES SUR", "ladrillo"],
	[278, 180, PI, 3, "CASA DEL PUERTO", "crema"],
	[378, -300, PI / 2, 1, "CRUZ DEL ESTE", "ladrillo"],
	[-150, 300, -PI / 2, 3, "PATIO DE LOS TILOS", "verde"],
	[-50, -420, PI, 1, "PUESTO NORTE", "ocre"],
	[478, 60, 0, 0, "ABASTOS", "ocre"],
	[278, -420, PI / 2, 2, "DEPÓSITO 8", "rojo"],
	[189, 300, -PI / 2, 0, "MERCADO FLOTANTE", "ladrillo"],
	[-250, -60, 0, 3, "CASA DEL RELOJ", "crema"],
	[378, 420, PI, 2, "TERMINAL SUR", "acero"],
	[-50, 420, 0, 1, "AUXILIO SUR", "verde"]
]
const TEXTURAS_PBR := {
	"Asphalt": preload("res://assets/pbr/asfalto.png"),
	"Concrete": preload("res://assets/pbr/hormigon.png"),
	"Brick": preload("res://assets/pbr/ladrillo.png"),
	"Wood": preload("res://assets/pbr/madera.png"),
	"Tile": preload("res://assets/pbr/baldosa.png"),
	"Metal": preload("res://assets/pbr/metal.png"),
	"Dirt": preload("res://assets/pbr/tierra.png"),
}
const PALETA := {
	"asfalto": ["333941", 4, "Asphalt"], "acera": ["837e70", 2, "Concrete"],
	"ladrillo": ["8d503e", 1, "Brick"], "hormigon": ["817d70", 0, "Concrete"],
	"crema": ["b4a991", 0, "Concrete"], "verde": ["497d73", 0, "Concrete"],
	"ocre": ["a4865e", 0, "Concrete"], "acero": ["293a3f", 0, "Metal"],
	"metal": ["637074", 0, "Metal"], "amarillo": ["e2a540", 0, "Metal"],
	"rojo": ["92382e", 0, "Metal"], "blanco": ["c9c9ad", 0, "Concrete"],
	"madera": ["77533b", 3, "Wood"], "mosaico": ["8a9490", 7, "Tile"],
	"sanitario": ["a5b2a5", 7, "Tile"], "portal": ["515a62", 7, "Tile"],
	"cesped": ["697b4b", 0, "Dirt"],
	"hojas": ["59623c", 0, ""], "hojas2": ["818150", 0, ""],
	"cristal": ["263a43", 0, ""], "luz": ["ffcb84", 0, ""]
}

const RUTAS := "res://assets/canal/navegacion.res"
var generar_rutas := false
var firma_geometria := 0
var _materiales := {}
var _lotes := {}
var _fachada_lejana := ShaderMaterial.new()
var _cubos := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 72103
	_preparar_materiales()
	_red_vial()
	_ronda()
	_astillero()
	_ribera()
	_manzanas()
	_puesto_control()
	_publicar_lotes()
	_firmar_solidos()
	if generar_rutas:
		return
	var nav := load(RUTAS) as NavigationMesh if ResourceLoader.exists(RUTAS) else null
	if nav == null or nav.get_meta("firma", -1) != firma_geometria:
		push_warning("Geometría del Canal modificada. Regenerar con herramientas/hornear_canal.gd")
		nav = null
	preparar_mapa(RONDAS, MOTOS, nav)
	for i in EDIFICIOS.size():
		var casa := get_node("Casa%d" % i) as Node3D
		var tipo: int = EDIFICIOS[i][3]
		dejar_equipo(EQUIPO_CASAS[tipo], casa.to_global(Vector3(1.7, 0.28, 4.5)), casa.rotation.y + 0.45)
	dejar_equipo("Hacha", Vector3(9, 0, 55), 0.65)
	dejar_equipo("Palanca", Vector3(-10, 0, 62), -0.5)
	var recogibles := RecogiblesCanal.new()
	recogibles.name = "Recogibles"
	add_child(recogibles)
	recogibles.iniciar(self)
	if ModoBarrio.sobrevivir:
		var partida := SobrevivirBarrio.new()
		partida.name = "Sobrevivir"
		add_child(partida)
		partida.iniciar(self)
	else:
		var muerte := MuerteMapaLibre.new()
		muerte.name = "MuerteMapaLibre"
		add_child(muerte)
		muerte.iniciar(self)


## Invalidar la navegación al mover un sólido o cambiar su forma.
## Redondear solo en la firma para tolerar diferencias de trigonometría.
func _firmar_solidos() -> void:
	firma_geometria = hash([DirectorZombis.CELDA, DirectorZombis.ALTO_CELDA])
	for cuerpo: StaticBody3D in find_children("*", "StaticBody3D", true, false):
		if not cuerpo.get_collision_layer_value(1):
			continue
		for col in cuerpo.get_children():
			if not col is CollisionShape3D or col.disabled:
				continue
			var forma: Shape3D = col.shape
			var tam: Vector3
			if forma is BoxShape3D:
				tam = forma.size
			elif forma is CylinderShape3D:
				tam = Vector3(forma.radius, forma.height, 0.0)
			else:
				push_error("Forma no contemplada al preparar las rutas del Canal")
				continue
			var t: Transform3D = col.global_transform
			firma_geometria = hash([firma_geometria, Vector3i((t.origin * 100).round()),
				Vector3i((t.basis.x * 1000).round()), Vector3i((t.basis.y * 1000).round()),
				Vector3i((tam * 100).round())])


func _preparar_materiales() -> void:
	_fachada_lejana.shader = preload("res://scripts/nivel/fachada_lejana.gdshader")
	for clave in PALETA:
		var ficha: Array = PALETA[clave]
		if clave in ["cristal", "luz"]:
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(ficha[0])
			material.roughness = 0.24 if clave == "cristal" else 0.48
			if clave == "luz":
				material.emission_enabled = true
				material.emission = Color(ficha[0])
				material.emission_energy_multiplier = 1.1
			_materiales[clave] = material
		else:
			var material := ShaderMaterial.new()
			material.shader = SUPERFICIE
			material.set_shader_parameter("color_base", Color(ficha[0]))
			material.set_shader_parameter("acabado", ficha[1])
			material.set_shader_parameter("escala_instancia", true)
			var textura: Texture2D = TEXTURAS_PBR.get(ficha[2])
			if textura:
				material.set_shader_parameter("usar_pbr", true)
				material.set_shader_parameter("mapa_pbr", textura)
				# El acero visto es conductor. Puentes y postes pintados son dieléctricos.
				material.set_shader_parameter("metal_pbr", 0.65 if clave in ["acero", "metal"] else 0.0)
			_materiales[clave] = material


func _sector(id: String, punto := Vector3.ZERO) -> Node3D:
	var sector := Node3D.new()
	sector.name = id
	sector.position = punto
	add_child(sector)
	_lotes[sector] = {}
	_cubos[sector] = {}
	return sector


func _caja(sector: Node3D, punto: Vector3, tam: Vector3, acabado: String, solido := false, giro := 0.0) -> void:
	var lote: Dictionary = _lotes[sector]
	if not lote.has(acabado):
		lote[acabado] = []
	lote[acabado].append(Transform3D(Basis(Vector3.UP, giro).scaled_local(tam), punto))
	if not solido:
		return
	_colision_caja(sector, punto, tam, acabado, giro)


func _colision_caja(sector: Node3D, punto: Vector3, tam: Vector3, acabado: String, giro := 0.0) -> void:
	var grupos: Dictionary = _cubos[sector]
	var audio: String = PALETA[acabado][2]
	if not grupos.has(audio):
		var soporte := StaticBody3D.new()
		soporte.name = "Colision" + audio
		soporte.set_meta("superficie_audio", audio)
		sector.add_child(soporte)
		grupos[audio] = soporte
	var col := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	col.shape = forma
	col.position = punto
	col.rotation.y = giro
	grupos[audio].add_child(col)


func _publicar_lotes() -> void:
	var mallas := {}
	for acabado in _materiales:
		var malla := BoxMesh.new()
		malla.material = _materiales[acabado]
		mallas[acabado] = malla
	for sector in _lotes:
		for acabado in _lotes[sector]:
			var piezas: Array = _lotes[sector][acabado]
			var malla: BoxMesh = mallas[acabado]
			var lote := MultiMesh.new()
			lote.transform_format = MultiMesh.TRANSFORM_3D
			lote.mesh = malla
			lote.instance_count = piezas.size()
			for i in piezas.size():
				lote.set_instance_transform(i, piezas[i])
			var dibujo := MultiMeshInstance3D.new()
			dibujo.name = acabado.capitalize()
			dibujo.multimesh = lote
			if sector.name.begins_with("Parcela") or sector.name.begins_with("Casa"):
				dibujo.visibility_range_end = 440.0 if acabado in ["madera","hojas","hojas2","luz","amarillo"] else 750.0
				dibujo.visibility_range_end_margin = 20.0
			if acabado == "luz":
				dibujo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sector.add_child(dibujo)
			if sector is MeshInstance3D:
				dibujo.visibility_parent = dibujo.get_path_to(sector)
				dibujo.visibility_range_end = 260.0
	_lotes.clear()
	_cubos.clear()


func _red_vial() -> void:
	for lado in [-1, 1]:
		var borde := 97.0 if lado < 0 else 131.0
		var limite := OESTE if lado < 0 else ESTE
		var suelo := _sector("OrillaOeste" if lado < 0 else "OrillaEste")
		_caja(suelo, Vector3((borde + limite) / 2, -1, 0), Vector3(absf(borde - limite), 2, LARGO), "asfalto", true)
		_caja(suelo, Vector3(limite - lado, 4.0, 0), Vector3(2, 8, LARGO), "ladrillo", true)
		for sentido in [-1, 1]:
			_caja(suelo, Vector3((borde + limite) / 2, 4, sentido * (LARGO / 2 - 1)), Vector3(absf(borde - limite), 8, 2), "ladrillo", true)
	# Cada cruce tiene espacio suficiente para girar sin tocar los bordillos.
	for x in EJES:
		var via := _sector("Avenida", Vector3(x, 0, 0))
		for z in range(-420, 421, 120):
			if x == 328 and absi(z) < 240:
				continue
			if (x == -300 or x == 528) and absi(z) == 420:
				continue
			for i in range(-36, 37, 12):
				_caja(via, Vector3(0, 0.018, z + i), Vector3(0.21, 0.019, 5), "amarillo")
			for s in [-1, 1]:
				_caja(via, Vector3(12.5 * s, 0.015, z), Vector3(0.17, 0.02, 81), "blanco")
				if absi(z) == 60 or x in [78, 150]:
					for j in range(-4, 5):
						_caja(via, Vector3(j * 2.84, 0.022, z + s * 42), Vector3(1.38, 0.024, 4.6), "blanco")
		if x in [-300, 528]:
			for s in [-1, 1]:
				for z in range(380, 451, 12):
					_caja(via, Vector3(0, 0.02, s * z), Vector3(0.2, 0.02, 5), "amarillo")
	for z in range(-360, 361, 120):
		var via := _sector("Transversal", Vector3(0, 0, z))
		for i in EJES.size() - 1:
			var x0: int = EJES[i]
			if x0 == 78:
				continue
			var x1: int = EJES[i + 1]
			if absi(z) == 120:
				if x0 == 328:
					x0 = int(eje_astillero(z))
				if x1 == 328:
					x1 = int(eje_astillero(z))
			for x in range(x0 + 20, x1 - 16, 12):
				_caja(via, Vector3(x, 0.02, 0), Vector3(5, 0.02, 0.21), "amarillo")
			for s in [-1, 1]:
				_caja(via, Vector3((x0 + x1) * 0.5, 0.015, s * 12.5), Vector3(x1 - x0 - 36, 0.02, 0.17), "blanco")


## Las bandas siguen una polilínea con normales compartidas en cada vértice.
## El asfalto plano y continuo evita contactos en las juntas de las curvas.
func _banda(sector: Node3D, puntos: PackedVector3Array, ancho: float, acabado: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in puntos.size():
		var d := puntos[mini(i + 1, puntos.size() - 1)] - puntos[maxi(i - 1, 0)]
		var lado := d.cross(Vector3.UP).normalized() * (ancho * 0.5)
		for v in [puntos[i] - lado, puntos[i] + lado]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		if i > 0:
			var k := i * 2
			for j in [k - 2, k, k - 1, k, k + 1, k - 1]:
				st.add_index(j)
	var franja := MeshInstance3D.new()
	franja.mesh = st.commit()
	franja.material_override = _materiales[acabado]
	franja.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sector.add_child(franja)


func _arco(centro: Vector3, radio: float, inicio: float, longitud: float, pasos: int) -> PackedVector3Array:
	var linea := PackedVector3Array()
	for i in pasos + 1:
		var a := inicio + longitud * i / pasos
		linea.append(centro + Vector3(cos(a), 0, sin(a)) * radio)
	return linea


## Una S larga junto a los talleres del este. Las tangentes son paralelas a
## la avenida en las uniones con el resto de la trama y al llegar a cada cruce.
func eje_astillero(z: float) -> float:
	return 328.0 + signf(z) * 42.0 * pow(sin(PI * z / 240.0), 2)


func _astillero() -> void:
	var via := _sector("BulevarDelAstillero")
	for centro in [-180, -60, 60, 180]:
		var s := signi(centro)
		var parque := _sector("JardinesDelPuerto", Vector3(0, 0, centro))
		for lado in [-1, 1]:
			var borde := PackedVector3Array()
			var acera := PackedVector3Array()
			for z in range(centro - 44, centro + 45, 2):
				var x := eje_astillero(z)
				borde.append(Vector3(x + 13 * lado, 0.024, z))
				acera.append(Vector3(x + 18 * lado, 0.026, z))
			_banda(via, borde, 0.23,"blanco")
			_banda(via, acera, 6.0,"acera")
		for z in range(centro - 36, centro + 37, 12):
			var ang := atan2(eje_astillero(z + 1) - eje_astillero(z - 1), 2)
			_caja(via, Vector3(eje_astillero(z), 0.021, z), Vector3(0.22, 0.023, 5.6), "amarillo", false, ang)
		# La acera interior sigue la curva. El muelle exterior tiene un
		# embarcadero de carga abierto con vista al bulevar.
		var exterior := 328 + 78 * s
		_caja(parque, Vector3(exterior, 0.08, 0), Vector3(14, 0.16, 90), "acera", true)
		for i in range(-36, 37, 12):
			var curva := eje_astillero(centro + i)
			var p := Vector3(curva + s * 23, 0, i)
			var ancho := absf(exterior - curva) - 26
			_caja(parque, p + Vector3(s * ancho * 0.5, 0.08, 0), Vector3(ancho, 0.16, 11.99), "cesped", true)
			if i % 24 == 0:
				_farola(parque, p, -s)
				_banco(parque, Vector3(exterior, 0.16, i))
			else:
				_arbol(parque, p + Vector3(2 * s, 0.16, 0))
		var extremo := -signi(centro) * (1 if absi(centro) < 120 else -1)
		var carga := Vector3(328 + s * 56, 0.16, extremo * 25)
		_contenedor(parque, carga,"rojo" if s > 0 else "verde")
		_contenedor(parque, carga + Vector3(s * 11, 0, 0), "acero")
		if centro == -60 or centro == 180:
			_grua(parque, Vector3(328 + s * 46, 0.16, extremo * 35))


## Área de servicio en la parte interior de dos curvas opuestas.
func _estacion(centro: Vector3) -> void:
	var gasolinera := _sector("Estacion", centro)
	_caja(gasolinera, Vector3(0, 0.06, 0), Vector3(42, 0.12, 47), "hormigon", true)
	for s in [-1, 1]:
		_caja(gasolinera, Vector3(s * 10, 0.28, 0), Vector3(4, 0.43, 21), "acera", true)
		_caja(gasolinera, Vector3(s * 10, 6, 0), Vector3(1.2, 12, 1.2), "acero", true)
		for fila in [-1, 1]:
			var pos := Vector3(s * 10, 0.48, fila * 6)
			_caja(gasolinera, pos + Vector3.UP * 2.38, Vector3(2.8, 4.76, 2.46), "rojo", true)
			_caja(gasolinera, pos + Vector3.UP * 3.52, Vector3(2.97, 2.17, 2.64), "crema")
			_caja(gasolinera, pos + Vector3.UP * 3.52, Vector3(3.02, 1.32, 2.08), "acero")
			_caja(gasolinera, pos + Vector3.UP * 3.75, Vector3(3.06, 0.4, 1.53), "luz")
			_caja(gasolinera, pos + Vector3(0, 1.41, 1.58), Vector3(0.38, 2.8, 0.76), "acero")
		_caja(gasolinera, Vector3(0, 11.65, s * 12), Vector3(26, 0.32, 0.94), "luz")
	_caja(gasolinera, Vector3(0, 12.25, 0), Vector3(37, 0.8, 32), "crema", true)
	_caja(gasolinera, Vector3(0, 13.31, 0), Vector3(37.5, 1.48, 32.5), "rojo", true)
	_caja(gasolinera, Vector3(0, 14.15, 0), Vector3(37.7, 0.21, 32.7), "amarillo")
	_rotulo(gasolinera,"E S T A C I Ó N     /     24 H", Vector3(0, 13.32, 16.3), 0.016)


func _curva_parque(centro: Vector3, sx: int, sz: int) -> void:
	var parque := _sector("ParqueRonda", centro)
	_cilindro(parque, Vector3.UP * 0.09, 22, 0.18,"cesped", true)
	_banda(parque, _arco(Vector3.UP * 0.196, 16, 0, TAU, 72), 4.3,"ocre")
	_glorieta(parque)
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		_arbol(parque, Vector3(20 * cos(a), 0.18, 20 * sin(a)))
	_banco(parque, Vector3(12 * sx, 0.18, 0))
	_banco(parque, Vector3(0, 0.18, 12 * sz))


func _ronda() -> void:
	for s in [-1, 1]:
		var longitudinal := _sector("RondaLateral", Vector3(114 + 474 * s, 0, 0))
		for z in range(-348, 350, 12):
			_caja(longitudinal, Vector3(0, 0.018, z), Vector3(0.21, 0.02, 5), "amarillo")
		for z in range(-300, 301, 120):
			_caja(longitudinal, Vector3(-s * 30, 0.09, z), Vector3(31, 0.18, 90), "acera", true)
			_bloque(longitudinal, Vector3(-s * 30, 0.18, z), 22, 60, 19 + posmod(z, 7), "ladrillo")
		for x in [-14.0, 14.0]:
			_caja(longitudinal, Vector3(x, 0.016, 0), Vector3(0.18, 0.02, 700), "blanco")
		var exterior := _sector("RondaTransversal", Vector3(114, 0, 480 * s))
		for x in range(-336, 339, 12):
			if absi(x) > 17:
				_caja(exterior, Vector3(x, 0.018, 0), Vector3(5, 0.02, 0.21), "amarillo")
		_caja(exterior, Vector3(0, 0.016, s * 14), Vector3(688, 0.02, 0.18), "blanco")
		for t in [-1, 1]:
			var esquina := _sector("Curva", Vector3(114 + 344 * t, 0, 350 * s))
			var a0 := PI if t < 0 else 0.0
			var giro: float = PI * 0.5 * s * t
			for r in [RADIO - 14, RADIO + 14]:
				_banda(esquina, _arco(Vector3.UP * 0.026, r, a0, giro, 42), 0.24, "blanco")
			_banda(esquina, _arco(Vector3.UP * 0.023, RADIO + 25, a0, giro, 42), 18,"cesped")
			for i in 24:
				var angulo := a0 + giro * (i + 0.5) / 24.0
				var radial := Vector3(cos(angulo), 0, sin(angulo))
				_caja(esquina, radial * RADIO + Vector3.UP * 0.021, Vector3(0.24, 0.02, 4.1), "amarillo", false, -angulo)
				_caja(esquina, radial * 148 + Vector3.UP * 1.1, Vector3(0.76, 2.2, 9.75), "hormigon", true, -angulo)
				_caja(esquina, radial * 147.6 + Vector3.UP * 1.6, Vector3(0.07, 0.48, 4.7), "amarillo", false, -angulo)
				if i % 3 == 0:
					_arbol(esquina, radial * 155)
			var lote := esquina.position + Vector3(22 * t, 0, 65 * s)
			if t == s:
				_estacion(lote)
			else:
				_curva_parque(lote, t, s)
			# Depósitos de la planta de bombeo al otro lado del guardarraíl.
			for i in 3:
				var centro := Vector3(t * (100 + 22 * i), 0, s * (145 - 17 * i))
				var h := 19.0 + 6 * i
				_cilindro(esquina, centro + Vector3.UP * (h * 0.5), 12, h,"hormigon", true)
				_cilindro(esquina, centro + Vector3.UP * (h - 3), 12.1, 2,"verde")
				_cilindro(esquina, centro + Vector3.UP * h, 12.5, 0.73,"acero", true)
				_cilindro(esquina, centro + Vector3.UP * (h + 1.5), 2.6, 3,"metal", true)
			_caja(esquina, Vector3(98 * t, 0.08, 38 * s), Vector3(20, 0.16, 22), "cesped", true)
			for i in [-1, 1]:
				_arbol(esquina, Vector3(98 * t, 0.16, 38 * s + i * 6))
		# Barrera de seguridad que continúa exactamente desde el extremo del arco.
		for t in [-1, 1]:
			_caja(exterior, Vector3(t * 180.5, 1.1, s * 18), Vector3(327, 2.2, 0.8), "hormigon", true)
			for x in range(42, 340, 27):
				_arbol(exterior, Vector3(t * x, 0, s * 26))
		_caja(longitudinal, Vector3(s * 18, 1.1, 0), Vector3(0.8, 2.2, 700), "hormigon", true)
		for z in range(-334, 350, 27):
			_arbol(longitudinal, Vector3(s * 26, 0, z))


func _ribera() -> void:
	var cauce := _sector("Canal")
	var agua := AGUA.new()
	agua.name = "Agua"
	agua.position = Vector3(114, -3.22, 0)
	agua.largo_agua = LARGO
	cauce.add_child(agua)
	_caja(cauce, Vector3(114, -5.15, 0), Vector3(34, 1, LARGO), "hormigon", true)
	for lado in [-1, 1]:
		_caja(cauce, Vector3(114, -0.5, lado * (LARGO / 2 - 1)), Vector3(34, 12, 2), "hormigon", true)
		_caja(cauce, Vector3(114 + 18 * lado, -3.3, 0), Vector3(2, 6.56, LARGO), "ladrillo", true)
		for z in range(-360, 361, 240):
			var paseo := _sector("Alameda", Vector3(114 + lado * 17, 0, z))
			_caja(paseo, Vector3(lado * 4, 0.09, 0), Vector3(8, 0.18, 210), "acera", true)
			var sendero := PackedVector3Array()
			for i in range(-104, 105, 2):
				var x: float = lado * (4.0 + 1.7 * sin(i * 0.049))
				sendero.append(Vector3(x, 0.20, i))
			_banda(paseo, sendero, 2.6,"ocre")
			for i in range(-90, 91, 30):
				_farola(paseo, Vector3(lado * 7, 0.18, i), -lado)
				if i % 60 == 0:
					_banco(paseo, Vector3(lado * 1.7, 0.18, i + 5))
				else:
					_arbol(paseo, Vector3(lado * 5.9, 0.18, i + 9))
			# Dejar una salida en cada extremo, con peldaños hasta el fondo.
			_caja(paseo, Vector3(0.21 * lado, 0.53, 0), Vector3(0.42, 0.88, 172), "hormigon", true)
			for i in range(-85, 86, 5):
				_caja(paseo, Vector3(0.21 * lado, 1.75, i), Vector3(0.18, 1.6, 0.18), "acero")
			_caja(paseo, Vector3(0.21 * lado, 2.52, 0), Vector3(0.22, 0.18, 172), "acero", true)
			for s in [-1, 1]:
				_escalera_canal(paseo, -2.8 * lado, 87.9, s)
		# También hay salida si se cae al agua detrás de los puentes exteriores.
		for s in [-1, 1]:
			_escalera_canal(cauce, 114 + lado * 14.2, 498.0, s)
	for z in PUENTES:
		_puente(z)


func _escalera_canal(sector: Node3D, x: float, inicio: float, sentido: int) -> void:
	for i in 8:
		var h := (i + 1) * 0.60
		var pos := Vector3(x, -4.65 + h * 0.5, sentido * (inicio + i * 2))
		_caja(sector, pos, Vector3(5.6, h, 2.01), "hormigon", true)
	var cima := Vector3(x, -0.33, sentido * (inicio + 16.1))
	_caja(sector, cima, Vector3(5.6, 0.96, 2.3), "madera", true)


func _puente(z: int) -> void:
	var puente := _sector("Puente%d" % z, Vector3(114, 0, z))
	_caja(puente, Vector3(0, -0.55, 0), Vector3(34, 1.1, 30), "asfalto", true)
	for x in range(-30, 31, 12):
		_caja(puente, Vector3(x, 0.022, 0), Vector3(5, 0.02, 0.21), "amarillo")
	for s in [-1, 1]:
		_caja(puente, Vector3(0, 0.09, 13.5 * s), Vector3(34, 0.18, 3), "acera", true)
		_caja(puente, Vector3(0, 1.04, 14.7 * s), Vector3(34, 2.08, 0.54), "acero", true)
		_caja(puente, Vector3(0, 2.12, 14.7 * s), Vector3(34, 0.14, 0.63), "crema")
		if absi(z) == 480:
			continue
		# Arco parabólico visto desde el paseo. Los tirantes quedan sobre el pretil.
		var tinte := "rojo" if z == 0 else "verde"
		for i in range(-17, 17):
			var y0 := 3 + 10 * (1.0 - pow(i / 17.0, 2))
			var y1 := 3 + 10 * (1.0 - pow((i + 1) / 17.0, 2))
			_viga(puente, Vector3(i, y0, 14.7 * s), Vector3(i + 1, y1, 14.7 * s), 0.71, tinte)
			if i % 3 == 0:
				_caja(puente, Vector3(i, (y0 + 2) / 2, 14.7 * s), Vector3(0.14, y0 - 2, 0.14), "metal")
		for x in [-17, 17]:
			_caja(puente, Vector3(x, 1.9, s * 14.7), Vector3(0.92, 3.8, 0.93), tinte, true)
			_caja(puente, Vector3(x, 4.09, s * 14.7), Vector3(0.68, 0.38, 0.68), "luz")


func _viga(sector: Node3D, a: Vector3, b: Vector3, grosor: float, color: String) -> void:
	var d := b - a
	var tam := Vector3(d.length() + 0.04, grosor, grosor)
	var base := Basis(Vector3.BACK, atan2(d.y, d.x)).scaled_local(tam)
	var lotes: Dictionary = _lotes[sector]
	if not lotes.has(color):
		lotes[color] = []
	lotes[color].append(Transform3D(base, (a + b) * 0.5))


func _banco(sector: Node3D, p: Vector3) -> void:
	for i in [-1, 0, 1]:
		_caja(sector, p + Vector3(i * 0.49, 1.33, 0), Vector3(0.44, 0.2, 5), "madera")
	_colision_caja(sector, p + Vector3.UP * 1.33, Vector3(1.42, 0.2, 5), "madera")
	for s in [-1, 1]:
		_caja(sector, p + Vector3(0, 0.63, s * 1.95), Vector3(1.3, 1.26, 0.28), "metal", true)


func _manzanas() -> void:
	var locales := {}
	for i in EDIFICIOS.size():
		var d: Array = EDIFICIOS[i]
		locales[Vector2i(d[0], d[1])] = i
	for n in EJES.size() - 1:
		if EJES[n] == 78:
			continue
		var x := int((EJES[n] + EJES[n + 1]) * 0.5)
		var ancho := float(EJES[n + 1] - EJES[n]) - 30.0
		for z in range(-420, 421, 120):
			if absi(z) < 240 and x == 328 + 50 * signi(z):
				continue # jardines en el interior de las dos curvas
			if absi(z) == 420 and (x == -250 or x == 478):
				continue # se abre el arco de la ronda
			var solar := _sector("Parcela_%d_%d" % [x, z], Vector3(x, 0, z))
			var codigo := posmod(n * 5 + int((z + 420) / 120.0) * 3, 11)
			var local: int = locales.get(Vector2i(x, z), -1)
			_caja(solar, Vector3(0, 0.074, 0), Vector3(ancho, 0.148, 90), "acera", true)
			for s in [-1, 1]:
				var borde: float = s * (ancho / 2 - 1.7)
				_farola(solar, Vector3(borde, 0.148, 34 * s), -s)
				_caja(solar, Vector3(borde, 0.166, -37 * s), Vector3(2.1, 0.034, 3.8), "acero")
				for j in range(-2, 3):
					_caja(solar, Vector3(borde, 0.193, -37 * s + j * 0.65), Vector3(1.85, 0.03, 0.12), "metal")
			if local >= 0:
				_local(solar, local, ancho)
			elif codigo in [0, 6] or (x == 39 and z == -60) or (x == 189 and z == 60):
				_plaza(solar, ancho)
			elif (x >= 278 and z >= -180) or (x == -250 and z < -60):
				_darsena(solar, ancho, codigo)
			else:
				_residencial(solar, ancho, codigo)


func _local(solar: Node3D, i: int, ancho: float) -> void:
	var d: Array = EDIFICIOS[i]
	var casa := _sector("Casa%d" % i, solar.position)
	casa.rotation.y = d[2]
	_edificio(casa, d[3], d[4], d[5])
	# Las dos salidas desembocan en patios distintos. Marquesina de carga atrás.
	for s in [-1, 1]:
		_caja(casa, Vector3(7 * s, 3.48, -16), Vector3(0.32, 6.94, 0.32), "acero", true)
		_caja(casa, Vector3(7 * s, 7.15, -14), Vector3(0.46, 0.53, 5.2), "acero")
	_caja(casa, Vector3(0, 7.44, -14.5), Vector3(15.3, 0.27, 5.21), "metal")
	for s in [-1, 1]:
		if d[2] == 0 or d[2] == PI:
			_arbol(solar, Vector3(19 * s, 0.15, 25 * s))
			_banco(solar, Vector3(-13 * s, 0.15, 29 * s))
		else:
			_arbol(solar, Vector3((ancho * 0.5 - 7) * s, 0.15, 25 * s))
			if s == 1 and i % 2 == 0:
				_bloque(solar, Vector3(0, 0.15, 33), ancho - 17, 17, 18.5 + (i % 4) * 4,"ladrillo")
			else:
				_puesto(solar, Vector3(0, 0.15, 31 * s), d[5])


func _puesto(sector: Node3D, pos: Vector3, color: String) -> void:
	_caja(sector, pos + Vector3(0, 1.34, 0), Vector3(12, 2.68, 4), "madera", true)
	for i in range(-3, 4):
		_caja(sector, pos + Vector3(i * 2, 7, 0), Vector3(2, 0.28, 8), color if i % 2 else "crema", true)
		_caja(sector, pos + Vector3(i * 2, 6.6, 3.9), Vector3(2, 0.72, 0.19), color if i % 2 else "crema")
	for s in [-1, 1]:
		_caja(sector, pos + Vector3(s * 5.7, 4.78, -1.57), Vector3(0.3, 4.2, 0.3), "acero", true)
		_caja(sector, pos + Vector3(s * 3, 2.95, 0), Vector3(4.5, 0.56, 3), "ocre")
		for j in 5:
			_caja(sector, pos + Vector3(s * (1.4 + j * 0.8), 3.41, 0), Vector3(0.69, 0.42, 2.6), "rojo" if s < 0 else "hojas2")


## Un plano por cara sustituye los cristales, repisas y montantes. Godot
## intercambia el conjunto por distancia con histéresis y por cámara.
func _fachada(sector: Node3D, base: Vector3, ancho: float, fondo: float, altura: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plantas := range(5, int(altura) - 1, 6).size()
	for normal in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		var largo := ancho if normal.z != 0 else fondo
		var profundidad := fondo if normal.z != 0 else ancho
		var paso := largo / maxi(2, int(largo / 6))
		var eje := Vector3.RIGHT if normal.z != 0 else Vector3.BACK
		var centro: Vector3 = base + normal * (profundidad * 0.5 + 0.17)
		var esquinas := [Vector2.ZERO, Vector2(largo, 0), Vector2(largo, altura), Vector2(0, altura)]
		var indices := [0, 2, 1, 0, 3, 2] if eje.cross(Vector3.UP).dot(normal) > 0 else [0, 1, 2, 0, 2, 3]
		for indice in indices:
			var uv: Vector2 = esquinas[indice]
			st.set_uv(uv)
			st.set_uv2(Vector2(paso, plantas))
			st.set_normal(normal)
			st.add_vertex(centro + eje * (uv.x - largo * 0.5) + Vector3.UP * uv.y)
	var vista := MeshInstance3D.new()
	vista.name = "FachadaLejana"
	vista.mesh = st.commit()
	vista.material_override = _fachada_lejana
	vista.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vista.visibility_range_begin = 165.0
	vista.visibility_range_begin_margin = 9.0
	vista.visibility_range_end = 700.0
	vista.visibility_range_end_margin = 12.0
	sector.add_child(vista, true)
	_lotes[vista] = {}
	return vista


func _bloque(sector: Node3D, base: Vector3, ancho: float, fondo: float, altura: float, color: String) -> void:
	_caja(sector, base + Vector3.UP * altura * 0.5, Vector3(ancho, altura, fondo), color, true)
	_caja(sector, base + Vector3.UP * (altura + 0.3), Vector3(ancho + 0.93, 0.61, fondo + 0.93), "crema", true)
	_caja(sector, base + Vector3.UP * (altura + 1.71), Vector3(ancho * 0.5, 2.22, fondo * 0.46), "metal", true)
	_caja(sector, base + Vector3.UP * 0.64, Vector3(ancho + 0.2, 1.28, fondo + 0.2), "acero")
	var ventanas := _fachada(sector, base, ancho, fondo, altura)
	for s in [-1, 1]:
		# Ventanas a cuatro fachadas. Borde de hormigón y paños verticales de vidrio.
		for eje in 2:
			var frontal := eje == 0
			var largo := ancho if frontal else fondo
			var eje_z := Vector3.BACK if frontal else Vector3.RIGHT
			var eje_x := Vector3.RIGHT if frontal else Vector3.BACK
			var normal: Vector3 = eje_z * s
			var cara := base + normal * ((fondo if frontal else ancho) * 0.5 + 0.09)
			var columnas := maxi(2, int(largo / 6))
			var paso := largo / columnas
			for k in columnas:
				var centro := cara + eje_x * (paso * (k + 0.5) - largo * 0.5)
				for y in range(5, int(altura) - 1, 6):
					var v := centro + Vector3.UP * y
					_caja(ventanas, v, eje_x * (paso * 0.66) + Vector3.UP * 3.14 + eje_z * 0.16,"cristal")
					if y < 13 or k % 3 == 0:
						_caja(ventanas, v + normal * 0.12 - Vector3.UP * 1.68, eje_x * (paso * 0.78) + Vector3.UP * 0.23 + eje_z * 0.64,"crema")
					if k % 3 == 1:
						_caja(ventanas, v + normal * 0.11, eje_x * 0.15 + Vector3.UP * 3.16 + eje_z * 0.12,"metal")
		var puerta := base + Vector3(0, 0, s * (fondo * 0.5 + 0.22))
		_caja(sector, puerta + Vector3.UP * 3.4, Vector3(5.8, 6.8, 0.4), "acero")
		_caja(sector, puerta + Vector3.UP * 7.1, Vector3(8, 0.42, 3), "metal", true)
		for j in [-1, 1]:
			_caja(sector, puerta + Vector3(1.35 * j, 3.92, 0.24 * s), Vector3(2.25, 4, 0.14), "cristal")


func _residencial(solar: Node3D, ancho: float, codigo: int) -> void:
	var fachadas := ["ocre","ladrillo","verde","crema","hormigon"]
	# Frente bajo en la entrada para conservar el sol de tarde en la aduana.
	var entrada := solar.position == Vector3(-50, 0, 180)
	var torre := codigo in [3, 8, 9] and not entrada
	var h := _rng.randf_range(36, 57) if torre else _rng.randf_range(16, 26)
	if entrada:
		h = 15.5
	_bloque(solar, Vector3(0, 0.15, -21), ancho - 14, 31, h, fachadas[codigo % 5])
	if torre:
		_bloque(solar, Vector3(0, 0.15, -21) + Vector3.UP * (h + 3), ancho * 0.42, 13, 13,"acero")
	elif codigo in [2, 5, 7]:
		_torre_agua(solar, h)
	for s in [-1, 1]:
		_arbol(solar, Vector3(s * (ancho * 0.5 - 5), 0.15, 1))
	if codigo % 2 == 0:
		_bloque(solar, Vector3(0, 0.15, 24), ancho - 20, 23, 18 + codigo, fachadas[(codigo + 1) % 5])
	else:
		_bloque(solar, Vector3(ancho * 0.19, 0.15, 22), ancho * 0.4, 29, 16 + codigo,"ladrillo")
		_puesto(solar, Vector3(-ancho * 0.24, 0.15, 17), "rojo")
		_banco(solar, Vector3(-ancho * 0.28, 0.15, 29))


## Tambor de la plaza y depósitos del puerto. Las tapas quedan transitables.
func _cilindro(sector: Node3D, centro: Vector3, radio: float, alto: float, color: String, solido := false) -> void:
	var m := CylinderMesh.new()
	m.radial_segments = 40
	m.rings = 1
	m.top_radius = radio
	m.bottom_radius = radio
	m.height = alto
	m.material = _materiales[color]
	var visual := MeshInstance3D.new()
	visual.mesh = m
	visual.position = centro
	sector.add_child(visual)
	if solido:
		var cuerpo := StaticBody3D.new()
		cuerpo.position = centro
		cuerpo.set_meta("superficie_audio", PALETA[color][2])
		var col := CollisionShape3D.new()
		var forma := CylinderShape3D.new()
		forma.radius = radio
		forma.height = alto
		col.shape = forma
		cuerpo.add_child(col)
		sector.add_child(cuerpo)


func _glorieta(solar: Node3D) -> void:
	_cilindro(solar, Vector3.UP * 0.24, 9.4, 0.26,"portal", true)
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		var eje := Vector3(cos(a), 0, sin(a))
		_caja(solar, eje * 8 + Vector3.UP * 5, Vector3(0.51, 9.6, 0.51), "verde", true, -a)
		_caja(solar, eje * 8 + Vector3.UP * 0.95, Vector3(1.03, 1.4, 1.03), "crema", true, -a)
		_caja(solar, eje * 8 + Vector3.UP * 8.9, Vector3(0.93, 0.53, 0.93), "amarillo", false, -a)
		_caja(solar, eje * 5 + Vector3.UP * 9.3, Vector3(10, 0.6, 0.42), "verde", false, -a)
	_cilindro(solar, Vector3.UP * 9.82, 10.1, 0.5,"acero", true)
	_cilindro(solar, Vector3.UP * 10.21, 9.9, 0.29,"ocre")
	_cilindro(solar, Vector3.UP * 10.63, 8.45, 0.64,"verde", true)
	_cilindro(solar, Vector3.UP * 11.69, 4.3, 1.5,"cristal", true)
	_cilindro(solar, Vector3.UP * 12.6, 4.8, 0.48,"acero", true)
	_lampara(solar, Vector3.UP * 8.86, Color("ffd4a6"))


func _torre_agua(solar: Node3D, altura: float) -> void:
	var techo := Vector3(0, altura + 2.94, -21)
	for i in 6:
		var a := TAU * i / 6
		var lado := Vector3(cos(a), 0, sin(a))
		_caja(solar, techo + lado * 4.9 + Vector3.UP * 5, Vector3(0.65, 10, 0.65), "acero", true, -a)
		_caja(solar, techo + lado * 4.9 + Vector3.UP * 5.3, Vector3(0.84, 0.5, 5.87), "metal", false, -a)
	_cilindro(solar, techo + Vector3.UP * 10, 7.4, 0.69,"acero", true)
	_cilindro(solar, techo + Vector3.UP * 15, 6.66, 9.6,"rojo", true)
	_cilindro(solar, techo + Vector3.UP * 15, 6.72, 3.4,"crema")
	for h in [11, 19, 20]:
		_cilindro(solar, techo + Vector3.UP * h, 6.98, 0.46,"acero")
	_caja(solar, techo + Vector3.UP * 21.5, Vector3(0.26, 3, 0.26), "metal")
	_caja(solar, techo + Vector3.UP * 23.1, Vector3(0.61, 0.58, 0.61), "luz")


func _plaza(solar: Node3D, ancho: float) -> void:
	var r := minf(20, ancho * 0.5 - 8)
	_caja(solar, Vector3(0, 0.16, 0), Vector3(ancho - 9, 0.025, 79), "cesped")
	_banda(solar, _arco(Vector3.UP * 0.20, r, 0, TAU, 64), 5.6,"ocre")
	_caja(solar, Vector3(0, 0.193, 0), Vector3(5, 0.025, 82), "ocre")
	_caja(solar, Vector3(0, 0.193, 0), Vector3(ancho - 6, 0.025, 5), "ocre")
	var cubierta := solar.position.x < 100 or solar.position.z == 60
	for i in 8:
		var a := (i + 0.5) * TAU / 8
		var pos := Vector3(cos(a), 0, sin(a)) * (r - 3.25 if cubierta else r - 5.5)
		_arbol(solar, pos + Vector3.UP * 0.17)
	for s in [-1, 1]:
		_banco(solar, Vector3(s * 6, 0.37 if cubierta else 0.17, 0))
		for t in [-1, 1]:
			_arbol(solar, Vector3(t * (ancho * 0.5 - 9), 0.17, s * 31))
			_caja(solar, Vector3(t * 11, 1.52, s * 29), Vector3(10, 2.7, 3), "hojas", true)
	if cubierta:
		_glorieta(solar)
		return
	# Obelisco partido, punto de referencia por encima de las copas.
	_caja(solar, Vector3(0, 0.82, 0), Vector3(6, 1.35, 6), "hormigon", true)
	for i in 3:
		var h := 14.0 - i * 3.25
		_caja(solar, Vector3((i - 1) * 1.54, 1.5 + h / 2, 0), Vector3(1.25, h, 2.7), "verde", true)
		_caja(solar, Vector3((i - 1) * 1.54, 1.7 + h, 0), Vector3(1.25, 0.4, 2.7), "amarillo")


func _darsena(solar: Node3D, ancho: float, codigo: int) -> void:
	var tintes := ["rojo","verde","ocre","acero"]
	# Tinglado abierto por ambos extremos con una pasarela central despejada.
	for s in [-1, 1]:
		for z in [-34, -16, 2]:
			_caja(solar, Vector3(20 * s, 7.6, z), Vector3(0.98, 15.2, 0.98), "acero", true)
			_caja(solar, Vector3(20 * s, 1.74, z), Vector3(1.55, 3.48, 1.55), "amarillo", true)
			_viga(solar, Vector3(s * 20, 10.5, z), Vector3(s * 14, 15, z), 0.55,"rojo")
		_caja(solar, Vector3(20 * s, 13.8, -16), Vector3(1.35, 1.7, 39), "rojo")
		for j in 3:
			_contenedor(solar, Vector3(s * 13, 0.15, -27 + j * 11), tintes[(codigo + j) % 4])
		_contenedor(solar, Vector3(s * 21, 0.15, 24), tintes[(codigo + s + 2) % 4])
	_caja(solar, Vector3(0, 15.41, -16), Vector3(46, 0.85, 40), "metal", true)
	for x in [-15, 0, 15]:
		_caja(solar, Vector3(x, 16.34, -16), Vector3(5, 1.03, 33), "cristal")
	if codigo % 2 == 0:
		var pos := Vector3(ancho * 0.5 - 7, 0, -27)
		for i in 8:
			_caja(solar, pos + Vector3.UP * (i * 6 + 3), Vector3(6, 6, 6), "rojo" if i % 2 else "crema", true)
	else:
		_grua(solar, Vector3(-26, 0, 10))


func _contenedor(sector: Node3D, pos: Vector3, color: String) -> void:
	_caja(sector, pos + Vector3.UP * 3.6, Vector3(10, 7.2, 8), color, true)
	for s in [-1, 1]:
		for j in range(-4, 5):
			_caja(sector, pos + Vector3(j, 3.6, s * 4.07), Vector3(0.24, 6.9, 0.17), "acero")
		for j in [-2, 2]:
			_caja(sector, pos + Vector3(5.08 * s, 3.6, j), Vector3(0.19, 7.1, 0.16), "metal")


func _grua(sector: Node3D, pos: Vector3) -> void:
	for s in [-1, 1]:
		_caja(sector, pos + Vector3(s * 1.84, 17, 0), Vector3(1.24, 34, 4), "amarillo", true)
		_caja(sector, pos + Vector3(13, 33 + s * 1.82, 0), Vector3(49, 0.65, 3.5), "amarillo", true)
		for i in range(0, 30, 6):
			_viga(sector, pos + Vector3(-1, i, 2 * s), pos + Vector3(1, i + 6, 2 * s), 0.56,"acero")
	for i in range(-10, 35, 4):
		_viga(sector, pos + Vector3(i, 31, 0), pos + Vector3(i + 4, 35, 0), 0.54,"amarillo")
	_caja(sector, pos + Vector3(-8, 29.5, 0), Vector3(6, 4, 6), "hormigon", true)
	_caja(sector, pos + Vector3(4, 29, 0), Vector3(6, 4, 5), "cristal", true)
	_caja(sector, pos + Vector3(28, 23, 0), Vector3(0.12, 16, 0.12), "acero")
	_caja(sector, pos + Vector3(28, 14.8, 0), Vector3(1.32, 1.8, 1.32), "amarillo")


func _puesto_control() -> void:
	var puesto := _sector("Aduana")
	for z in [39, 57]:
		var h := 3.6 if z == 39 else 3.1
		_caja(puesto, Vector3(-10, h * 0.5, z), Vector3(9, h, 1.4), "hormigon", true)
		for i in range(-2, 3):
			_caja(puesto, Vector3(-10 + i * 1.72, h - 0.67, z + 0.72), Vector3(0.95, 0.67, 0.05), "amarillo")
	_caja(puesto, Vector3(10.9, 4, 34), Vector3(9.2, 8, 14), "verde", true)
	_caja(puesto, Vector3(10.9, 8.26, 34), Vector3(10.7, 0.52, 16), "acero", true)
	_caja(puesto, Vector3(6.17, 4.81, 34), Vector3(0.32, 3.2, 11), "cristal")
	_caja(puesto, Vector3(10.9, 4.81, 41.09), Vector3(7.1, 3.2, 0.2), "cristal")
	_caja(puesto, Vector3(12, 1.42, 47), Vector3(4.9, 2.84, 4.9), "madera", true)
	for x in [10.48, 13.52]:
		_caja(puesto, Vector3(x, 1.42, 47), Vector3(0.2, 2.94, 4.99), "acero")
	_caja(puesto, Vector3(10, 7.5, 22), Vector3(0.84, 15, 0.84), "acero", true)
	_caja(puesto, Vector3(10, 1.35, 22), Vector3(1.64, 2.7, 1.64), "hormigon", true)
	_viga(puesto, Vector3(10, 9, 22), Vector3(3, 14, 22), 0.57, "acero")
	_caja(puesto, Vector3(0, 15, 22), Vector3(21.5, 3.6, 0.6), "verde", true)
	_rotulo(puesto,"← CENTRO    /    PUERTO  →", Vector3(0, 15, 22.36), 0.022)


func _farola(sector: Node3D, punto: Vector3, lado: int) -> void:
	_caja(sector, punto + Vector3(0, 0.6, 0), Vector3(0.75, 1.2, 0.75), "hormigon", true)
	_caja(sector, punto + Vector3(0, 7, 0), Vector3(0.24, 13.4, 0.24), "acero", true)
	_caja(sector, punto + Vector3(lado * 1.25, 13.65, 0), Vector3(2.7, 0.25, 0.24), "acero")
	_caja(sector, punto + Vector3(lado * 2.5, 13.45, 0), Vector3(1.15, 0.18, 0.62), "luz")


func _arbol(sector: Node3D, punto: Vector3) -> void:
	_caja(sector, punto + Vector3(0, 3.8, 0), Vector3(0.82, 7.6, 0.85), "madera", true)
	for i in 15:
		var alto := _rng.randf_range(6.1, 10.6)
		var centro := Vector3(_rng.randf_range(-3.2, 3.2), alto, _rng.randf_range(-2.9, 2.9))
		var ancho := _rng.randf_range(1.6, 3.3)
		_caja(sector, punto + centro, Vector3(ancho, 2.0, ancho), "hojas2" if i % 3 == 0 else "hojas")


func _edificio(casa: Node3D, tipo: int, titulo: String, acabado: String) -> void:
	# Vestíbulo ancho y salida de servicio. El hueco de la mampara conecta
	# ambos ambientes incluso con el radio de navegación del zombi.
	var altura: float = [10.5, 10.0, 15.5, 9.6][tipo]
	var piso: String = ["mosaico", "sanitario", "hormigon", "madera"][tipo]
	_caja(casa, Vector3(0, 0.11, 0), Vector3(32, 0.22, 24), piso, true)
	for z in [-13.2, 13.2]:
		_caja(casa, Vector3(0, 0.115, z), Vector3(13, 0.23, 2.6), "portal", true)
	for z in [-9, -4, 1, 6, 11]:
		_caja(casa, Vector3(0, altura - 0.45, z), Vector3(31, 0.48, 0.62), "metal")
	for x in [-15.08, 15.08]:
		_caja(casa, Vector3(x, 0.53, 0), Vector3(0.25, 0.64, 23.5), "acero")
	for x in [-15.6, 15.6]:
		_caja(casa, Vector3(x, altura / 2, 0), Vector3(0.8, altura, 24), acabado, true)
		for z in [-8, 0, 8]:
			_caja(casa, Vector3(x * 1.029, 3.2, z), Vector3(0.19, 3.7, 4.7), "acero")
			_caja(casa, Vector3(x * 1.038, 3.2, z), Vector3(0.17, 3.3, 4.24), "cristal")
			_caja(casa, Vector3(x * 1.046, 3.2, z), Vector3(0.17, 0.14, 4.24), "metal")
	for z in [-11.65, 11.65]:
		for x in [-10.0, 10.0]:
			_ventanal(casa, x, z, altura, acabado)
		_caja(casa, Vector3(0, (altura + 7.4) / 2, z), Vector3(8, altura - 7.4, 0.7), acabado, true)
		for x in [-4.15, 4.15]:
			_caja(casa, Vector3(x, 3.75, z), Vector3(0.27, 7.5, 1.0), "acero")
	_caja(casa, Vector3(0, altura + 0.34, 0), Vector3(33, 0.68, 25), "acero", true)
	for z in [-12.2, 12.2]:
		_caja(casa, Vector3(0, altura + 1.01, z), Vector3(33, 0.68, 0.5), "crema", true)
	for x in [-16.25, 16.25]:
		_caja(casa, Vector3(x, altura + 1.01, 0), Vector3(0.5, 0.68, 25), "crema", true)
	_rotulo(casa, titulo, Vector3(0, 8.57, 12.18), 0.022)
	_caja(casa, Vector3(0, 7.51, 13), Vector3(14, 0.52, 3.6), "acero")
	_caja(casa, Vector3(0, 7.2, 13.7), Vector3(6, 0.12, 0.30), "luz")
	for x in [-14.4, 14.4]:
		_caja(casa, Vector3(x, 4.1, 12.12), Vector3(0.35, 7.96, 0.29), "acero")
	for i in 6:
		var x := i * 2.21 - 5.53
		var marquesina := ["verde", "blanco", "amarillo", "rojo"][tipo] as String
		_caja(casa, Vector3(x, 7.6, 14.79), Vector3(2.13, 0.63, 0.22), marquesina if i % 2 == 0 else "acero")
	for x in [-12.1, 12.1]:
		_caja(casa, Vector3(x, altura + 0.78, -5.1), Vector3(3.5, 0.87, 4.25), "metal")
		for rejilla in 5:
			_caja(casa, Vector3(x, altura + 0.91, -2.94), Vector3(2.84, 0.075, 0.11), "acero")

	for x in [-10, 10]:
		var ancho := 8.0 if tipo == 2 and x < 0 else 11.2
		var centro := -8.45 if ancho < 10 else float(x)
		_caja(casa, Vector3(centro, 4.2, -1.8), Vector3(ancho, 8.1, 0.55), "crema", true)
		_caja(casa, Vector3(centro, 0.43, -1.45), Vector3(ancho, 0.45, 0.17), "madera")
	_interior(casa, tipo)
	_atrezzo(casa, tipo)
	_lampara(casa, Vector3(0, altura - 1.0, 5), Color("ffcd9a"), true)
	_lampara(casa, Vector3(0, altura - 1.0, -7), Color("bdd8ec"))


func _ventanal(casa: Node3D, x: float, z: float, altura: float, acabado: String) -> void:
	_caja(casa, Vector3(x, 1.3, z), Vector3(12, 2.6, 0.7), acabado, true)
	_caja(casa, Vector3(x, (altura + 6.5) / 2, z), Vector3(12, altura - 6.5, 0.7), acabado, true)
	for lado in [-1, 1]:
		_caja(casa, Vector3(x + lado * 4.48, 4.55, z), Vector3(3.04, 3.9, 0.7), acabado, true)
		_caja(casa, Vector3(x + lado * 2.93, 4.55, z), Vector3(0.15, 3.9, 0.7), "acero")
	for y in [2.66, 4.58, 6.44]:
		_caja(casa, Vector3(x, y, z), Vector3(5.93, 0.16, 0.73), "acero", y == 4.58)
	for dx in [-0.98, 0.98]:
		_caja(casa, Vector3(x + dx, 4.55, z), Vector3(0.12, 3.90, 0.75), "acero", true)
	_caja(casa, Vector3(x, 2.54, z), Vector3(6.15, 0.15, 0.96), "crema")


func _atrezzo(casa: Node3D, tipo: int) -> void:
	var kit := ATREZZO.instantiate()
	var nombres := ["Mercado", "Clinica", "Taller", "Vivienda"]
	var destinos := [Vector3(-9, 2.94, -7), Vector3(9, 2.94, 4), Vector3(10, 2.94, 6), Vector3(10, 2.94, 5)]
	var pieza := kit.get_node(nombres[tipo]) as Node3D
	pieza.owner = null
	pieza.reparent(casa, false)
	pieza.position = destinos[tipo]
	kit.free()


func _interior(casa: Node3D, tipo: int) -> void:
	match tipo:
		0:
			for x in [-10.0, 10.0]:
				_estante(casa, Vector3(x, 0, 4), "verde")
			_mostrador(casa, Vector3(-9, 0, -7), "madera")
			_rotulo(casa, "ALMACÉN", Vector3(-9, 5.5, -1.47), 0.020)
		1:
			_mostrador(casa, Vector3(9, 0, 4), "blanco")
			_estante(casa, Vector3(-11, 0, 5), "blanco")
			for x in [-9.5, 9.5]:
				_caja(casa, Vector3(x, 1.2, -6.6), Vector3(4.5, 2, 6), "metal", true)
				_caja(casa, Vector3(x, 2.36, -6.6), Vector3(4.6, 0.32, 6.1), "verde")
				_caja(casa, Vector3(x, 2.6, -8.6), Vector3(2.7, 0.20, 1.2), "blanco")
			_rotulo(casa, "RECEPCIÓN", Vector3(9, 5.5, -1.47), 0.020)
		2:
			_mostrador(casa, Vector3(10, 0, 6), "metal")
			_estante(casa, Vector3(10, 0, -8), "rojo")
			_altillo(casa)
			_rotulo(casa, "REPUESTOS", Vector3(9, 5.5, -1.47), 0.020)
		3:
			_caja(casa, Vector3(-10, 1.1, 5), Vector3(7.5, 1.9, 3.4), "verde", true)
			_caja(casa, Vector3(-10, 2.4, 3.6), Vector3(7.5, 2.6, 0.60), "verde")
			_caja(casa, Vector3(-9, 0.29, 8.2), Vector3(8.0, 0.12, 2.8), "ocre")
			_mostrador(casa, Vector3(10, 0, 5), "madera")
			_caja(casa, Vector3(-10, 1.2, -7.7), Vector3(7.4, 2, 5.8), "madera", true)
			_caja(casa, Vector3(-10, 2.37, -7.7), Vector3(7.2, 0.34, 5.65), "blanco")
			_estante(casa, Vector3(10, 0, -7), "madera")
			_caja(casa, Vector3(6.8, 3.9, -8.4), Vector3(0.42, 7.4, 6.2), "crema", true)
			_rotulo(casa, "COMEDOR", Vector3(9, 5.5, -1.47), 0.020)


func _altillo(casa: Node3D) -> void:
	# Escalera junto al muro y plataforma de inspección, con paso inferior.
	for i in 9:
		var alto := 0.79 * (i + 1)
		_caja(casa, Vector3(-12.9, 0.22 + alto * 0.5, 9.7 - i * 1.45),
			Vector3(4.5, alto, 1.46), "metal", true)
	_caja(casa, Vector3(-11, 7.04, -6.85), Vector3(8.3, 0.75, 8.7), "metal", true)
	for z in [-10.85, -3.77]:
		_caja(casa, Vector3(-7, 8.45, z), Vector3(0.27, 2.0, 0.27), "amarillo")
	_caja(casa, Vector3(-7, 9.4, -7.3), Vector3(0.24, 0.20, 7.4), "amarillo", true)
	_caja(casa, Vector3(-7, 8.42, -7.3), Vector3(0.18, 0.15, 7.4), "acero", true)
	_caja(casa, Vector3(-13.95, 7.9, -9.55), Vector3(1.6, 0.95, 2.2), "rojo", true)
	_lampara(casa, Vector3(-11.1, 13.3, -7.4), Color("ffd6a9"))


func _mostrador(casa: Node3D, pos: Vector3, acabado: String) -> void:
	_caja(casa, pos + Vector3(0, 1.45, 0), Vector3(7.2, 2.45, 2.1), acabado, true)
	_caja(casa, pos + Vector3(0, 2.78, 0), Vector3(7.5, 0.29, 2.4), "acero", true)
	for x in [-2.35, 0, 2.35]:
		_caja(casa, pos + Vector3(x, 1.88, 1.08), Vector3(1.16, 0.13, 0.14), "metal")


func _estante(casa: Node3D, pos: Vector3, acabado: String) -> void:
	_caja(casa, pos + Vector3(0, 2.35, 0), Vector3(5.8, 4.4, 2.15), acabado, true)
	for y in [0.8, 1.94, 3.08, 4.54]:
		_caja(casa, pos + Vector3(0, y, 0.32), Vector3(6.0, 0.15, 1.8), "acero")
		for x in [-2.35, -1.25, 0.25, 1.9]:
			var alto := _rng.randf_range(0.28, 0.85)
			var color: String = ["ocre", "rojo", "blanco", "metal"][_rng.randi_range(0, 3)]
			var tam := Vector3(0.70, alto, 0.46)
			# La tapa es el soporte sólido. Los estantes inferiores forman parte del mueble.
			if y == 4.54 and not generar_rutas:
				var metal: bool = PALETA[color][2] == "Metal"
				var caja := ObjetoDinamico.caja(tam, _materiales[color], 0.68 if metal else 0.32,
					"Metal" if metal else "Wood", 0.45 if metal else 1.55)
				caja.position = pos + Vector3(x, 4.56 + alto / 2, 0.78)
				casa.add_child(caja)
			else:
				_caja(casa, pos + Vector3(x, y + 0.08 + alto / 2, 1.21), tam, color)


func _lampara(casa: Node3D, pos: Vector3, color: Color, sombra := false) -> void:
	_caja(casa, pos, Vector3(5.4, 0.26, 0.48), "luz")
	var luz := OmniLight3D.new()
	luz.position = pos - Vector3.UP * 0.48
	luz.light_color = color
	luz.light_energy = 1.15
	luz.omni_range = 17.5
	luz.omni_attenuation = 0.95
	luz.shadow_enabled = sombra
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = 44
	luz.distance_fade_length = 20
	luz.distance_fade_shadow = 29
	casa.add_child(luz)


func _rotulo(sector: Node3D, texto: String, pos: Vector3, escala: float) -> void:
	var etiqueta := Label3D.new()
	etiqueta.text = texto
	etiqueta.font_size = 65
	etiqueta.outline_size = 0
	etiqueta.pixel_size = escala
	etiqueta.modulate = Color("f9e5bc")
	etiqueta.visibility_range_end = 140.0
	etiqueta.position = pos
	sector.add_child(etiqueta)
