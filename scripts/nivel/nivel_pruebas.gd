@tool
extends Node3D
## Nivel de pruebas de movimiento. Se construye solo (en el editor y al jugar).
## Bloques de 0.2 a 2 m, rampas de 15/30/50 grados, escalera de 18 cm,
## tuneles de 1.4 m y 0.8 m, pared para probar la camara y postes cada 10 m.

const GRIS := Color(0.55, 0.56, 0.58)
const GRIS_OSCURO := Color(0.32, 0.33, 0.35)
const NARANJA := Color(0.9, 0.45, 0.15)
const AZUL := Color(0.25, 0.45, 0.8)
const VERDE := Color(0.3, 0.6, 0.3)
## Las medidas de este archivo están en metros; el juego usa studs (como en Roblox): 1 m = 3.2258 studs
const M := 1.0 / 0.31

@export var reconstruir := false:
	set(v):
		if v:
			_construir()

var _mats := {}


func _ready() -> void:
	if get_node_or_null("Geometria") == null:
		_construir()
	if not Engine.is_editor_hint():
		_llenar_piscina()
	if not Engine.is_editor_hint() and not has_meta("sin_maniquies"):
		_crear_maniquies()
		_crear_zombis()
	if not Engine.is_editor_hint() and not has_meta("sin_motos"):
		_crear_motos()
	if not Engine.is_editor_hint():
		# El jugador aplica opciones antes de que exista el sol del nivel.
		Opciones.aplicar_calidad(get_tree())


## motos (v0.4, scripts/vehiculos/moto.gd): una junto al inicio (mirando a -X, hacia campo abierto) y dos
## en la zona de motos
func _crear_motos() -> void:
	var cont := Node3D.new()
	cont.name = "Motos"
	add_child(cont)
	for d in [[Vector3(-8, 0, -4), 90.0], [Vector3(4, 0, -30), 0.0], [Vector3(8, 0, -30), 0.0]]:
		var m := Moto.new()
		m.name = "Moto_%d" % cont.get_child_count()
		m.position = d[0] * M
		m.rotation_degrees = Vector3(0, d[1], 0)
		cont.add_child(m)


## zombis de prueba (solo al jugar; ver docs/RUIDO_Y_ZOMBIS.md). El director hornea la navegación
## siempre; los zombis por defecto se omiten con la meta "sin_zombis" (lo usan las pruebas automáticas).
func _crear_zombis() -> void:
	var dz := DirectorZombis.new()
	dz.name = "Zombis"
	add_child(dz)
	dz.preparar(get_node("Geometria"))
	if has_meta("sin_zombis"):
		return
	# [pies en metros, giro]: tras la pared alta (probar que las paredes tapan el ruido), junto a la
	# cornisa, en una esquina y más allá de la zona de tiro (disparar ahí los atrae)
	for d in [[Vector3(2, 0, 26), 180.0], [Vector3(-30, 0, -14), 90.0], [Vector3(-15, 0, 32), 0.0],
			[Vector3(58, 0, 8), 90.0]]:
		dz.crear_zombi(d[0] * M, d[1])


## muñecos de prueba para el combate (solo al jugar)
func _crear_maniquies() -> void:
	var cont := Node3D.new()
	cont.name = "Maniquies"
	add_child(cont)
	# [posición en metros, giro]: a 7, 13 y 21 m de la barrera, y uno cerca para golpear
	for d in [[Vector3(32, 0, 0), 90.0], [Vector3(38, 0, 3), 90.0], [Vector3(46, 0, -3), 90.0],
			[Vector3(29, 0, 6), 90.0], [Vector3(8, 0, -3), 180.0]]:
		var m := Maniqui.new()
		m.name = "Maniqui_%d" % cont.get_child_count()
		m.position = d[0] * M
		m.rotation_degrees = Vector3(0, d[1], 0)
		cont.add_child(m)


