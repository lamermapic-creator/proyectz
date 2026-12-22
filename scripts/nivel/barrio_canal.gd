extends "res://scripts/nivel/mapa_libre.gd"
## Coordenadas en studs. Cada manzana agrupa visuales por material y usa
## cajas independientes como fuente común para física, acústica y navegación.
const SUPERFICIE := preload("res://scripts/nivel/superficie_barrio.gdshader")
const ATREZZO := preload("res://assets/canal/atrezzo.glb")
const AGUA := preload("res://scripts/nivel/agua_canal.gd")
const EQUIPO_CASAS := ["Revolver", "Subfusil", "Escopeta", "Francotirador"]
const RONDAS := [
	Vector3(-6, 0, 3), Vector3(9, 0, -12), Vector3(-30, 0, 0), Vector3(49, 0, 4),
	Vector3(-4, 0, -62), Vector3(8, 0, -90), Vector3(-52, 0, 108), Vector3(45, 0, 111),
	Vector3(-82, 0, 53), Vector3(84, 0, -65), Vector3(-38, 0, -112), Vector3(30, 0, -107)
]
const EDIFICIOS := [
	["MERCADO · 01", Vector3(-38, 0, 31), PI / 2, "ladrillo"],
	["CLÍNICA · 02", Vector3(37, 0, 42), -PI / 2, "verde"],
	["TALLER · 03", Vector3(40, 0, -52), -PI / 2, "acero"],
	["VIVIENDA · 04", Vector3(-42, 0, -49), PI / 2, "ocre"]
]
const PALETA := {
	"asfalto": ["333941", 4, "Asphalt"], "acera": ["837e70", 2, "Concrete"],
	"ladrillo": ["8d503e", 1, "Brick"], "hormigon": ["817d70", 0, "Concrete"],
	"crema": ["b4a991", 0, "Concrete"], "verde": ["497d73", 0, "Concrete"],
	"ocre": ["a4865e", 0, "Concrete"], "acero": ["293a3f", 0, "Metal"],
	"metal": ["637074", 0, "Metal"], "amarillo": ["e2a540", 0, "Metal"],
	"rojo": ["92382e", 0, "Metal"], "blanco": ["c9c9ad", 0, "Concrete"],
	"madera": ["77533b", 3, "Wood"], "mosaico": ["8a9490", 7, "Tile"],
	"sanitario": ["a5b2a5", 7, "Tile"], "portal": ["515a62", 7, "Tile"],
	"tierra": ["544c39", 0, "Dirt"],
	"hojas": ["59623c", 0, ""], "hojas2": ["818150", 0, ""],
	"cristal": ["263a43", 0, ""], "luz": ["ffcb84", 0, ""]
}

var _materiales := {}
var _lotes := {}
var _cubos := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 8394
	_preparar_materiales()
	_calles()
	_canal()
	_obras()
	_servicio()
	for i in EDIFICIOS.size():
		var datos: Array = EDIFICIOS[i]
		var casa := _sector("Casa%d" % i, datos[1])
		casa.rotation.y = datos[2]
		_edificio(casa, i, datos[0], datos[3])
	_fondo()
	_publicar_lotes()
	preparar_mapa(RONDAS, [Vector3(7, 0, 80), Vector3(-8, 0, -131)])
	for i in EDIFICIOS.size():
		var casa := get_node("Casa%d" % i) as Node3D
		dejar_equipo(EQUIPO_CASAS[i], casa.to_global(Vector3(1.7, 0.28, 4.5)), casa.rotation.y + 0.45)
	dejar_equipo("Hacha", Vector3(9, 0, 51), 0.65)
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


func _preparar_materiales() -> void:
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
			_materiales[clave] = material


func _sector(id: String, punto := Vector3.ZERO) -> Node3D:
	var sector := Node3D.new()
	sector.name = id
	sector.position = punto
	add_child(sector)
	_lotes[sector] = {}
	_cubos[sector] = {}
	return sector


