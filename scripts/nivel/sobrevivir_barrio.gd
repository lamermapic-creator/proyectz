class_name SobrevivirBarrio
extends Node
## Partida con objetivo en el Barrio del Canal: recoger tres suministros y salir por el norte.
## Solo se crea si ModoBarrio.sobrevivir. El mapa libre no instancia este nodo.

const TOTAL := 3
const SALIDA := Vector3(0.0, 0.0, -475.0)
const SALIDA_ALCANCE := 5.5
const VisualHUD := preload("res://scripts/ui/hud_visual.gd")
const ESPERA_RESUMEN := 4.0
## Casas distintas, en la trastienda, para obligar a cruzar el barrio.
const PUNTOS := [
	{"casa": 0, "local": Vector3(4.2, 0.32, -6.6)},
	{"casa": 2, "local": Vector3(1.6, 0.32, -6.4)},
	{"casa": 3, "local": Vector3(-1.4, 0.32, -6.8)},
]

var barrio: Node3D
var jugador: Jugador
var recogidos := 0
var eliminados := 0
var tiempo := 0.0
var ganado := false
var _terminado := false
var _muerte_vista := -1.0
var _items: Array = []
var _capa: CanvasLayer
var _panel: PanelContainer
var _objetivo: Label
var _contador: Label
var _marcador_mundo: Node3D
var _marcador_ui: Control
var _resumen: Control
var _resumen_titulo: Label
var _resumen_cuerpo: Label
var _resumen_nodo: ResumenPartida


func iniciar(mapa: Node3D) -> void:
	barrio = mapa
	jugador = mapa.get_node("Jugador") as Jugador
	_crear_suministros()
	_crear_salida()
	_crear_hud()
	_crear_marcador()
	_contar_zombis()
	_actualizar_objetivo()


func objetivo_actual() -> Vector3:
	if recogidos >= TOTAL:
		return SALIDA
	var mejor := Vector3.ZERO
	var dist := INF
	var pies := _pies()
	for item in _items:
		if item.cogido:
			continue
		var p: Vector3 = (item.nodo as Node3D).global_position
		var d := pies.distance_squared_to(p)
		if d < dist:
			dist = d
			mejor = p
	return mejor


func texto_objetivo() -> String:
	return _objetivo.text if _objetivo else ""


func texto_contador() -> String:
	return _contador.text if _contador else ""


func resumen_visible() -> bool:
	return _resumen != null and _resumen.visible


func _pies() -> Vector3:
	return jugador.global_position - Vector3.UP * jugador.center_cur


func _crear_suministros() -> void:
	for i in PUNTOS.size():
		var punto: Dictionary = PUNTOS[i]
		var casa := barrio.get_node("Casa%d" % int(punto.casa)) as Node3D
		var pos: Vector3 = casa.to_global(punto.local)
		var nodo := ObjetoDinamico.crear(_caja_suministro(), 4.6, "Wood", 1.22)
		nodo.name = "Suministro%d" % i
		nodo.transform = casa.transform * Transform3D(Basis.IDENTITY, punto.local + Vector3.UP * nodo.semiejes.y)
		barrio.add_child(nodo)
		nodo.add_collision_exception_with(jugador)
		var et := Label3D.new()
		et.text = "F · Suministro"
		jugador.arsenal._estilo_aviso_recogida(et)
		barrio.add_child(et)
		et.global_position = pos + Vector3(0, 0.62, 0)
		var item := {"nodo": nodo, "etiqueta": et, "cogido": false, "inicio": nodo.transform}
		_items.append(item)
		jugador.arsenal.registrar_recogible(item, _recoger)


func _caja_suministro() -> Node3D:
	var raiz := Node3D.new()
	var cuerpo := MeshInstance3D.new()
	var malla := BoxMesh.new()
	malla.size = Vector3(1.15, 0.72, 0.85)
	cuerpo.mesh = malla
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6d5336")
	mat.roughness = 0.82
	cuerpo.material_override = mat
	cuerpo.position = Vector3(0, 0.36, 0)
	raiz.add_child(cuerpo)
	var tapa := MeshInstance3D.new()
	var malla_t := BoxMesh.new()
	malla_t.size = Vector3(1.22, 0.12, 0.92)
	tapa.mesh = malla_t
	var mat_t := StandardMaterial3D.new()
	mat_t.albedo_color = Color("8a6a42")
	mat_t.roughness = 0.75
	tapa.material_override = mat_t
	tapa.position = Vector3(0, 0.76, 0)
	raiz.add_child(tapa)
	var cruz_v := MeshInstance3D.new()
	var mv := BoxMesh.new()
	mv.size = Vector3(0.18, 0.42, 0.04)
	cruz_v.mesh = mv
	var cruz_h := MeshInstance3D.new()
	var mh := BoxMesh.new()
	mh.size = Vector3(0.42, 0.18, 0.04)
	cruz_h.mesh = mh
	var mat_c := StandardMaterial3D.new()
	mat_c.albedo_color = Color("d9d2c0")
	cruz_v.material_override = mat_c
	cruz_h.material_override = mat_c
	cruz_v.position = Vector3(0, 0.40, 0.45)
	cruz_h.position = Vector3(0, 0.40, 0.45)
	raiz.add_child(cruz_v)
	raiz.add_child(cruz_h)
	return raiz