func _construir() -> void:
	var viejo := get_node_or_null("Geometria")
	if viejo:
		remove_child(viejo)
		viejo.free()
	var g := Node3D.new()
	g.name = "Geometria"
	add_child(g)

	# Suelo 200 x 200 m con cuadricula de 1 m
	_caja(g, "Suelo", Vector3(0, -0.5, 0), Vector3(200, 1, 200), _mat_cuadricula())

	_piscina_pruebas(g)

	# Bloques de distintas alturas (subir, saltar, vault)
	var alturas := [0.2, 0.4, 0.6, 0.9, 1.2, 1.5, 2.0]
	for i in alturas.size():
		var h: float = alturas[i]
		_caja(g, "Bloque_%dcm" % int(h * 100), Vector3(-12 + i * 3.0, h * 0.5, -10), Vector3(2, h, 2), _mat(NARANJA), true, "Plastic")

	# Rampas de 15, 30 y 50 grados
	var angulos := [15.0, 30.0, 50.0]
	for i in angulos.size():
		_rampa(g, angulos[i], Vector3(10 + i * 6.0, 0, -12))

	# Escalera: 12 escalones de 18 cm x 30 cm
	for i in 12:
		var alto := 0.18 * (i + 1)
		_caja(g, "Escalon_%d" % i, Vector3(-20, alto * 0.5, 4 + i * 0.3), Vector3(3, alto, 0.3), _mat(GRIS))
	_caja(g, "Descanso", Vector3(-20, 1.08, 9.1), Vector3(3, 2.16, 3), _mat(GRIS))

	# Tuneles: 1.4 m (agachado) y 0.8 m (tumbado)
	_tunel(g, "Tunel_1_4m", Vector3(4, 0, 10), 1.4)
	_tunel(g, "Tunel_0_8m", Vector3(12, 0, 10), 0.8)

	# Pared alta para probar la colision de la camara
	_caja(g, "Pared", Vector3(0, 2, 20), Vector3(16, 4, 0.4), _mat(GRIS_OSCURO))

	# Postes cada 10 m para medir distancias
	for x in range(-50, 51, 10):
		for z in [-40, 40]:
			_caja(g, "Poste_%d_%d" % [x, z], Vector3(x, 1.5, z), Vector3(0.2, 3, 0.2), _mat(AZUL), false)

	# Mesa y muro bajo para apoyar el arma (80 cm y 1.1 m)
	_caja(g, "Mesa_80cm", Vector3(-6, 0.4, 14), Vector3(2.5, 0.8, 1), _mat(VERDE), true, "Wood")
	_caja(g, "Muro_110cm", Vector3(-2, 0.55, 14), Vector3(2.5, 1.1, 0.3), _mat(VERDE))
	# muro alto (1.3 m): para apoyar el arma de pie
	_caja(g, "Muro_130cm", Vector3(2, 0.65, 14), Vector3(2.5, 1.3, 0.3), _mat(VERDE))

	# Muro para colgarse de la cornisa (2.5 m, en L: esquinas exteriores e interior)
	_caja(g, "Cornisa_A", Vector3(-35, 1.25, -25), Vector3(10, 2.5, 2), _mat(Color(0.6, 0.5, 0.42)))
	_caja(g, "Cornisa_B", Vector3(-39, 1.25, -20), Vector3(2, 2.5, 8), _mat(Color(0.6, 0.5, 0.42)))

	# Zona de tiro: barrera para apoyar el arma (1 m) mirando a los muñecos
	_caja(g, "Barrera_tiro", Vector3(26, 0.5, 0), Vector3(0.3, 1.0, 3.0), _mat(GRIS), true, "Metal")
	_caja(g, "Linea_tiro", Vector3(25, 0.005, 0), Vector3(0.1, 0.01, 12), _mat(Color(0.85, 0.75, 0.2)), false)

	# Panel de vidrio para comparar el impacto con la barrera de metal de la zona de tiro.
	var vidrio := _mat(Color(0.58, 0.79, 0.86, 0.35))
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidrio.roughness = 0.16
	_caja(g, "PanelVidrio", Vector3(35.0, 1.1, 5.0), Vector3(0.08, 2.2, 2.0), vidrio, true, "Glass")

	# Zona de motos (v0.4): dos rampas de salto (12° y 20°) y un muro para probar los choques
	_rampa_salto(g, 12.0, 6.0, Vector3(5, 0, -48))
	_rampa_salto(g, 20.0, 5.0, Vector3(15, 0, -48))
	_caja(g, "Muro_choque", Vector3(30, 1.5, -62), Vector3(14, 3, 0.5), _mat(GRIS_OSCURO))

	# Luz y ambiente
	var sol := DirectionalLight3D.new()
	sol.name = "Sol"
	sol.rotation_degrees = Vector3(-43, -39, 0)
	sol.shadow_enabled = true
	sol.light_energy = 1.08
	sol.light_color = Color("ffe9d8")
	sol.light_angular_distance = 0.8
	sol.directional_shadow_blend_splits = true
	g.add_child(sol)

	var we := WorldEnvironment.new()
	we.name = "Ambiente"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = preload("res://escenas/cielo_exterior.tres")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.54
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.2
	env.ssao_detail = 0.6
	env.glow_intensity = 0.3
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color("a5b2bf")
	env.fog_density = 0.0015
	env.volumetric_fog_density = 0.00145
	sol.light_volumetric_fog_energy = 1.25
	env.fog_sky_affect = 0.25
	# Gris suave en la imagen 3D: ambiente apagado sin teñir el HUD.
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.78
	env.adjustment_brightness = 0.98
	env.adjustment_contrast = 1.03
	we.environment = env
	g.add_child(we)