func _caja(sector: Node3D, punto: Vector3, tam: Vector3, acabado: String, solido := false) -> void:
	var lote: Dictionary = _lotes[sector]
	if not lote.has(acabado):
		lote[acabado] = []
	lote[acabado].append(Transform3D(Basis.from_scale(tam), punto))
	if not solido:
		return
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
	grupos[audio].add_child(col)


func _publicar_lotes() -> void:
	for sector in _lotes:
		for acabado in _lotes[sector]:
			var piezas: Array = _lotes[sector][acabado]
			var malla := BoxMesh.new()
			malla.material = _materiales[acabado]
			var lote := MultiMesh.new()
			lote.transform_format = MultiMesh.TRANSFORM_3D
			lote.mesh = malla
			lote.instance_count = piezas.size()
			for i in piezas.size():
				lote.set_instance_transform(i, piezas[i])
			var dibujo := MultiMeshInstance3D.new()
			dibujo.name = acabado.capitalize()
			dibujo.multimesh = lote
			if acabado == "luz":
				dibujo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sector.add_child(dibujo)
	_lotes.clear()
	_cubos.clear()


func _calles() -> void:
	var calle := _sector("Avenida")
	_caja(calle, Vector3(-21, -1, 0), Vector3(238, 2, 320), "asfalto", true)
	for lado in [-1, 1]:
		_caja(calle, Vector3(19 * lado, 0.10, 0), Vector3(5, 0.20, 314), "acera", true)
		_caja(calle, Vector3(16.65 * lado, 0.15, 0), Vector3(0.37, 0.30, 310), "hormigon", true)
		_caja(calle, Vector3(14.8 * lado, 0.015, 0), Vector3(0.14, 0.02, 310), "blanco")
	for z in range(-145, 151, 11):
		_caja(calle, Vector3(0, 0.02, z), Vector3(0.21, 0.019, 4.5), "amarillo")
	for cruce in [-71, -12, 20, 91]:
		for i in 10:
			_caja(calle, Vector3(-14.4 + i * 3.2, 0.026, cruce), Vector3(1.7, 0.02, 3.4), "blanco")
	_caja(calle, Vector3(-139, 2, 0), Vector3(1.4, 4, 320), "hormigon", true)
	# Baranda alta y abierta. El jugador puede ver el agua desde el paseo.
	for lado in [-1, 1]:
		_caja(calle, Vector3(97, .30, lado * 82.5), Vector3(1.0, .60, 155), "hormigon", true)
	for z in [-159, 159]:
		_caja(calle, Vector3(-21, 2, z), Vector3(235, 4, 1.4), "hormigon", true)
	for lado in [-1, 1]:
		for z in [-125, -86, -18, 18, 69, 118]:
			var tramo := _sector("Tramo", Vector3(lado * 19.5, 0, z))
			_farola(tramo, Vector3.ZERO, -lado)
	for z in [-98, -5, 95]:
		for x in [-29, 29, 68]:
			var jardin := _sector("Jardin", Vector3(x, 0, z))
			_caja(jardin, Vector3(0, 0.42, 0), Vector3(11, 0.84, 5), "hormigon", true)
			_caja(jardin, Vector3(0, 0.86, 0), Vector3(10.35, 0.12, 4.35), "tierra")
			_arbol(jardin, Vector3(0, 0.92, 0))


func _farola(sector: Node3D, punto: Vector3, lado: int) -> void:
	_caja(sector, punto + Vector3(0, 0.6, 0), Vector3(0.75, 1.2, 0.75), "hormigon", true)
	_caja(sector, punto + Vector3(0, 7, 0), Vector3(0.24, 13.4, 0.24), "acero")
	_caja(sector, punto + Vector3(lado * 1.25, 13.65, 0), Vector3(2.7, 0.25, 0.24), "acero")
	_caja(sector, punto + Vector3(lado * 2.5, 13.45, 0), Vector3(1.15, 0.18, .62), "luz")