func _crear_salida() -> void:
	var marca := Node3D.new()
	marca.name = "SalidaNorte"
	barrio.add_child(marca)
	marca.global_position = SALIDA
	var poste := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(6.4, 0.28, 0.28)
	poste.mesh = caja
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d6a84e")
	mat.emission_enabled = true
	mat.emission = Color("d6a84e")
	mat.emission_energy_multiplier = 0.35
	poste.material_override = mat
	poste.position = Vector3(0, 3.4, 0)
	marca.add_child(poste)
	for x in [-3.1, 3.1]:
		var pilar := MeshInstance3D.new()
		var mp := BoxMesh.new()
		mp.size = Vector3(0.28, 3.5, 0.28)
		pilar.mesh = mp
		pilar.material_override = mat
		pilar.position = Vector3(x, 1.75, 0)
		marca.add_child(pilar)
	var rotulo := Label3D.new()
	rotulo.text = "SALIDA"
	rotulo.font_size = 64
	rotulo.pixel_size = 0.02
	rotulo.outline_size = 10
	rotulo.modulate = Color("f3e6c0")
	rotulo.outline_modulate = Color(0, 0, 0, 0.9)
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.position = Vector3(0, 4.3, 0)
	marca.add_child(rotulo)


func _estilo_panel() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.045, 0.04, 0.78)
	sb.border_color = Color(0.84, 0.66, 0.31, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _rotulo(tam: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _crear_hud() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 6
	_capa.name = "HudSobrevivir"
	add_child(_capa)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _estilo_panel())
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	get_viewport().size_changed.connect(_ajustar_panel)
	_ajustar_panel()
	_panel.offset_top = 28
	_panel.offset_bottom = 108
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)
	_objetivo = _rotulo(18, Color8(236, 230, 214))
	_contador = _rotulo(16, Color8(214, 168, 78))
	col.add_child(_objetivo)
	col.add_child(_contador)
	_marcador_ui = Control.new()
	_marcador_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marcador_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marcador_ui.draw.connect(_dibujar_marcador)
	_capa.add_child(_marcador_ui)
	Arsenal._ignorar_raton(_capa)


func _ajustar_panel() -> void:
	# El panel compacto de estado ocupa la esquina superior izquierda.
	var tam := get_viewport().get_visible_rect().size
	var hud_derecha := 20.0 + 214.0 * VisualHUD.ESCALA + 12.0
	var mitad := clampf(tam.x * 0.5 - hud_derecha, 140.0, 260.0)
	var centro := tam.x * 0.5
	var izquierda := centro - mitad
	if izquierda < hud_derecha:
		izquierda = hud_derecha
		var derecha := minf(izquierda + mitad * 2.0, tam.x - 8.0)
		_panel.offset_left = izquierda - centro
		_panel.offset_right = derecha - centro
	else:
		_panel.offset_left = -mitad
		_panel.offset_right = mitad


func _crear_marcador() -> void:
	_marcador_mundo = Node3D.new()
	_marcador_mundo.name = "MarcadorObjetivo"
	barrio.add_child(_marcador_mundo)
	var prisma := MeshInstance3D.new()
	var malla := BoxMesh.new()
	malla.size = Vector3(0.55, 0.55, 0.55)
	prisma.mesh = malla
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("e2c36a")
	mat.emission_enabled = true
	mat.emission = Color("e2c36a")
	mat.emission_energy_multiplier = 0.8
	prisma.material_override = mat
	prisma.rotation_degrees = Vector3(0, 45, 45)
	_marcador_mundo.add_child(prisma)


func _contar_zombis() -> void:
	var director := barrio.get_node_or_null("Zombis") as DirectorZombis
	if director == null:
		return
	for z in director.zombis():
		_seguir_zombi(z)
	if not director.zombi_creado.is_connected(_seguir_zombi):
		director.zombi_creado.connect(_seguir_zombi)


func _seguir_zombi(z: Zombi) -> void:
	if z != null and not z.murio.is_connected(_al_eliminar):
		z.murio.connect(_al_eliminar)


func _al_eliminar(_z: Zombi) -> void:
	if not _terminado:
		eliminados += 1


func _actualizar_objetivo() -> void:
	_contador.text = "Suministros %d/%d" % [recogidos, TOTAL]
	if recogidos >= TOTAL:
		_objetivo.text = "Llega a la salida norte"
	else:
		_objetivo.text = "Recoge el suministro más cercano"