const AGUA_PRUEBAS := preload("res://scripts/nivel/agua_canal.gd")
const CENTRO_PISCINA := Vector3(-13.0, 0.54, 8.5)
const TAM_PISCINA := Vector2(6.8, 8.4)


func _piscina_pruebas(geometria: Node3D) -> void:
	var zona := Node3D.new()
	zona.name = "PiscinaPruebas"
	zona.position = Vector3(CENTRO_PISCINA.x, 0.0, CENTRO_PISCINA.z) * M
	geometria.add_child(zona)
	var muro := _mat(Color("#454f52"))
	var lecho := _mat(Color("#789192"))
	var borde := _mat(Color("#dc9e54"))
	_caja(zona, "Lecho", Vector3(0, 0.045, 0), Vector3(6.8, 0.09, 8.4), lecho)
	for x in [-3.53, 3.53]:
		_caja(zona, "BordeLateral", Vector3(x, 0.30, 0), Vector3(0.26, 0.60, 8.4), muro)
		_caja(zona, "LineaLateral", Vector3(x, 0.606, 0), Vector3(0.22, 0.012, 8.4), borde, false)
	for z in [-4.33, 4.33]:
		_caja(zona, "BordeFinal", Vector3(0, 0.30, z), Vector3(7.32, 0.60, 0.26), muro)
		_caja(zona, "LineaFinal", Vector3(0, 0.606, z), Vector3(7.25, 0.012, 0.22), borde, false)
	# Entrada escalonada hacia la zona de poca profundidad y salida por el mismo lado.
	for i in 3:
		var altura := 0.20 * (3 - i)
		_caja(zona, "Acceso_%d" % i, Vector3(3.87 + 0.44 * i, altura * 0.5, -1.85),
			Vector3(0.44, altura, 2.4), muro)
		var interior := 0.44 - i * 0.16
		_caja(zona, "Vadeo_%d" % i, Vector3(3.11 - 0.58 * i, interior * 0.5, -1.85),
			Vector3(0.58, interior, 2.4), lecho)
	_caja(zona, "PlataformaSalto", Vector3(-2.25, 0.41, -3.5), Vector3(1.9, 0.82, 1.05), muro)
	_caja(zona, "BordeSalto", Vector3(-2.25, 0.826, -3.04), Vector3(1.9, 0.01, 0.11), borde, false)
	for i in 6:
		_caja(zona, "MarcaFondo_%d" % i, Vector3(-3.02, 0.091, -3.35 + i * 1.32),
			Vector3(0.28, 0.002, 0.035), _mat(Color("#60797d")), false)
	var cartel := Label3D.new()
	cartel.name = "CartelAgua"
	cartel.text = "PRUEBAS DE AGUA"
	cartel.position = Vector3(4.1, 1.18, -3.5) * M
	cartel.font = preload("res://assets/fuentes/OpenSans-CondBold.ttf")
	cartel.font_size = 40
	cartel.pixel_size = 0.013
	cartel.outline_size = 5
	cartel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	zona.add_child(cartel)