func _arbol(sector: Node3D, punto: Vector3) -> void:
	_caja(sector, punto + Vector3(0, 3.8, 0), Vector3(.82, 7.6, .85), "madera")
	for i in 15:
		var alto := _rng.randf_range(6.1, 10.6)
		var centro := Vector3(_rng.randf_range(-3.2, 3.2), alto, _rng.randf_range(-2.9, 2.9))
		var ancho := _rng.randf_range(1.6, 3.3)
		_caja(sector, punto + centro, Vector3(ancho, 2.0, ancho), "hojas2" if i % 3 == 0 else "hojas")


func _canal() -> void:
	var cauce := _sector("Canal")
	var agua := AGUA.new()
	agua.name = "Agua"
	agua.position = Vector3(114, -3.22, 0)
	cauce.add_child(agua)
	_caja(cauce, Vector3(98, -3.61, 0), Vector3(2, 7.2, 325), "hormigon", true)
	_caja(cauce, Vector3(132, -2, 0), Vector3(4, 9, 370), "ladrillo")
	_caja(cauce, Vector3(114, -5.15, 0), Vector3(34, 1, 320), "hormigon", true)
	_caja(cauce, Vector3(131.5, -1.2, 0), Vector3(2, 6.9, 320), "hormigon", true)
	for z in [-158.7, 158.7]:
		_caja(cauce, Vector3(114, -0.5, z), Vector3(35, 9, 1), "hormigon", true)
	for z in range(-154, 154, 6):
		if abs(z) > 5:
			_caja(cauce, Vector3(96.8, 2.0, z), Vector3(.38, 3.3, .38), "acero")
	for tramo in [-1, 1]:
		for y in [1.03, 2.17, 3.5]:
			_caja(cauce, Vector3(96.8, y, tramo * 82.6), Vector3(.23, .17, 155), "metal", true)
	for z in [-105, 0, 103]:
		_caja(cauce, Vector3(112.9, -1.25, z), Vector3(34, 2.5, 10), "hormigon", z == 0)
		for dz in [-4.8, 4.8]:
			if z == 0:
				_caja(cauce, Vector3(99, 1.25, dz), Vector3(6.2, 2.5, .55), "ladrillo", true)
				_caja(cauce, Vector3(118.75, 1.25, dz), Vector3(22.3, 2.5, .55), "ladrillo", true)
			else:
				_caja(cauce, Vector3(112.9, 1.25, z + dz), Vector3(34, 2.5, .55), "ladrillo")
	# Escaleras del embarcadero bajo el puente para salir del lecho.
	for lado in [-1, 1]:
		for escalon in 8:
			var alto := (escalon + 1) * .575
			_caja(cauce, Vector3(105, -4.6 + alto * .5, lado * (19.5 - escalon * 2.0)),
				Vector3(5, alto, 2.02), "hormigon", true)
	_caja(cauce, Vector3(124.2, -.45, 0), Vector3(11.5, .9, 22), "acera", true)
	for z in [-10.8, 10.8]:
		_caja(cauce, Vector3(124.2, 1.15, z), Vector3(11.5, 2.3, .48), "ladrillo", true)
	for z in range(-144, 150, 23):
		var orilla := _sector("Paseo", Vector3(86, 0, z))
		_caja(orilla, Vector3(3.2, 0.10, 0), Vector3(12.8, 0.20, 23), "acera", true)
		if posmod(z, 2) == 0:
			_caja(orilla, Vector3(1, 1.0, 0), Vector3(1.4, 0.24, 4.3), "madera", true)
			for dz in [-1.65, 1.65]:
				_caja(orilla, Vector3(1, 0.48, dz), Vector3(1.05, 0.88, 0.38), "metal")


func _obras() -> void:
	var obra := _sector("Obras")
	for z in [57, 39]:
		var alto := 3.1 if z == 57 else 3.6
		_caja(obra, Vector3(-10, alto / 2, z), Vector3(9, alto, 1.4), "hormigon", true)
		for x in [-13, -10, -7]:
			_caja(obra, Vector3(x, alto - 0.65, z + 0.71), Vector3(1.5, 0.5, 0.04), "amarillo")
	_caja(obra, Vector3(10, 4, 34), Vector3(9, 8, 16), "verde", true)
	for i in 12:
		for x in [5.46, 14.54]:
			_caja(obra, Vector3(x, 4, 26.7 + i * 1.3), Vector3(0.18, 7.7, 0.26), "acero")
	_caja(obra, Vector3(12, 1.4, 47), Vector3(4, 2.8, 4), "madera", true)
	for x in [10.6, 13.4]:
		_caja(obra, Vector3(x, 1.4, 47), Vector3(0.15, 2.83, 4.04), "metal")