func _recoger(item: Dictionary) -> void:
	if item.is_empty() or item.cogido:
		return
	item.cogido = true
	(item.etiqueta as Node3D).visible = false
	(item.nodo as Node3D).queue_free()
	recogidos += 1
	Efectos.sonido(jugador, "PickupGear", jugador.global_position, 0.58)
	jugador.notify("Has recogido un suministro")
	_actualizar_objetivo()


func _physics_process(dt: float) -> void:
	if jugador == null or not is_instance_valid(jugador):
		return
	if not _terminado and not ganado and jugador.health > 0.0:
		tiempo += dt
		# El objetivo debe seguir siendo recuperable incluso si sale del mapa.
		for item in _items:
			if item.cogido:
				continue
			var caja := item.nodo as ObjetoDinamico
			if caja.position.y < -12.0:
				caja.linear_velocity = Vector3.ZERO
				caja.angular_velocity = Vector3.ZERO
				caja.transform = item.inicio
				caja.reset_physics_interpolation()
	_actualizar_marcador()
	if ganado or _terminado:
		return
	if jugador.health <= 0.0:
		if _muerte_vista < 0.0:
			_muerte_vista = jugador.reloj
		elif jugador.reloj - _muerte_vista >= ESPERA_RESUMEN:
			_mostrar_resumen(false)
		return
	if recogidos >= TOTAL and _pies().distance_to(SALIDA) <= SALIDA_ALCANCE:
		_ganar()


func _actualizar_marcador() -> void:
	var mostrar := not _terminado and not ganado and jugador.health > 0.0
	_marcador_mundo.visible = mostrar
	_panel.visible = mostrar
	if not mostrar:
		_marcador_ui.queue_redraw()
		return
	var destino := objetivo_actual()
	var t := Time.get_ticks_msec() * 0.004
	_marcador_mundo.global_position = destino + Vector3(0, 2.35 + sin(t) * 0.18, 0)
	_marcador_mundo.rotate_y(0.03)
	_marcador_ui.queue_redraw()


func _dibujar_marcador() -> void:
	if _terminado or ganado or jugador == null or jugador.health <= 0.0:
		return
	if jugador.camara == null or not jugador.camara.is_inside_tree():
		return
	var destino := objetivo_actual() + Vector3(0, 2.2, 0)
	var cam := jugador.camara
	var tam := _marcador_ui.size
	if tam.x < 8.0 or tam.y < 8.0:
		return
	var atras := cam.is_position_behind(destino)
	var p := cam.unproject_position(destino)
	var margen := 36.0
	var dentro := not atras and p.x >= margen and p.y >= margen and p.x <= tam.x - margen and p.y <= tam.y - margen
	if atras:
		p = tam * 0.5 - (p - tam * 0.5)
	p.x = clampf(p.x, margen, tam.x - margen)
	p.y = clampf(p.y, margen, tam.y - margen)
	var col := Color(0.89, 0.72, 0.32, 0.95)
	var borde := Color(0, 0, 0, 0.85)
	var r := 11.0 if dentro else 13.0
	var puntos := PackedVector2Array([
		p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)
	])
	_marcador_ui.draw_colored_polygon(puntos, col)
	_marcador_ui.draw_polyline(puntos + PackedVector2Array([puntos[0]]), borde, 2.0, true)


func _ganar() -> void:
	ganado = true
	_terminado = true
	_mostrar_resumen(true)


func _texto_tiempo() -> String:
	var s := int(tiempo)
	return "%d:%02d" % [s / 60, s % 60]


func _mostrar_resumen(victoria: bool) -> void:
	_terminado = true
	_panel.visible = false
	_marcador_mundo.visible = false
	if _resumen != null:
		_resumen.visible = true
		if _resumen_nodo != null:
			_resumen_nodo.visible = true
		return
	_resumen_nodo = ResumenPartida.new()
	_resumen_nodo.name = "ResumenPartida"
	add_child(_resumen_nodo)
	_resumen_nodo.mostrar(
		"Has escapado" if victoria else "Resumen de la partida",
		"Tiempo  %s\nSuministros  %d/%d\nZombis eliminados  %d" % [_texto_tiempo(), recogidos, TOTAL, eliminados],
		victoria,
		_reintentar,
		_al_menu)
	_resumen = _resumen_nodo.raiz
	_resumen_titulo = _resumen_nodo.titulo
	_resumen_cuerpo = _resumen_nodo.cuerpo


func _reintentar() -> void:
	get_tree().paused = false
	ModoBarrio.sobrevivir = true
	get_tree().reload_current_scene()


func _al_menu() -> void:
	ModoBarrio.sobrevivir = false
	PantallaCarga.ir_a(get_tree(), "res://escenas/menu_principal.tscn")