func _llenar_piscina() -> void:
	var zona := get_node("Geometria").get_node_or_null("PiscinaPruebas")
	if zona == null:
		return
	var agua := AGUA_PRUEBAS.new()
	agua.name = "Agua"
	agua.ancho_agua = TAM_PISCINA.x * M
	agua.largo_agua = TAM_PISCINA.y * M
	agua.corriente_agua = Vector2.ZERO
	agua.amplitud_agua = 0.27
	agua.position.y = CENTRO_PISCINA.y * M
	zona.add_child(agua)
	# Dos masas en el borde opuesto a la escalera para probar impactos y flotación.
	for metal in [false, true]:
		var caja := ObjetoDinamico.caja(Vector3(0.68, 0.64, 0.68), _mat(GRIS_OSCURO if metal else NARANJA),
			2.1 if metal else 0.55, "Metal" if metal else "Wood", 0.30 if metal else 1.62)
		caja.name = "CajaMetal" if metal else "CajaMadera"
		caja.position = Vector3(-3.53 * M, 0.60 * M + 0.33, (1.0 if metal else -1.0) * M)
		zona.add_child(caja)


func _caja(padre: Node, nombre: String, pos: Vector3, tam: Vector3, mat: Material, con_colision := true, superficie_audio := "") -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = nombre
	cuerpo.position = pos * M
	tam = tam * M
	padre.add_child(cuerpo)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = mat
	cuerpo.add_child(mi)
	if con_colision:
		if not superficie_audio.is_empty():
			cuerpo.set_meta("superficie_audio", superficie_audio)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = tam
		cs.shape = sh
		cuerpo.add_child(cs)
	return cuerpo


func _rampa(padre: Node, grados: float, base: Vector3) -> void:
	var largo := 6.0
	var a := deg_to_rad(grados)
	var alto := sin(a) * largo
	var cuerpo := _caja(padre, "Rampa_%d" % int(grados), Vector3.ZERO, Vector3(3, 0.3, largo), _mat(GRIS))
	cuerpo.rotation.x = a
	cuerpo.position = (base + Vector3(0, alto * 0.5 - 0.1, -cos(a) * largo * 0.5)) * M
	# Plataforma arriba
	_caja(padre, "Plataforma_%d" % int(grados), base + Vector3(0, alto * 0.5, -cos(a) * largo - 1.5), Vector3(3, alto, 3), _mat(GRIS))


## rampa para saltar con la moto (sube hacia -Z, sin plataforma arriba)
func _rampa_salto(padre: Node, grados: float, largo: float, base: Vector3) -> void:
	var a := deg_to_rad(grados)
	var alto := sin(a) * largo
	var cuerpo := _caja(padre, "RampaSalto_%d" % int(grados), Vector3.ZERO, Vector3(3.5, 0.3, largo), _mat(Color(0.75, 0.6, 0.3)))
	cuerpo.rotation.x = a
	cuerpo.position = (base + Vector3(0, alto * 0.5 - 0.1, -cos(a) * largo * 0.5)) * M
	# el hueco de debajo, cerrado (para que no se meta nada debajo de la rampa)
	var relleno := _caja(padre, "RampaSaltoBase_%d" % int(grados), base + Vector3(0, alto * 0.25, -cos(a) * largo * 0.8), Vector3(3.3, alto * 0.5, cos(a) * largo * 0.4), _mat(Color(0.5, 0.4, 0.25)))
	relleno.name = "RampaSaltoBase_%d" % int(grados)


func _tunel(padre: Node, nombre: String, pos: Vector3, alto_libre: float) -> void:
	var largo := 6.0
	var ancho := 2.0
	var grosor := 0.3
	var t := Node3D.new()
	t.name = nombre
	t.position = pos * M
	padre.add_child(t)
	_caja(t, "Techo", Vector3(0, alto_libre + grosor * 0.5, 0), Vector3(ancho + grosor * 2, grosor, largo), _mat(GRIS_OSCURO))
	_caja(t, "ParedIzq", Vector3(-(ancho + grosor) * 0.5, alto_libre * 0.5, 0), Vector3(grosor, alto_libre, largo), _mat(GRIS_OSCURO))
	_caja(t, "ParedDer", Vector3((ancho + grosor) * 0.5, alto_libre * 0.5, 0), Vector3(grosor, alto_libre, largo), _mat(GRIS_OSCURO))


func _mat(c: Color) -> StandardMaterial3D:
	if _mats.has(c):
		return _mats[c]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	_mats[c] = m
	return m


func _mat_cuadricula() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/nivel/superficie_barrio.gdshader")
	mat.set_shader_parameter("color_base", Color("606660"))
	mat.set_shader_parameter("acabado", 5)
	mat.set_shader_parameter("usar_pbr", true)
	mat.set_shader_parameter("mapa_pbr", preload("res://assets/pbr/hormigon.png"))
	return mat