func _servicio() -> void:
	# Islas de cobertura junto a las aceras. El carril central queda libre para la moto.
	for zona in [Vector3(-13, 0, 86), Vector3(11, 0, -20), Vector3(-11, 0, -80)]:
		var parada := _sector("Parada", zona)
		_caja(parada, Vector3(0, .14, 0), Vector3(5.6, .28, 9.4), "acera", true)
		_caja(parada, Vector3(0, 6.7, 0), Vector3(5.1, .33, 8.9), "acero", true)
		for z in [-4.1, 4.1]:
			for x in [-2.15, 2.15]:
				_caja(parada, Vector3(x, 3.4, z), Vector3(.23, 6.28, .23), "acero", true)
		_caja(parada, Vector3(2.12, 1.54, 0), Vector3(.52, 2.6, 8.2), "verde", true)
		_caja(parada, Vector3(1.19, 1.5, 0), Vector3(1.95, .26, 6.3), "madera", true)
		_caja(parada, Vector3(-1.95, 6.42, 0), Vector3(.25, .12, 7.2), "luz")
		var placa := Vector3(0, 5.14, 4.2)
		_rotulo(parada, "CANAL", placa, .018)


func _edificio(casa: Node3D, tipo: int, titulo: String, acabado: String) -> void:
	# Vestíbulo ancho y salida de servicio. El hueco de la mampara conecta
	# ambos ambientes incluso con el radio de navegación del zombi.
	var altura: float = [10.5, 10.0, 15.5, 9.6][tipo]
	var piso: String = ["mosaico", "sanitario", "hormigon", "madera"][tipo]
	_caja(casa, Vector3(0, 0.11, 0), Vector3(32, 0.22, 24), piso, true)
	for z in [-13.2, 13.2]:
		_caja(casa, Vector3(0, .115, z), Vector3(13, .23, 2.6), "portal", true)
	for z in [-9, -4, 1, 6, 11]:
		_caja(casa, Vector3(0, altura - .45, z), Vector3(31, .48, .62), "metal")
	for x in [-15.08, 15.08]:
		_caja(casa, Vector3(x, .53, 0), Vector3(.25, .64, 23.5), "acero")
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
	_caja(casa, Vector3(0, altura + .34, 0), Vector3(33, .68, 25), "acero", true)
	for z in [-12.2, 12.2]:
		_caja(casa, Vector3(0, altura + 1.01, z), Vector3(33, .68, .5), "crema", true)
	for x in [-16.25, 16.25]:
		_caja(casa, Vector3(x, altura + 1.01, 0), Vector3(.5, .68, 25), "crema", true)
	_rotulo(casa, titulo, Vector3(0, 8.45, 12.10), 0.028)
	_caja(casa, Vector3(0, 7.51, 13), Vector3(14, .52, 3.6), "acero")
	_caja(casa, Vector3(0, 7.2, 13.7), Vector3(6, .12, .30), "luz")
	for x in [-14.4, 14.4]:
		_caja(casa, Vector3(x, 4.1, 12.12), Vector3(.35, 7.96, .29), "acero")
	for i in 6:
		var x := i * 2.21 - 5.53
		var marquesina := ["verde", "blanco", "amarillo", "rojo"][tipo] as String
		_caja(casa, Vector3(x, 7.6, 14.79), Vector3(2.13, .63, .22), marquesina if i % 2 == 0 else "acero")
	for x in [-12.1, 12.1]:
		_caja(casa, Vector3(x, altura + .78, -5.1), Vector3(3.5, .87, 4.25), "metal")
		for rejilla in 5:
			_caja(casa, Vector3(x, altura + .91, -2.94), Vector3(2.84, .075, .11), "acero")

	for x in [-10, 10]:
		var ancho := 8.0 if tipo == 2 and x < 0 else 11.2
		var centro := -8.45 if ancho < 10 else float(x)
		_caja(casa, Vector3(centro, 4.2, -1.8), Vector3(ancho, 8.1, .55), "crema", true)
		_caja(casa, Vector3(centro, .43, -1.45), Vector3(ancho, .45, .17), "madera")
	_interior(casa, tipo)
	_atrezzo(casa, tipo)
	_lampara(casa, Vector3(0, altura - 1.0, 5), Color("ffcd9a"), true)
	_lampara(casa, Vector3(0, altura - 1.0, -7), Color("bdd8ec"))


func _ventanal(casa: Node3D, x: float, z: float, altura: float, acabado: String) -> void:
	_caja(casa, Vector3(x, 1.3, z), Vector3(12, 2.6, .7), acabado, true)
	_caja(casa, Vector3(x, (altura + 6.5) / 2, z), Vector3(12, altura - 6.5, .7), acabado, true)
	for lado in [-1, 1]:
		_caja(casa, Vector3(x + lado * 4.48, 4.55, z), Vector3(3.04, 3.9, .7), acabado, true)
		_caja(casa, Vector3(x + lado * 2.93, 4.55, z), Vector3(.15, 3.9, .7), "acero")
	for y in [2.66, 4.58, 6.44]:
		_caja(casa, Vector3(x, y, z), Vector3(5.93, .16, .73), "acero", y == 4.58)
	for dx in [-0.98, .98]:
		_caja(casa, Vector3(x + dx, 4.55, z), Vector3(.12, 3.90, .75), "acero", true)
	_caja(casa, Vector3(x, 2.54, z), Vector3(6.15, .15, .96), "crema")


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
			_rotulo(casa, "ALMACÉN", Vector3(-9, 5.5, -1.47), .020)
		1:
			_mostrador(casa, Vector3(9, 0, 4), "blanco")
			_estante(casa, Vector3(-11, 0, 5), "blanco")
			for x in [-9.5, 9.5]:
				_caja(casa, Vector3(x, 1.2, -6.6), Vector3(4.5, 2, 6), "metal", true)
				_caja(casa, Vector3(x, 2.36, -6.6), Vector3(4.6, .32, 6.1), "verde")
				_caja(casa, Vector3(x, 2.6, -8.6), Vector3(2.7, .20, 1.2), "blanco")
			_rotulo(casa, "RECEPCIÓN", Vector3(9, 5.5, -1.47), .020)
		2:
			_mostrador(casa, Vector3(10, 0, 6), "metal")
			_estante(casa, Vector3(10, 0, -8), "rojo")
			_altillo(casa)
			_rotulo(casa, "REPUESTOS", Vector3(9, 5.5, -1.47), .020)
		3:
			_caja(casa, Vector3(-10, 1.1, 5), Vector3(7.5, 1.9, 3.4), "verde", true)
			_caja(casa, Vector3(-10, 2.4, 3.6), Vector3(7.5, 2.6, .60), "verde")
			_caja(casa, Vector3(-9, .29, 8.2), Vector3(8.0, .12, 2.8), "ocre")
			_mostrador(casa, Vector3(10, 0, 5), "madera")
			_caja(casa, Vector3(-10, 1.2, -7.7), Vector3(7.4, 2, 5.8), "madera", true)
			_caja(casa, Vector3(-10, 2.37, -7.7), Vector3(7.2, .34, 5.65), "blanco")
			_estante(casa, Vector3(10, 0, -7), "madera")
			_caja(casa, Vector3(6.8, 3.9, -8.4), Vector3(.42, 7.4, 6.2), "crema", true)
			_rotulo(casa, "PISO 04", Vector3(9, 5.5, -1.47), .020)


func _altillo(casa: Node3D) -> void:
	# Escalera junto al muro y plataforma de inspección, con paso inferior.
	for i in 9:
		var alto := .79 * (i + 1)
		_caja(casa, Vector3(-12.9, .22 + alto * .5, 9.7 - i * 1.45),
			Vector3(4.5, alto, 1.46), "metal", true)
	_caja(casa, Vector3(-11, 7.04, -6.85), Vector3(8.3, .75, 8.7), "metal", true)
	for z in [-10.85, -3.77]:
		_caja(casa, Vector3(-7, 8.45, z), Vector3(.27, 2.0, .27), "amarillo")
	_caja(casa, Vector3(-7, 9.4, -7.3), Vector3(.24, .20, 7.4), "amarillo", true)
	_caja(casa, Vector3(-7, 8.42, -7.3), Vector3(.18, .15, 7.4), "acero", true)
	_caja(casa, Vector3(-13.95, 7.9, -9.55), Vector3(1.6, .95, 2.2), "rojo", true)
	_lampara(casa, Vector3(-11.1, 13.3, -7.4), Color("ffd6a9"))


func _mostrador(casa: Node3D, pos: Vector3, acabado: String) -> void:
	_caja(casa, pos + Vector3(0, 1.45, 0), Vector3(7.2, 2.45, 2.1), acabado, true)
	_caja(casa, pos + Vector3(0, 2.78, 0), Vector3(7.5, .29, 2.4), "acero", true)
	for x in [-2.35, 0, 2.35]:
		_caja(casa, pos + Vector3(x, 1.88, 1.08), Vector3(1.16, .13, .14), "metal")


func _estante(casa: Node3D, pos: Vector3, acabado: String) -> void:
	_caja(casa, pos + Vector3(0, 2.35, 0), Vector3(5.8, 4.4, 2.15), acabado, true)
	for y in [0.8, 1.94, 3.08, 4.54]:
		_caja(casa, pos + Vector3(0, y, 0.32), Vector3(6.0, .15, 1.8), "acero")
		for x in [-2.35, -1.25, 0.25, 1.9]:
			var alto := _rng.randf_range(.28, .85)
			_caja(casa, pos + Vector3(x, y+.08+alto/2, 1.21), Vector3(.70, alto, .46), ["ocre", "rojo", "blanco", "metal"][_rng.randi_range(0, 3)])


func _lampara(casa: Node3D, pos: Vector3, color: Color, sombra := false) -> void:
	_caja(casa, pos, Vector3(5.4, .26, .48), "luz")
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
	etiqueta.position = pos
	sector.add_child(etiqueta)


func _fondo() -> void:
	for lado in [-1, 1]:
		for i in 6:
			var x := -100.0 if lado < 0 else 72.0
			var z := -130.0 + i * 52.0
			var torre := _sector("Manzana", Vector3(x, 0, z))
			var altura := _rng.randf_range(13, 29)
			var acabado: String = ["ocre", "ladrillo", "hormigon"][i % 3]
			var ancho := 19 if lado > 0 else 28
			_caja(torre, Vector3(0, altura / 2, 0), Vector3(ancho, altura, 22), acabado, true)
			_caja(torre, Vector3(0, altura + .44, 0), Vector3(ancho + 1, .88, 23), "acero")
			var fachada: float = -lado * (ancho * .5 + .07)
			for nivel in range(3, int(altura) - 2, 5):
				for ventana in range(-8, 9, 4):
					_caja(torre, Vector3(fachada, nivel, ventana), Vector3(.15, 2.9, 2.7), "cristal")
					_caja(torre, Vector3(fachada - lado*.13, nivel-1.55, ventana), Vector3(.47, .20, 3.0), "crema")
					_caja(torre, Vector3(fachada - lado*.13, nivel, ventana), Vector3(.18, 2.88, .12), "metal")
	for i in 14:
		var z := i * 25.5 - 167
		var edificio := _sector("SiluetaCanal", Vector3(148 + _rng.randf_range(0, 22), 0, z))
		var altura := _rng.randf_range(11.5, 42.0)
		_caja(edificio, Vector3(0, altura/2, 0), Vector3(23, altura, 18), ["crema", "metal", "ladrillo"][i % 3])
		for y in range(4, int(altura), 5):
			_caja(edificio, Vector3(-11.56, y, 0), Vector3(.13, 1.22, 14.0), "cristal")
