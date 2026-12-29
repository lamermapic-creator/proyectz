class_name Jugador
extends CharacterBody3D
## Port del cliente de Roblox (StarterPlayerScripts.ZClient): movimiento realista con estamina,
## posturas (de pie / agachado / cuerpo a tierra), saltar y sortear obstáculos (vault / mantle),
## asomarse (Q/E), cámara al hombro y HUD. Además emula el Humanoid de Roblox: el cuerpo "flota"
## sobre el suelo a la altura de la cadera (HipHeight) y sube escalones solo.
## Unidades: studs (1 stud ~ 0.31 m), gravedad 35 studs/s² como en el juego original.

signal estado_cambiado(nuevo: String) # Running, Jumping, Freefall, Landed, Physics

const C = preload("res://scripts/config/zconfig.gd")
const TrayectoriaParkour := preload("res://scripts/jugador/trayectoria_parkour.gd")
const Locomocion := preload("res://scripts/jugador/locomocion.gd")
const STAND_SIZE := Vector3(1.6, 1.8, 0.8)
const PRONE_SIZE := Vector3(1.6, 0.6, 0.8)
const PASO_MAX := 1.25 # lo más alto que se sube andando (más alto hay que sortearlo con Espacio)

@onready var rig: RigPersonaje = $Rig
@onready var camara: Camera3D = $Camara
@onready var forma_cuerpo: CollisionShape3D = $FormaCuerpo
@onready var forma_piernas: CollisionShape3D = $FormaPiernas

## ---------------------------------------------------------------- "Humanoid"
var health := 100.0
var max_health := 100.0
var profundidad_agua := 0.0
var walk_speed: float = C.PLAYER.WalkSpeed
var jump_height: float = C.PLAYER.JumpHeight
var hip_height := 2.2
var root_size := STAND_SIZE
var estado := "Running"          # Running, Jumping, Freefall, Physics
var en_suelo := true              # hum.FloorMaterial ~= Air
var normal_suelo := Vector3.UP
var move_direction := Vector3.ZERO
var _move_override = null         # hum:Move() en el aire
var vel_real := Vector3.ZERO      # root.AssemblyLinearVelocity
const PAUSA_TRAS_CARRERA := 0.16 # montaje y levantamiento de la moto
const PAUSA_APUNTAR := 0.055
var _carrera_hasta := -9.0
var _apuntar_pedido := false
var _frenar_combate_hasta := -9.0
var _vel_giro_cuerpo := 0.0
var _shift_postura_previo := false
var _pedir_levantarse_carrera := false
var _levantarse_carrera_hasta := -9.0
var _tumbar_rapido_hasta := -9.0
var _vel_tumbar_rapido := Vector3.ZERO
var _despegue := -1.0
var _salto_en_cola := -1.0  # Caduca 120 ms después de pulsar en descenso.
var _ultimo_apoyo := -1.0
var _direccion_salto := Vector3.ZERO
var _distancia_salto := 0.0
var _giro_salto_desde := 0.0
var _giro_salto_hasta := 0.0
var _giro_salto_duracion := 0.0
var _salto_recto := false
var _salto_sin_parkour := false
var _salto_t := -9.0               # último salto (para agarrarse a un borde en el aire)
var colgado = null               # colgado de una cornisa (ver step_colgado)
var _soltado_t := -9.0
var _escalada_bloqueada_en_aire := false
var _subir_a = null               # escalada pendiente (ir hasta la estructura y subir)

## ---------------------------------------------------------------- estado (ZClient)
var yaw := 0.0
var pitch := -0.15
var side := 1.0
var aiming := false
var firing := false
var stamina: float = C.PLAYER.StaminaMax
var exhausted := false
var fatiga := 0.0                  # 0..1: cansancio (poca estamina) -> andar con fatiga
var estamina_infinita: bool = C.PLAYER.get("InfiniteStamina", false) # F4 la activa/desactiva
var cam_dist := 9.0
var hud_danio: HudDanio
var _notif_inicio := false
var _marcha_lateral_armada := 0.0
var _vel_inercia := Vector3.ZERO # velocidad horizontal con inercia (ver humanoid_step)
var dist_suave := -1.0  # distancia deseada de la cámara, suavizada (ver update_camera)
# zoom de la cámara con la rueda del ratón (multiplica la distancia normal; apuntando no cambia)
const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.6
const ZOOM_PASO := 0.1
var zoom_cam := 1.0
var apretado_cur := 0.0 # 0-1: sin sitio detrás de la cámara (espalda contra una pared)
var cam_fov := 70.0
var mira_tele := false # apuntando con la mira telescópica (francotirador)
var fade_cur := 0.0
var vaulting = null
var air_vel = null
var air_cap := 0.0
var fall_bias := 0.0
var getup_p := 0.0
var _sin_choque_motos: Array = [] # motos caídas con las que no choca mientras se levanta a su lado
var _getup_vel := 1.0 # (tras un ragdoll se levanta algo más deprisa que al salir de cuerpo a tierra)
var cur_move := 0.0
var side_cur := 1.0
var cam_pivot = null
var comp_cur := 1.0
var height_cur := 0.4
var land_off := 0.0
var land_vel := 0.0
var prev_vel_y := 0.0
var lean_cur := 0.0
var lean_max := 1.0
var rest_lower_cur := 0.0
var rest_cam := 0.0     # 0..1: cámara de arma apoyada (más cerca, el personaje a un lado, más zoom)
var stance := 0
var stance_change_t := -10.0
var supine := false
var roll_side := 1.0
var prone_turn_rate := 0.0
var stance_from := 0
var non_prone_c: float = C.STANCE[0].Center
var center_cur: float = C.STANCE[0].Center
var prone_p := 0.0
var eye_cur: float = C.STANCE[0].Eye
var shake := 0.0
var free_mouse := false
var jump_prep_t := -9.0
var slow_until := 0.0

## estado compartido con el animador (AnimShared.Local)
var L := {
	"pitch": 0.0, "aiming": false, "firing": false, "stamina": 1.0, "exhausted": false, "fatigue": 0.0,
	"sprinting": false, "stance": 0, "stanceT": -10.0, "stanceFrom": 0, "proneP": 0.0,
	"yaw": 0.0, "supine": false, "levanta_arriba": null, "rollSide": 1.0, "lean": 0.0, "vault": null, "jumpPrep": null,
	"knocked": false, "gettingUp": false, "hang": null, "restGap": null, "rested": false, "holster": null,
	"moto": null, "levanta": null,
}

const VisualHUD := preload("res://scripts/ui/hud_visual.gd")
const EstadoHUD := preload("res://scripts/ui/hud_estado.gd")
var _hud: Dictionary = {}
var _medidor_ruido: MedidorRuido
var arsenal: Arsenal
var duelo := preload("res://scripts/jugador/duelo.gd").new()
var empuje := Vector3.ZERO
var _notif_hasta := 0.0


## reloj del juego (avanza con el tiempo de juego, no con el del ordenador)
var reloj := 0.0
## pendiente del camino (subida por metro avanzado; escaleras y cuestas) para ir más despacio
var pendiente := 0.0
var _suelo_prev = null


func ahora() -> float:
	return reloj


func _ready() -> void:
	Mando.configurar_interfaz()
	add_to_group("jugador") # así lo encuentran los zombis (y sus ruidos llevan esta marca)
	# el superviviente hecho en Blender (el Rig de la escena se construye con el muñeco clásico; se rehace aquí, antes
	# de que el animador lea sus piezas)
	rig.modelo = "superviviente"
	rig.construir()
	motion_mode = MOTION_MODE_FLOATING
	camara.top_level = true
	camara.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	yaw = rotation.y
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_crear_hud()
	# capas: 1 = escenario, 2 = zonas de impacto de los muñecos (solo balas), 4 = cuerpos de los muñecos
	collision_mask = 1 | 4 | Ragdoll.CAPA
	arsenal = Arsenal.new()
	arsenal.name = "Arsenal"
	add_child(arsenal)
	# menú de pausa (Esc) y opciones guardadas
	var pausa := MenuPausa.new()
	pausa.name = "MenuPausa"
	add_child(pausa)
	# menú de trucos (F1), solo en desarrollo
	if OS.is_debug_build():
		var trucos := MenuTrucos.new()
		trucos.name = "MenuTrucos"
		add_child(trucos)
	# medidor de ruido del HUD (lo que oyen los zombis)
	_medidor_ruido = MedidorRuido.new()
	_medidor_ruido.name = "MedidorRuido"
	add_child(_medidor_ruido)
	Opciones.aplicar(get_tree())
	# los sonidos se cargan ya (si no, el primer disparo/golpe daba un tirón al prepararlos)
	Efectos.precargar()
	var nivel := get_parent().scene_file_path
	if nivel.ends_with("barrio_canal.tscn") or nivel.ends_with("pruebas_movimiento.tscn"):
		Efectos.ambiente_exterior(self, nivel.ends_with("barrio_canal.tscn"))
	# en el ejecutable final no hay trucos de pruebas
	if not OS.is_debug_build():
		estamina_infinita = false


## ---------------------------------------------------------------- utilidades de física
var _consulta_rayo := PhysicsRayQueryParameters3D.new()
var _consulta_esfera := PhysicsShapeQueryParameters3D.new()
var _esferas_consulta: Dictionary[float, SphereShape3D] = {}


func raycast(desde: Vector3, dir: Vector3, excluir_extra: Array = []) -> Dictionary:
	var q := _consulta_rayo
	q.from = desde
	q.to = desde + dir
	q.collision_mask = 1
	var exclusiones := _excluir()
	exclusiones.append_array(excluir_extra)
	q.exclude = exclusiones
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return {}
	r["distance"] = desde.distance_to(r.position)
	return r


func _preparar_consulta_esfera(p: Vector3, radio: float, movimiento: Vector3) -> PhysicsShapeQueryParameters3D:
	var esfera := _esferas_consulta.get(radio) as SphereShape3D
	if esfera == null:
		esfera = SphereShape3D.new()
		esfera.radius = radio
		if _esferas_consulta.size() < 8:
			_esferas_consulta[radio] = esfera
	var q := _consulta_esfera
	q.shape = esfera
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.motion = movimiento
	q.collision_mask = 1
	q.exclude = _excluir()
	return q


## ¿una esfera en ese punto toca el escenario?
func _esfera_choca(p: Vector3, radio: float) -> bool:
	var q := _preparar_consulta_esfera(p, radio, Vector3.ZERO)
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## workspace:Spherecast: devuelve la distancia recorrida hasta chocar (o -1 si no choca)
func spherecast(desde: Vector3, radio: float, dir: Vector3) -> float:
	var q := _preparar_consulta_esfera(desde, radio, dir)
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		return 0.0
	var res := space.cast_motion(q)
	if res[0] >= 1.0:
		return -1.0
	return res[0] * dir.length()


func root_cf() -> Transform3D:
	return global_transform


## lo que los rayos del jugador no ven: él mismo y la moto que conduce
func _excluir() -> Array:
	if moto != null and is_instance_valid(moto):
		return [get_rid(), moto.get_rid()]
	return [get_rid()]


## ---------------------------------------------------------------- HUD
func _crear_hud() -> void:
	var capa := CanvasLayer.new()
	capa.name = "HUDJugador"
	add_child(capa)
	var estado := EstadoHUD.new()
	estado.position = Vector2(20, 20)
	estado.size = Vector2(214, 121)
	capa.add_child(estado)
	VisualHUD.compactar(estado, Vector2.ZERO)
	_hud.estado = estado

	var brujula := preload("res://scripts/ui/hud_mapa.gd").new()
	capa.add_child(brujula)
	brujula.anchor_top = 1.0
	brujula.anchor_bottom = 1.0
	brujula.offset_left = 20
	brujula.offset_right = 82
	brujula.offset_top = -82
	brujula.offset_bottom = -20
	VisualHUD.compactar(brujula, Vector2.DOWN)
	_hud.brujula = brujula

	var centro := CenterContainer.new()
	capa.add_child(centro)
	centro.anchor_right = 1.0
	centro.anchor_top = 0.70
	centro.anchor_bottom = 0.70
	centro.offset_left = 24
	centro.offset_right = -24
	var aviso := VisualHUD.texto(18, VisualHUD.TINTA, true)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.add_theme_stylebox_override("normal", VisualHUD.placa())
	# Escalar el contenedor mantiene el centro visual estable al cambiar de mensaje.
	VisualHUD.compactar(centro, Vector2(0.5, 0.5))
	centro.add_child(aviso)
	aviso.hide()
	_hud.aviso = aviso

	var ayuda := PanelContainer.new()
	capa.add_child(ayuda)
	ayuda.anchor_left = 0.17
	ayuda.anchor_right = 0.83
	ayuda.anchor_top = 1.0
	ayuda.anchor_bottom = 1.0
	ayuda.offset_top = -249
	ayuda.offset_bottom = -26
	ayuda.add_theme_stylebox_override("panel", VisualHUD.placa())
	var contenido := VBoxContainer.new()
	contenido.add_theme_constant_override("separation", 8)
	ayuda.add_child(contenido)
	var titulo_ayuda := VisualHUD.texto(19, VisualHUD.OCRE, true)
	titulo_ayuda.text = "Controles · H para cerrar"
	contenido.add_child(titulo_ayuda)
	var controles := VisualHUD.texto(16)
	controles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contenido.add_child(controles)
	_hud.ayuda = ayuda
	_hud.controles = controles
	ayuda.hide()

	var panel_moto := PanelContainer.new()
	capa.add_child(panel_moto)
	panel_moto.anchor_top = 1.0
	panel_moto.anchor_bottom = 1.0
	panel_moto.offset_left = 20
	panel_moto.offset_right = 192
	panel_moto.offset_top = -133
	panel_moto.offset_bottom = -20
	VisualHUD.compactar(panel_moto, Vector2.DOWN)
	panel_moto.add_theme_stylebox_override("panel", VisualHUD.placa())
	var cuadro_moto := VBoxContainer.new()
	cuadro_moto.add_theme_constant_override("separation", 1)
	panel_moto.add_child(cuadro_moto)
	var unidades := VisualHUD.texto(12, VisualHUD.SUAVE)
	unidades.text = "VELOCIDAD · KM/H"
	cuadro_moto.add_child(unidades)
	var velocidad := VisualHUD.texto(38, VisualHUD.TINTA, true)
	cuadro_moto.add_child(velocidad)
	var marcha := VisualHUD.texto(13, VisualHUD.OCRE, true)
	cuadro_moto.add_child(marcha)
	panel_moto.hide()
	_hud.moto = panel_moto
	_hud.velo = velocidad
	_hud.marcha = marcha

	hud_danio = HudDanio.new()
	add_child(hud_danio)
	Arsenal._ignorar_raton(capa)
	Arsenal._ignorar_raton(hud_danio)
	_notif_inicio = true


## contorno negro para que un texto se lea sobre cualquier fondo (suelo claro, cielo, paredes blancas)
static func _contorno(l: Label, px := 5) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", px)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)


func mostrando_controles() -> bool:
	return is_instance_valid(_hud.get("ayuda")) and _hud.ayuda.visible


func notify(txt: String) -> void:
	var aviso: Label = _hud.aviso
	aviso.text = txt
	var ancho := VisualHUD.CONDENSADA.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 30.0
	aviso.custom_minimum_size.x = minf(maxf(142.0, ancho), clampf(get_viewport().get_visible_rect().size.x - 48.0, 80.0, 510.0))
	aviso.modulate.a = 1.0
	aviso.show()
	_notif_hasta = ahora() + 2.5


func _update_hud() -> void:
	if _notif_inicio and reloj > 0.5:
		_notif_inicio = false
		notify("H · Ver los controles")
	var vida := clampf(health / max_health, 0.0, 1.0)
	var energia := clampf(stamina / C.PLAYER.StaminaMax, 0.0, 1.0)
	if _medidor_ruido:
		_hud.estado.actualizar(get_process_delta_time(), ceili(health), vida, energia,
			_medidor_ruido.ruido(), _medidor_ruido.visto, exhausted, stance)
	if hud_danio and camara.is_inside_tree():
		hud_danio.actualizar(get_process_delta_time(), vida, camara.global_rotation.y, health <= 0.0,
			MUERTE_REINICIO - (reloj - _muerte_t), not _muerte_con_resumen())
	if _hud.aviso.visible:
		var restante := _notif_hasta - ahora()
		_hud.aviso.modulate.a = clampf(restante * 3.2, 0, 1)
		if restante <= 0.0:
			_hud.aviso.hide()
			_hud.aviso.text = ""
	_hud.brujula.visible = health > 0.0 and not mostrando_controles()
	_hud.brujula.offset_top = -183 if moto != null else -82
	_hud.brujula.offset_bottom = -121 if moto != null else -20
	var yaw_camara := camara.global_rotation.y
	_hud.brujula.actualizar(yaw_camara, yaw_camara - global_rotation.y)
	_hud.moto.visible = moto != null and not _hud.ayuda.visible
	if moto != null:
		var velocidad := moto.velocidad()
		_hud.velo.text = "%d" % roundi(absf(velocidad) * C.STUD * 3.6)
		_hud.marcha.text = ("REVERSA" if velocidad < -0.5 else "MARCHA %d" % moto.marcha) + ("   ·   LUCES" if moto.luces else "")
	if _hud.ayuda.visible:
		_hud.controles.text = ("W/S · Gas y freno/reversa       A/D · Girar       Espacio · Derrapar\n"
			+ "F · Bajar o saltar en marcha       L · Luces       Shift/Ctrl · Inclinarse en el aire\n"
			+ "Clic der/izq · Apuntar/atacar       Tab · Rueda       V · Hombro       Esc · Pausa") if moto != null else (
			"WASD · Moverse       Shift · Correr       Espacio · Saltar o sortear\n"
			+ "C · Agacharse       Z · Tumbarse       Q/E · Asomarse       V · Hombro\n"
			+ "Clic der/izq · Apuntar o guardia / atacar       G · Patada       R · Recargar\n"
			+ "Tab · Rueda       I · Inventario       F · Interactuar       X · Apoyar arma\n"
			+ "Guardia + Espacio · Bloqueo / empujón      Guardia + rueda o ←/→ del mando · Cambiar rival      Esc · Pausa\n"
			+ "Colgado: A/D · Moverse, Espacio · Subir, S · Soltarse       Rueda del ratón · Cámara"
			+ ("\nF1 · Trucos       F4/F5 · Estamina/balas infinitas       F6–F8 · Ruido/oído/vista" if OS.is_debug_build() else ""))


## ---------------------------------------------------------------- entrada
## el ratón de la cámara se lee antes que la interfaz (si no, cualquier elemento del HUD que quede
## bajo el puntero capturado, como la mira en el centro, se tragaba el movimiento)
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := (0.0017 if aiming else 0.0032) * Opciones.sensibilidad
		# con la mira telescópica, el ratón va mucho más fino (proporcional al aumento)
		if mira_tele:
			sens *= cam_fov / 62.0
		var rel: Vector2 = e.relative
		if Opciones.invertir_y:
			rel.y = -rel.y
		_mouse_delta += rel * sens


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_STICK and e.pressed and moto == null \
			and not arsenal.interfaz.abierto() and not aiming:
		_correr_mando = not _correr_mando
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadButton and e.pressed and duelo.anclado() and not arsenal.interfaz.abierto() \
			and e.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		duelo.cambiar(1 if e.button_index == JOY_BUTTON_DPAD_RIGHT else -1)
		get_viewport().set_input_as_handled()
		return
	var botones := {JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_B: KEY_C, JOY_BUTTON_Y: KEY_F,
		JOY_BUTTON_DPAD_UP: KEY_Z, JOY_BUTTON_RIGHT_STICK: KEY_G, JOY_BUTTON_RIGHT_SHOULDER: KEY_V}
	if moto != null:
		botones[JOY_BUTTON_RIGHT_STICK] = KEY_L
		botones.erase(JOY_BUTTON_RIGHT_SHOULDER)
	e = Mando.tecla_equivalente(e, botones)
	if arsenal.interfaz.abierto() or not arsenal.cambio_mochila.is_empty():
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_apuntar_pedido = e.pressed
			if e.pressed and L.sprinting:
				_carrera_hasta = ahora() + PAUSA_TRAS_CARRERA
			aiming = e.pressed and _puede_apuntar()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not free_mouse:
			if duelo.anclado():
				duelo.cambiar(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
				return
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				return
			# rueda: acercar / alejar la cámara (no cambia la distancia al apuntar)
			var paso := -ZOOM_PASO if e.button_index == MOUSE_BUTTON_WHEEL_UP else ZOOM_PASO
			zoom_cam = clampf(zoom_cam + paso, ZOOM_MIN, ZOOM_MAX)
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not free_mouse:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and not e.echo:
		var k: int = e.physical_keycode
		if e.pressed and moto != null:
			# en la moto: F bajar, L luces, V hombro de la cámara (el resto lo lleva _paso_moto)
			match k:
				KEY_F:
					bajar_moto()
				KEY_L:
					moto.luces = not moto.luces
					Efectos.sonido(self, "BikeSwitch", moto.global_position + Vector3.UP * 2.0, 0.45)
				KEY_H:
					_hud["ayuda"].visible = not _hud["ayuda"].visible
				KEY_V:
					side = -side
				KEY_ALT:
					free_mouse = true
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		if e.pressed:
			match k:
				KEY_F:
					# subir a una moto cercana (o levantarla si está tirada); si no, F es recoger (Arsenal)
					var mc := moto_cercana()
					if mc != null and levantando_moto == null:
						if mc.caida:
							levantar_moto(mc)
						else:
							_pedir_montar(mc)
				KEY_C, KEY_CTRL:
					if colgado != null:
						soltar_cornisa()
					else:
						set_stance(0 if stance == 1 else 1)
				KEY_Z:
					set_stance(1 if stance == 2 else 2)
				KEY_SPACE:
					# agachado/tumbado sube un nivel; de pie salta o sortea el obstáculo de delante;
					# colgado de una cornisa, sube. Con el clic derecho mantenido: bloquear (y doble = empujón; Arsenal)
					if colgado == null and arsenal.cc_quiere_espacio():
						arsenal.cc_espacio(true)
					elif colgado != null:
						trepar_cornisa()
					elif stance > 0:
						set_stance(stance - 1)
					else:
						jump_or_vault()
				KEY_V:
					side = -side
				KEY_H:
					_hud["ayuda"].visible = not _hud["ayuda"].visible
				KEY_F4:
					# pruebas: estamina infinita sí/no (para probar el cansancio). Solo en desarrollo
					if not OS.is_debug_build():
						return
					estamina_infinita = not estamina_infinita
					notify("Estamina infinita: " + ("SÍ" if estamina_infinita else "NO"))
				KEY_ALT:
					free_mouse = true
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			if k == KEY_ALT:
				free_mouse = false
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif k == KEY_SPACE:
				arsenal.cc_espacio(false)

var _mouse_delta := Vector2.ZERO
var _mando_apuntando := false
var _mando_atacando := false
var _correr_mando := false


func _puede_apuntar() -> bool:
	return ahora() >= _carrera_hasta - PAUSA_TRAS_CARRERA + PAUSA_APUNTAR


func _gatillos_mando() -> void:
	var habilitado: bool = health > 0.0 and ragdoll == null and not free_mouse and not arsenal.interfaz.abierto() and arsenal.cambio_mochila.is_empty()
	var apunta := (Mando.gatillo(JOY_AXIS_TRIGGER_LEFT) > (0.12 if _mando_apuntando else 0.24) if moto == null else Mando.pulsado(JOY_BUTTON_LEFT_STICK))
	var ataca := (Mando.gatillo(JOY_AXIS_TRIGGER_RIGHT) > (0.12 if _mando_atacando else 0.24) if moto == null else Mando.pulsado(JOY_BUTTON_RIGHT_SHOULDER))
	if not habilitado or apunta:
		_correr_mando = false
	if apunta != _mando_apuntando:
		_mando_apuntando = apunta
		if habilitado:
			_apuntar_pedido = apunta or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			aiming = _apuntar_pedido and _puede_apuntar()
	if ataca != _mando_atacando:
		_mando_atacando = ataca
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and (habilitado or not ataca):
			arsenal.accion_primaria(ataca)



func _leer_movimiento() -> Vector3:
	if arsenal != null and arsenal.interfaz != null and (arsenal.interfaz.abierto() or not arsenal.cambio_mochila.is_empty()):
		return Vector3.ZERO
	var f := 0.0
	var r := 0.0
	if Input.is_physical_key_pressed(KEY_W): f += 1
	if Input.is_physical_key_pressed(KEY_S): f -= 1
	if Input.is_physical_key_pressed(KEY_D): r += 1
	if Input.is_physical_key_pressed(KEY_A): r -= 1
	if f == 0 and r == 0:
		var eje := Mando.palanca(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		return Vector3(cos(yaw), 0, -sin(yaw)) * eje.x - Vector3(-sin(yaw), 0, -cos(yaw)) * eje.y
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var der := Vector3(cos(yaw), 0, -sin(yaw))
	return (fwd * f + der * r).normalized()


## ---------------------------------------------------------------- posturas
func headroom(height: float) -> bool:
	# ¿hay espacio para incorporarse? (techo bajo, debajo de un coche...)
	var base := global_position - Vector3(0, center_cur - 0.3, 0)
	return raycast(base, Vector3(0, height, 0)).is_empty()


# Altura y avance de la boca respecto a los pies en las poses ya asentadas.
# Usar la cabeza del rig al entrar en la postura daría la altura de la pose anterior.
const BOCA_POSTURA := [Vector2(0.34, 4.90), Vector2(0.93, 3.88), Vector2(1.90, 1.01)]
const MARGEN_AIRE_ENTRADA := 0.13
const MARGEN_AIRE_POSTURA := 0.045


func _postura_con_aire(n: int, margen: float) -> bool:
	var aguas := get_tree().get_nodes_in_group("volumen_agua")
	if aguas.is_empty():
		return true
	var referencias: Vector2 = BOCA_POSTURA[n]
	var origen := global_position - Vector3.UP * center_cur
	var rumbo := _flat_unit(Rbx.look(root_cf()))
	if n == 2 and stance != 2:
		rumbo = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var boca := origen + rumbo * referencias.x + Vector3.UP * referencias.y
	for agua in aguas:
		if agua.contiene_xz(boca) and boca.y < agua.altura_en(boca) + margen:
			return false
	return true


func _corregir_postura_agua() -> void:
	if stance == 0 or not en_suelo or vaulting != null or colgado != null or levantando_moto != null or L.knocked:
		return
	if _postura_con_aire(stance, MARGEN_AIRE_POSTURA):
		return
	for n in range(stance - 1, -1, -1):
		if _postura_con_aire(n, MARGEN_AIRE_ENTRADA):
			set_stance(n, true)
			return


func set_stance(n: int, correccion_agua := false) -> void:
	if health <= 0 or L.knocked or vaulting != null:
		return
	if n == stance or (not correccion_agua and prone_p > 0.001 and prone_p < 0.999):
		return
	if n > 0 and not _postura_con_aire(n, MARGEN_AIRE_ENTRADA):
		if not correccion_agua:
			notify("Demasiada profundidad para acostarte" if n == 2 else "Demasiada profundidad para agacharte")
		return
	if n < stance:
		var need := 5.6 if n == 0 else 3.9
		if not headroom(need):
			if not correccion_agua:
				notify("No hay espacio para levantarse")
			return
	if n == 2 and not en_suelo:
		return
	arsenal.al_cambiar_postura(n)
	# levantarse estando BOCA ARRIBA (2026-11-02): ya no rueda a boca abajo para levantarse (se veía girar el cuerpo
	# de forma extraña); se sienta, mete los pies y se levanta hacia donde tiene los pies. Para eso el cuerpo gira
	# 180° y avanza hasta los pies (el Animador lo compensa en el primer fotograma: no se ve ningún salto)
	L.levanta_arriba = null
	if stance == 2 and n < 2 and supine and prone_p > 0.98:
		var desp := 1.3
		var adelante := -Rbx.look(root_cf())   # boca arriba, los pies quedan detrás del cuerpo
		var bajo := global_position - Vector3(0, center_cur - 0.35, 0)
		var hit := raycast(bajo, adelante * (desp + 0.6))
		if not hit.is_empty():
			desp = clampf(bajo.distance_to(hit.position) - 0.7, 0.0, desp)
		rotation.y += PI
		var origen := global_position
		move_and_collide(adelante * desp)
		desp = origen.distance_to(global_position)
		L.levanta_arriba = {"desp": desp, "t0": ahora()}
		supine = false
	if n != 2:
		_tumbar_rapido_hasta = -9.0
	if n == 2 and stance == 0 and en_suelo and L.sprinting and moto == null and ragdoll == null:
		_tumbar_rapido_hasta = ahora() + 0.45
		_vel_tumbar_rapido = Rbx.flat(vel_real).limit_length(C.PLAYER.SprintSpeed)
	stance_from = stance
	stance = n
	Efectos.sonido(self, "Prone" if n == 2 else "Cloth", global_position, 0.43 if n == 2 else 0.36)
	stance_change_t = ahora()


## ---------------------------------------------------------------- saltar y sortear obstáculos
## Frente a un obstáculo bajo y estrecho: SALTARLO (vault) apoyando una mano.
## Frente a uno más alto (hasta ~5.5 studs) o ancho: ENCARAMARSE (mantle) con las dos manos.
## Si no hay nada que sortear: salto normal (parado se agacha un instante antes de impulsarse).
static func _flat_unit(v: Vector3) -> Vector3:
	var f := Vector3(v.x, 0, v.z)
	return f.normalized() if f.length() > 1e-3 else Vector3(0, 0, -1)


func find_vault(lejos := false, en_aire := false):
	if stance != 0 or prone_p > 0.01:
		return null
	var md := move_direction
	var fwd := _flat_unit(md) if md.length() > 0.1 else _flat_unit(Rbx.look(root_cf()))
	var Cst: float = C.STANCE[0].Center
	var feet_y := global_position.y - center_cur
	var base := Vector3(global_position.x, 0, global_position.z)
	# 1) cara del obstáculo delante (a la altura de la rodilla o de la cintura; y más arriba, hasta la cabeza, para un
	# muro con hueco debajo como el techo de un túnel o un dintel: antes los rayos pasaban por el hueco y no se veía; 2026-11-08)
	var face := {}
	var hs_v := Rbx.flat(vel_real).length()
	var reach := (4.6 + minf(2.0, hs_v * 0.15)) if lejos else (3.0 + minf(1.8, hs_v * 0.12))
	if en_aire:
		reach = 1.4
	for hgt in [1.33, 0.9, 1.9, 2.9, 3.9, 4.8]:
		face = raycast(base + Vector3(0, feet_y + hgt, 0), fwd * reach)
		if not face.is_empty():
			break
	if face.is_empty() or absf(face.normal.y) > 0.35:
		return null
	var d := _flat_unit(-face.normal)
	if d.dot(fwd) < 0.6:
		return null # hay que ir de frente
	# 2) la parte de arriba
	var probe_xz: Vector3 = face.position + d * 0.12
	var top := raycast(Vector3(probe_xz.x, feet_y + 6.2, probe_xz.z), Vector3(0, -6.0, 0))
	if top.is_empty() or top.normal.y < 0.7:
		return null
	var top_y: float = top.position.y
	var h := top_y - feet_y
	if h < 1.2 or h > 5.6:
		return null
	# no puede haber techo justo encima del borde
	if not raycast(Vector3(probe_xz.x, top_y + 0.1, probe_xz.z), Vector3(0, 3.2, 0)).is_empty():
		return null
	# 3) profundidad del obstáculo (dónde termina la parte de arriba)
	var depth = null
	var interior := 0.12
	for k in range(1, 9):
		var exterior := 0.12 + k * 0.4
		var muestra: Vector3 = face.position + d * exterior
		if not raycast(Vector3(muestra.x, top_y + 0.6, muestra.z), Vector3.DOWN * 1.1).is_empty():
			interior = exterior
			continue
		# Afinar el canto trasero hasta 0.05 studs.
		for paso in 3:
			var medio := (interior + exterior) * 0.5
			muestra = face.position + d * medio
			if raycast(Vector3(muestra.x, top_y + 0.6, muestra.z), Vector3.DOWN * 1.1).is_empty():
				exterior = medio
			else:
				interior = medio
		depth = (interior + exterior) * 0.5
		break
	var edge := Vector3(face.position.x, top_y, face.position.z)
	# En marcha corta, pisar el asiento. En carrera, priorizar el paso
	# completo si existe una recepción despejada al otro lado.
	var paso = null
	if h <= 1.85 and (depth == null or depth >= 1.28):
		var apoyo := edge + d * (0.88 if depth == null else minf(depth * 0.5, 0.88))
		if _destino_libre(apoyo, d):
			paso = {"kind": "vault", "paso": true, "edge": edge, "dir": d, "topY": top_y,
				"landY": top_y, "h": h, "feetY": feet_y, "pEnd": apoyo + Vector3.UP * Cst}
			if hs_v <= C.PLAYER.WalkSpeed + 0.5 or depth == null:
				return paso
	# ¿saltarlo por encima? (bajo, estrecho y con suelo al otro lado)
	if h <= 3.6 and depth != null and depth <= 2.9:
		var land_xz: Vector3 = edge + d * (depth + 1.4)
		var land := raycast(Vector3(land_xz.x, top_y + 1, land_xz.z), Vector3(0, -14, 0))
		if not land.is_empty() and land.normal.y >= 0.7 and land.position.y > feet_y - 5 and land.position.y < top_y - 0.8:
			# el cuerpo cabe por encima
			var clear := spherecast(Vector3(edge.x, top_y + 1.6, edge.z) - d * 0.6, 0.7, d * (depth + 2)) < 0
			if clear and _destino_libre(land.position, d):
				return {"kind": "vault", "edge": edge, "dir": d, "topY": top_y, "landY": land.position.y, "h": h, "depth": depth, "feetY": feet_y}
	if paso != null:
		return paso
	# ¿encaramarse? (hay sitio para ponerse de pie arriba)
	if depth != null and depth < 1.3:
		return null
	var stand_xz := edge + d * 1.1
	var flo := raycast(Vector3(stand_xz.x, top_y + 0.6, stand_xz.z), Vector3(0, -1.2, 0))
	if flo.is_empty() or flo.normal.y < 0.7:
		return null
	if not raycast(flo.position + Vector3(0, 0.1, 0), Vector3(0, Cst + 2.4, 0)).is_empty():
		return null
	# encaramarse directamente solo si está cerca; desde lejos primero se acerca (o salta y se cuelga)
	var face_d := (Vector3(face.position.x, 0, face.position.z) - base).dot(d)
	if not lejos and not en_aire and face_d > 1.9:
		return null
	# muros por encima del pecho: desde el suelo no se sube de golpe; se salta y se cuelga de la cornisa
	if not en_aire and h > 4.3:
		return null
	# en el aire: si el borde queda muy arriba, mejor colgarse
	if en_aire and top_y - global_position.y >= COLGAR_ALTO_MIN:
		return null
	return {"kind": "mantle", "edge": edge, "dir": d, "topY": flo.position.y, "landY": flo.position.y, "h": h, "feetY": feet_y}


## Una línea central libre no basta para los hombros o las dos botas.
func _destino_libre(pies: Vector3, dir: Vector3) -> bool:
	var lateral := dir.cross(Vector3.UP) * 0.37
	for apoyo in [pies + lateral, pies - lateral]:
		var suelo := raycast(apoyo + Vector3.UP * 0.38, Vector3.DOWN * 0.81)
		if suelo.is_empty() or suelo.normal.y < 0.7:
			return false
	return spherecast(pies + Vector3.UP * 0.96, 0.72, Vector3.UP * 3.78) < 0.0


static func smooth01(x: float) -> float:
	x = clampf(x, 0, 1)
	return x * x * (3 - 2 * x)


func start_vault(v: Dictionary) -> bool:
	var cost: float = C.PLAYER.JumpCost * (0.6 if v.kind == "vault" else 1.3)
	if stamina < cost and not estamina_infinita:
		notify("Estás demasiado cansado")
		return false
	var p0 := global_position
	var e: Vector3 = v.edge
	var d: Vector3 = v.dir
	var recorrido := TrayectoriaParkour.new()
	recorrido.preparar(v, p0, vel_real)
	var pies: Vector3 = recorrido.puntos[-1] - Vector3.UP * C.STANCE[0].Center
	if not _destino_libre(pies, d):
		return false
	if not estamina_infinita:
		stamina -= cost
	_cancelar_salto()
	_subir_a = null
	air_vel = null
	v.trayectoria = recorrido
	v.fase = 0.0
	v.rapidez = smoothstep(3.0, C.PLAYER.SprintSpeed, vel_real.dot(d))
	# Con arma, la izquierda siempre queda disponible para apoyar. Sin ella
	# se elige la rodilla según la zancada actual.
	var diferencia: Vector3 = rig.P.LeftFoot.global_position - rig.P.RightFoot.global_position
	v.guia_izq = v.kind == "vault" and not arsenal.armado() and diferencia.dot(d) > 0.12
	if v.kind == "vault" and not arsenal.armado() and arsenal.anim != null:
		var selector := arsenal.anim.selector
		var batida := recorrido.tiempos[1] if recorrido.fases[1] <= 0.11 else 0.0
		v.guia_izq = selector.guia_izquierda(batida, diferencia.dot(d), (global_basis * selector.direccion).dot(d))
	v.yaw_inicial = rotation.y
	v.t0 = ahora()
	v.contacto = false
	Ruido.emitir(self, e, C.RUIDO.Sortear if v.kind == "vault" else C.RUIDO.Encaramarse, Ruido.SORTEAR, self)
	# encaramarse a algo alto (2026-11-02): se guarda el arma para subir con las dos manos y al terminar se vuelve a sacar
	if v.kind != "vault":
		arsenal.guardar_para_trepar()
	vaulting = v
	L.vault = v
	collision_layer = 0
	collision_mask = 0
	_set_estado("Physics")
	return true


func step_vault(dt: float) -> void:
	var v: Dictionary = vaulting
	var t: float = (ahora() - v.t0) / v.dur
	var recorrido: TrayectoriaParkour = v.trayectoria
	var pos := recorrido.evaluar(ahora() - v.t0, v)
	if not v.get("paso", false) and not v.contacto and v.fase >= 0.18:
		v.contacto = true
		Efectos.sonido(self, "VaultGrip", v.edge, 0.48)
	var q := _preparar_consulta_esfera(global_position, 0.48, pos - global_position)
	q.collision_mask = 1 | 4 | Ragdoll.CAPA
	var barrido := get_world_3d().direct_space_state.cast_motion(q)
	if barrido.size() == 2 and barrido[0] < 0.99:
		global_position = global_position.lerp(pos, barrido[0])
		vaulting = null
		L.vault = null
		collision_layer = 1
		collision_mask = 1 | 4 | Ragdoll.CAPA
		_subir_a = null
		_escalada_bloqueada_en_aire = true
		_soltado_t = ahora()
		en_suelo = false
		velocity = -(v.dir as Vector3) * 2.5
		vel_real = velocity
		_vel_inercia = Vector3.ZERO
		_set_estado("Freefall")
		if v.kind != "vault":
			arsenal.sacar_tras_trepar()
		return
	vel_real = (pos - global_position) / maxf(dt, 0.0001)
	global_position = pos
	var rumbo := Rbx.yaw_of(Rbx.look_at(pos, pos + v.dir))
	rotation.y = lerp_angle(float(v.yaw_inicial), rumbo, smooth01(t / 0.24))
	velocity = vel_real
	if t >= 1:
		vaulting = null
		L.vault = null
		collision_layer = 1
		collision_mask = 1 | 4 | Ragdoll.CAPA
		velocity = v.exitVel
		vel_real = velocity
		_vel_inercia = Rbx.flat(v.exitVel)
		en_suelo = true
		_set_estado("Running")
		_suelo_prev = null
		_aire_t = 0.0
		if v.kind == "vault":
			Efectos.sonido(self, "Land", pos - Vector3.UP * center_cur, 0.26 + v.rapidez * 0.32)
		cur_move = (v.exitVel as Vector3).length()
		if v.kind != "vault":
			arsenal.sacar_tras_trepar()


func _rumbo_mira_armada() -> float:
	if aiming and arsenal.es_arma_fuego():
		var hacia := Rbx.flat(arsenal.punto_mira() - global_position)
		var distancia := hacia.length()
		if distancia > 0.3 and distancia < 10.0:
			var rumbo := atan2(-hacia.x, -hacia.z)
			return yaw + Rbx.wrap_a(rumbo - yaw) * (1.0 - smoothstep(6.0, 10.0, distancia))
	return yaw


const RADIO_GUARDIA := 12.0
var _amenaza: Zombi
var _revisar_amenaza := 0.0


# Solo orienta la guardia. La cámara y el centro de la retícula siguen siendo manuales.
func _rumbo_guardia() -> float:
	if aiming or _apuntar_pedido or firing or not en_suelo or not arsenal.es_arma_fuego() \
			or arsenal.pending_shot != null or reloj - arsenal.last_shot < 0.45 \
			or arsenal.rest != null or arsenal.switching != null or arsenal.recargando > 0.0 \
			or arsenal.interfaz.abierto() or not arsenal.cambio_mochila.is_empty() \
			or levantando_moto != null or L.gettingUp or arsenal.cc.accion != null:
		_amenaza = null
		_revisar_amenaza = 0.0
		return _rumbo_mira_armada()
	if reloj >= _revisar_amenaza or (is_instance_valid(_amenaza) and not _amenaza.en_pie()):
		_revisar_amenaza = reloj + 0.065
		var mejor := INF
		var origen := global_position + Vector3.UP * 0.75
		var elegido: Zombi
		for z in get_tree().get_nodes_in_group("zombis"):
			if not z is Zombi or not z.en_pie() or z.is_queued_for_deletion():
				continue
			var distancia := global_position.distance_squared_to(z.global_position)
			if distancia > RADIO_GUARDIA * RADIO_GUARDIA or absf(z.global_position.y - global_position.y) > 4.0:
				continue
			# En un empate de pocos centímetros, mantener el lado actual.
			var coste := sqrt(distancia) - (0.20 if z == _amenaza else 0.0)
			if coste >= mejor:
				continue
			if not raycast(origen, z.centro() - origen).is_empty():
				continue
			mejor = coste
			elegido = z
		_amenaza = elegido
	if is_instance_valid(_amenaza) and _amenaza.is_inside_tree():
		var dir := Rbx.flat(_amenaza.global_position - global_position)
		if dir.length_squared() > 0.04:
			return atan2(-dir.x, -dir.z)
	return yaw


func jump_or_vault() -> void:
	if health <= 0 or vaulting != null or L.knocked or L.gettingUp:
		return
	if stance != 0 or levantando_moto != null or ahora() - jump_prep_t < 0.3 or colgado != null or moto != null or ragdoll != null:
		return
	var margen_borde := estado == "Freefall" and ahora() - _ultimo_apoyo <= 0.085
	if not en_suelo and not margen_borde:
		if estado == "Freefall" and velocity.y < 0.0:
			_salto_en_cola = ahora() + 0.12
		return
	_salto_en_cola = -1.0
	var eje_mando := Mando.palanca(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var izquierda := Input.is_physical_key_pressed(KEY_A) or eje_mando.x < -0.35
	var derecha := Input.is_physical_key_pressed(KEY_D) or eje_mando.x > 0.35
	var lateral := int(derecha) - int(izquierda)
	var adelante := Input.is_physical_key_pressed(KEY_W) or eje_mando.y < -0.35
	var atras := Input.is_physical_key_pressed(KEY_S) or eje_mando.y > 0.35
	var armado := arsenal.armado()
	var eje := Vector2(lateral, int(adelante) - int(atras))
	if armado and adelante and atras:
		eje = Vector2.ZERO
	var salto_sin_parkour := atras or ((izquierda or derecha) and not adelante)
	if _subir_a != null:
		return
	if en_suelo and not salto_sin_parkour:
		var v = find_vault()
		if v != null:
			if start_vault(v):
				return
		var vl = find_vault(true) if v == null else null
		if vl != null:
			_subir_a = {"t": ahora(), "dir": vl.dir, "edge": vl.edge}
			return
	if jump_height <= 0:
		return
	_subir_a = null
	_salto_sin_parkour = salto_sin_parkour
	_direccion_salto = Vector3.ZERO
	_distancia_salto = 0.0
	_giro_salto_duracion = 0.0
	var pausa := 0.075 if en_suelo and Rbx.flat(vel_real).length() < 3.0 else 0.0
	if eje != Vector2.ZERO:
		var rumbo := _rumbo_mira_armada() if armado else yaw
		var marco := Rbx.ang(0, rumbo, 0)
		_direccion_salto = (Rbx.right(marco) * eje.x + Rbx.look(marco) * eje.y).normalized()
		_distancia_salto = float(C.PLAYER.JumpDistance) * (0.28 if armado and not adelante else 1.0)
		if not armado:
			_giro_salto_desde = rotation.y
			_giro_salto_hasta = atan2(-_direccion_salto.x, -_direccion_salto.z)
			var angulo := absf(Rbx.wrap_a(_giro_salto_hasta - _giro_salto_desde))
			if angulo > deg_to_rad(3.0):
				_giro_salto_duracion = clampf(angulo / 10.0, 0.08, 0.28)
				pausa = maxf(pausa, _giro_salto_duracion)
	jump_prep_t = ahora()
	_salto_t = ahora()
	if not en_suelo:
		pausa = 0.0
	L.jumpPrep = jump_prep_t if pausa > 0.0 else null
	_despegue = ahora() + pausa


func _cancelar_salto() -> void:
	_despegue = -1.0
	_salto_en_cola = -1.0
	_ultimo_apoyo = -1.0
	_giro_salto_duracion = 0.0
	L.jumpPrep = null


## Tras pulsar saltar cerca (pero no pegado) de algo escalable: avanza hacia ello y lo escala en
## cuanto está a distancia. Se cancela si vas hacia atrás, te caes o tarda demasiado.
func _aproximar_escalada() -> void:
	if _escalada_bloqueada_en_aire:
		if not en_suelo:
			return
		_escalada_bloqueada_en_aire = false
	if _despegue >= 0.0 or (_salto_recto and _salto_sin_parkour):
		return
	# saltando hacia algo escalable: al llegar al borde se agarra y sube (no se choca con la pared)
	if _subir_a == null and not en_suelo and vaulting == null and colgado == null and ahora() - _salto_t < 0.8 and ahora() - _soltado_t > 0.6 and health > 0:
		var va = find_vault(false, true)
		if va != null and start_vault(va):
			return
	# en el aire frente a una cornisa demasiado alta para encaramarse: agarrarse a ella
	if colgado == null and vaulting == null and not en_suelo and health > 0 and stance == 0 and not L.knocked \
			and ahora() - _soltado_t > 0.6 and vel_real.y > -30.0 and not Input.is_physical_key_pressed(KEY_S) and Mando.palanca(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y).y < 0.6:
		var fw := Rbx.flat(Rbx.look(root_cf())).normalized()
		var c := buscar_cornisa(fw)
		if not c.is_empty():
			if stamina < 4.0 and not estamina_infinita:
				notify("Estás demasiado cansado para agarrarte")
			else:
				colgarse(c)
				return
	if _subir_a == null:
		return
	var d: Vector3 = _subir_a.dir
	if health <= 0 or vaulting != null or not en_suelo or stance != 0 or ahora() - _subir_a.t > 0.95 \
			or (move_direction.length() > 0.1 and move_direction.normalized().dot(d) < 0.35):
		_subir_a = null
		return
	move_direction = d
	var v = find_vault()
	if v != null:
		var mismo_borde: bool = v.edge.distance_to(_subir_a.edge) < 0.65
		_subir_a = null
		if mismo_borde:
			start_vault(v)


## ---------------------------------------------------------------- colgarse de una cornisa
## En el aire frente a un muro cuyo borde está al alcance de las manos (más alto de lo que se puede
## encaramar de un salto): se agarra. Colgado: A/D se desplaza por el borde (en las esquinas exteriores
## e interiores la rodea), Espacio/W sube, S/C se suelta. Gasta estamina; sin estamina se suelta.
const COLGAR_ALTO_MIN := 2.4   # borde respecto al centro del cuerpo: entre esto y COLGAR_ALTO_MAX
const COLGAR_ALTO_MAX := 3.9
const COLGAR_BAJO := 3.0       # el centro del cuerpo cuelga 3 studs por debajo del borde
const COLGAR_SEP := 0.8        # separación del centro del cuerpo a la pared
const COLGAR_VEL := 2.6        # studs/s desplazándose de lado
const COLGAR_GASTO := 2.0      # estamina/s colgado quieto
const COLGAR_GASTO_MOV := 5.0  # estamina/s desplazándose
const COLGAR_RAPIDO := 1.9     # con Shift: velocidad x1.9 (y el doble de gasto)


## borde superior de la pared en (punto de la pared w, normal n): devuelve top_y o NAN
func _borde_en(w: Vector3, n: Vector3, y_ref: float, fondo := 0.3) -> float:
	var desde := Vector3(w.x, y_ref + 1.6, w.z) - n * fondo
	if not raycast(Vector3(desde.x, y_ref + 0.2, desde.z) + n * (fondo + 0.3), Vector3(0, 1.4, 0)).is_empty():
		return NAN # hay techo encima del borde: no se puede agarrar
	var top := raycast(desde, Vector3(0, -2.4, 0))
	if top.is_empty() or top.normal.y < 0.7:
		return NAN
	return top.position.y


func buscar_cornisa(dir_h: Vector3) -> Dictionary:
	if dir_h.length() < 0.1:
		return {}
	var c := global_position
	for hgt in [2.6, 1.9, 1.2]:
		# solo pegado a la pared (si no, el cuerpo "volaba" hasta ella)
		var w := raycast(c + Vector3(0, hgt, 0), dir_h * 1.6)
		if w.is_empty() or absf(w.normal.y) > 0.3:
			continue
		var n := Rbx.flat(w.normal).normalized()
		if dir_h.dot(-n) < 0.5:
			continue
		var top_y := _borde_en(w.position, n, c.y + 2.6)
		if is_nan(top_y) or top_y < c.y + COLGAR_ALTO_MIN:
			top_y = _borde_en(w.position, n, c.y + 2.6, 0.12)
		if is_nan(top_y):
			continue
		var rel := top_y - c.y
		if rel < COLGAR_ALTO_MIN or rel > COLGAR_ALTO_MAX:
			continue
		return {"edge": Vector3(w.position.x, top_y, w.position.z), "n": n, "top": top_y}
	return {}


func colgarse(c: Dictionary) -> void:
	_cancelar_salto()
	colgado = {"edge": c.edge, "n": c.n, "top": c.top, "ph": 0.0, "mv": 0.0, "rapido": false, "giro": null, "t0": ahora(),
		"desde": global_position}
	vaulting = null
	L.vault = null
	_subir_a = null
	air_vel = null
	_move_override = null
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	_set_estado("Physics")
	Efectos.sonido(self, "LedgeGrip", c.edge, 0.54)
	Ruido.emitir(self, c.edge, C.RUIDO.Colgarse, Ruido.SORTEAR, self)
	if not estamina_infinita:
		stamina = maxf(0.0, stamina - 3.0)
	# las manos hacen falta: se guarda el arma (y se vuelve a sacar al subir o al soltarse)
	arsenal.recordar_para_trepar()
	arsenal.guardar_ya()
	shake = minf(1.0, shake + 0.25)


func _pos_colgado(edge: Vector3, n: Vector3) -> Vector3:
	return edge + n * COLGAR_SEP + Vector3(0, -COLGAR_BAJO, 0)


func soltar_cornisa(msg := "") -> void:
	if colgado == null:
		return
	var n: Vector3 = colgado.n
	_escalada_bloqueada_en_aire = true
	colgado = null
	L.hang = null
	collision_layer = 1
	collision_mask = 1 | 4 | Ragdoll.CAPA
	_soltado_t = ahora()
	Efectos.sonido(self, "Cloth", global_position, 0.30)
	velocity = n * 2.5
	vel_real = velocity
	_set_estado("Freefall")
	en_suelo = false
	arsenal.sacar_tras_trepar()
	if msg != "":
		notify(msg)


func trepar_cornisa() -> void:
	if colgado == null or colgado.giro != null:
		return
	var edge: Vector3 = colgado.edge
	var n: Vector3 = colgado.n
	var d := -n
	# Una cornisa puede ser el remate de un pretil. Las manos pasan sobre
	# ese borde y los pies aterrizan en la cubierta, un poco más abajo.
	var altura_borde: float = colgado.top
	var stand := edge + d * 1.05
	var inicio_sonda := Vector3(stand.x, altura_borde + 0.6, stand.z)
	var flo := raycast(inicio_sonda, Vector3.DOWN * 3.8)
	if not flo.is_empty() and altura_borde - flo.position.y > 0.25:
		stand = edge + d * (1.85 if altura_borde - flo.position.y > 1.15 else 1.48)
		flo = raycast(stand + Vector3.UP * 0.6, Vector3.DOWN * 3.8)
	if flo.is_empty() or flo.normal.y < 0.7 or flo.position.y > altura_borde + 0.10 or not raycast(
			flo.position + Vector3.UP * 0.1, Vector3.UP * (C.STANCE[0].Center + 2.4)).is_empty():
		notify("No hay sitio para subir")
		return
	var feet_y := global_position.y - C.STANCE[0].Center
	var v := {"kind": "mantle", "edge": Vector3(edge.x, altura_borde, edge.z), "dir": d,
		"topY": altura_borde, "landY": flo.position.y, "h": altura_borde - feet_y, "feetY": feet_y}
	v.desde_agarre = L.hang
	v.pEnd = Vector3(stand.x, flo.position.y + C.STANCE[0].Center, stand.z)
	if start_vault(v):
		colgado = null
		L.hang = null


## GIRO EN UNA ESQUINA, como una persona: la mano que va delante se estira y agarra la otra cara,
## el cuerpo se acerca a la esquina, gira alrededor de ella (exterior) o en el sitio (interior)
## colgando de las dos manos, y la mano de atrás la sigue al final.
##   e0, n0: borde y normal de la cara actual · e1, n1: borde y normal de la cara nueva
##   c: punto de la esquina a la altura del borde · a: dirección del movimiento · lado: +1 der / -1 izq
func _nuevo_giro(tipo: String, e0: Vector3, n0: Vector3, e1: Vector3, n1: Vector3, c: Vector3, a: Vector3, lado: float) -> Dictionary:
	var r0 := (-n0).cross(Vector3.UP).normalized()
	var r1 := (-n1).cross(Vector3.UP).normalized()
	var g := {"tipo": tipo, "t0": ahora(), "dur": 1.1 if tipo == "exterior" else 0.95, "lado": lado,
		"e0": e0, "n0": n0, "e1": e1, "n1": n1, "c": c, "a": a,
		"ang": n0.signed_angle_to(n1, Vector3.UP), "cuerpo0": _pos_colgado(e0, n0)}
	var up := Vector3(0, 0.12, 0)
	# muñecas: [inicio, agarre junto a la esquina, final] (en el borde, la mano sobre la cornisa)
	g.lead0 = e0 + r0 * (lado * 0.58) + n0 * 0.06 + up
	g.trail0 = e0 - r0 * (lado * 0.58) + n0 * 0.06 + up
	g.lead2 = e1 + r1 * (lado * 0.58) + n1 * 0.06 + up
	g.trail2 = e1 - r1 * (lado * 0.58) + n1 * 0.06 + up
	if tipo == "exterior":
		# la mano de delante agarra la cara nueva justo pasada la esquina; la de atrás se acerca a ella
		g.lead1 = c - n0 * 0.45 + n1 * 0.06 + up
		g.trail1 = c - a * 0.4 + n0 * 0.06 + up
		g.cuerpo1 = c + n0 * COLGAR_SEP + Vector3(0, -COLGAR_BAJO, 0)
		g.cuerpo2 = c + n1 * COLGAR_SEP + Vector3(0, -COLGAR_BAJO, 0)
	else:
		# esquina interior: la mano de delante pasa a la pared de enfrente, el cuerpo queda en diagonal
		g.lead1 = c - a * 0.06 + n0 * 0.45 + up
		g.trail1 = c - a * 0.45 + n0 * 0.06 + up
		g.cuerpo1 = c - a * COLGAR_SEP + n0 * COLGAR_SEP + Vector3(0, -COLGAR_BAJO, 0)
		g.cuerpo2 = g.cuerpo1
	g.cuerpo3 = _pos_colgado(e1, n1)
	return g


## mueve una mano de p a q durante [t0, t1] levantándola un poco a mitad del recorrido
static func _mano(p: Vector3, q: Vector3, u: float, t0: float, t1: float) -> Vector3:
	var k := Rbx.smooth((u - t0) / (t1 - t0))
	return p.lerp(q, k) + Vector3(0, sin(PI * k) * 0.3, 0)


## devuelve [posición del cuerpo, normal a la que mira, {L, R} manos, u]
func _paso_giro(g: Dictionary, _dt: float) -> Array:
	var u := clampf((ahora() - float(g.t0)) / float(g.dur), 0.0, 1.0)
	var cuerpo: Vector3
	var cara: Vector3
	var lead: Vector3
	var trail: Vector3
	if g.tipo == "exterior":
		# A: mano delantera rodea la esquina y el cuerpo se pone frente a ella
		# B: el cuerpo gira alrededor de la esquina (arco) colgando de las dos manos
		# C: la mano de atrás pasa a la cara nueva y el cuerpo se coloca
		var kA := Rbx.smooth(u / 0.32)
		var kB := Rbx.smooth((u - 0.3) / 0.42)
		var kC := Rbx.smooth((u - 0.7) / 0.3)
		cara = (g.n0 as Vector3).rotated(Vector3.UP, float(g.ang) * kB)
		if u < 0.3:
			cuerpo = (g.cuerpo0 as Vector3).lerp(g.cuerpo1, kA)
		elif u < 0.72:
			cuerpo = (g.c as Vector3) + cara * COLGAR_SEP + Vector3(0, -COLGAR_BAJO, 0)
		else:
			cuerpo = (g.cuerpo2 as Vector3).lerp(g.cuerpo3, kC)
		lead = _mano(g.lead0, g.lead1, u, 0.0, 0.3)
		if u > 0.75:
			lead = (g.lead1 as Vector3).lerp(g.lead2, kC)
		trail = _mano(g.trail0, g.trail1, u, 0.08, 0.32)
		if u > 0.5:
			trail = _mano(g.trail1, g.trail2, u, 0.55, 0.92)
	else:
		# A: el cuerpo se arrima a la esquina y la mano delantera agarra la pared de enfrente
		# B: el cuerpo gira en el sitio (en diagonal) · C: se coloca frente a la pared nueva
		var kA := Rbx.smooth(u / 0.4)
		var kB := Rbx.smooth((u - 0.3) / 0.4)
		var kC := Rbx.smooth((u - 0.62) / 0.38)
		cara = (g.n0 as Vector3).rotated(Vector3.UP, float(g.ang) * kB)
		cuerpo = (g.cuerpo0 as Vector3).lerp(g.cuerpo1, kA)
		if u > 0.62:
			cuerpo = (g.cuerpo1 as Vector3).lerp(g.cuerpo3, kC)
		lead = _mano(g.lead0, g.lead1, u, 0.0, 0.32)
		if u > 0.62:
			lead = (g.lead1 as Vector3).lerp(g.lead2, kC)
		trail = _mano(g.trail0, g.trail1, u, 0.1, 0.4)
		if u > 0.5:
			trail = _mano(g.trail1, g.trail2, u, 0.55, 0.92)
	var lado: float = g.lado
	# cada mano se orienta según la cara de la pared en la que está apoyada
	var n_lead: Vector3 = g.n0 if u < 0.15 else g.n1
	var n_trail: Vector3 = g.n0 if u < 0.7 else g.n1
	var ml := [lead, n_lead]
	var mt := [trail, n_trail]
	var manos := {"R": ml, "L": mt} if lado > 0 else {"L": ml, "R": mt}
	return [cuerpo, cara, manos, u]


## un paso por el borde: devuelve el nuevo punto del borde (o null si la pared no sigue)
func _seguir_borde(edge: Vector3, n: Vector3, top: float) -> Variant:
	var w := raycast(edge + n * 1.2 + Vector3(0, -0.09, 0), -n * 2.0)
	if w.is_empty() or (w.normal as Vector3).dot(n) < 0.8:
		return null
	var t := _borde_en(w.position, n, top, 0.12)
	if is_nan(t) or absf(t - top) > 0.8:
		return null
	return Vector3(w.position.x, t, w.position.z)


func step_colgado(dt: float) -> void:
	var cg: Dictionary = colgado
	aiming = false
	firing = false
	var n: Vector3 = cg.n
	var edge: Vector3 = cg.edge
	var lat := 0.0
	if cg.giro == null and free_mouse == false:
		if Input.is_physical_key_pressed(KEY_D): lat += 1.0
		if Input.is_physical_key_pressed(KEY_A): lat -= 1.0
		var palanca := Mando.palanca(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		lat = clampf(lat + palanca.x, -1.0, 1.0)
		var quiere_subir := Input.is_physical_key_pressed(KEY_W) or palanca.y < -0.6
		if quiere_subir and not cg.get("intento_subida", false):
			cg.intento_subida = true
			trepar_cornisa()
			if colgado == null:
				return
		elif not quiere_subir:
			cg.intento_subida = false
		if Input.is_physical_key_pressed(KEY_S) or palanca.y > 0.6:
			soltar_cornisa()
			return
	# La mano guía cambia de lado después de frenar. Conservar el alcance
	# completo del sondeo de esquinas incluso al inclinar poco la palanca.
	cg.desplazamiento = move_toward(float(cg.get("desplazamiento", 0.0)), lat, 9.5 * dt)
	lat = cg.desplazamiento
	var manos = null
	var cuerpo = null   # posición del cuerpo forzada (durante los giros)
	var cara := n       # hacia dónde mira el cuerpo (la normal de la pared que tiene delante)
	if cg.giro != null:
		cg.desplazamiento = 0.0
		var g: Dictionary = cg.giro
		var r_ = _paso_giro(g, dt)
		cuerpo = r_[0]
		cara = r_[1]
		manos = r_[2]
		cg.mv = 0.0
		cg.n = cara
		cg.edge = (cuerpo as Vector3) - cara * COLGAR_SEP + Vector3(0, COLGAR_BAJO, 0)
		if float(r_[3]) >= 1.0:
			cg.edge = g.e1
			cg.n = g.n1
			cg.top = (g.e1 as Vector3).y
			cg.giro = null
			cuerpo = null
			manos = null
			cara = g.n1
	elif lat != 0.0:
		var r := (-n).cross(Vector3.UP).normalized()
		var a := r * signf(lat)
		# con Shift se desplaza más rápido (y gasta más estamina)
		cg.rapido = (Input.is_physical_key_pressed(KEY_SHIFT) or _correr_mando) and stamina > 0.0
		var paso := COLGAR_VEL * (COLGAR_RAPIDO if cg.rapido else 1.0) * absf(lat) * dt
		# ¿esquina interior? (otra pared justo delante, en la dirección del movimiento)
		var wi := raycast(edge + n * 0.6 + Vector3(0, -0.4, 0), a * 1.0)
		var giro_i := false
		if not wi.is_empty() and (wi.normal as Vector3).dot(-a) > 0.8:
			var nn := Rbx.flat(wi.normal).normalized()
			var to_e: Vector3 = (wi.position as Vector3) + n * 0.25
			var t2 := _borde_en(to_e, nn, cg.top)
			cg.mv = 0.0
			giro_i = true
			if not is_nan(t2) and absf(t2 - cg.top) < 0.8:
				var ci := Vector3((wi.position as Vector3).x, cg.top, (wi.position as Vector3).z) - n * 0.6
				cg.giro = _nuevo_giro("interior", edge, n, Vector3(to_e.x, t2, to_e.z), nn, ci, a, signf(lat))
		if not giro_i:
			var sig = _seguir_borde(edge + a * (paso + 0.75), n, cg.top)
			if sig != null:
				var ahora_e = _seguir_borde(edge + a * paso, n, cg.top)
				if ahora_e != null:
					cg.edge = ahora_e
					cg.top = (ahora_e as Vector3).y
				cg.mv = lat
				cg.ph += lat * dt * 6.0 * (COLGAR_RAPIDO if cg.rapido else 1.0)
			else:
				cg.mv = 0.0
				# ¿esquina exterior? (la pared se acaba y gira hacia dentro)
				var q := edge + a * 1.6 - n * 0.6 + Vector3(0, -0.4, 0)
				var we := raycast(q, -a * 2.0)
				if not we.is_empty() and (we.normal as Vector3).dot(a) > 0.8:
					var to_e2: Vector3 = (we.position as Vector3) - n * 0.25
					var t3 := _borde_en(to_e2, a, cg.top)
					if not is_nan(t3) and absf(t3 - cg.top) < 0.8:
						var ce := Vector3((we.position as Vector3).x, cg.top, (we.position as Vector3).z) + n * 0.6
						cg.giro = _nuevo_giro("exterior", edge, n, Vector3(to_e2.x, t3, to_e2.z), a, ce, a, signf(lat))
	else:
		cg.mv = 0.0
	# estamina
	if not estamina_infinita:
		var gasto := COLGAR_GASTO_MOV if (absf(float(cg.mv)) > 0.1 or cg.giro != null) else COLGAR_GASTO
		if cg.get("rapido", false) and absf(float(cg.mv)) > 0.1:
			gasto *= 2.0
		stamina = maxf(0.0, stamina - gasto * dt)
		if stamina <= 0.0:
			soltar_cornisa("Te has quedado sin fuerzas")
			return
	# colocar el cuerpo (con un tirón suave al agarrarse)
	var obj: Vector3 = cuerpo if cuerpo != null else _pos_colgado(cg.edge, cg.n)
	# el cuerpo no va clavado: al desplazarse se queda un poco atrás de las manos y se balancea;
	# quieto, sube y baja un poco con la respiración
	var r_c := (-(cg.n as Vector3)).cross(Vector3.UP).normalized()
	cg.lag = Rbx.damp(float(cg.get("lag", 0.0)), -float(cg.mv) * 0.22, 5.0, dt)
	obj += r_c * float(cg.lag) + Vector3(0, sin(ahora() * 2.6) * 0.035, 0)
	var ag := Rbx.smooth(clampf((ahora() - float(cg.t0)) / 0.25, 0.0, 1.0))
	var pos: Vector3 = (cg.desde as Vector3).lerp(obj, ag)
	var prev := global_position
	global_transform = Rbx.look_at(pos, pos - cara)
	# leve péndulo de lado (más al desplazarse) y algo inclinado hacia la pared
	var balanceo := sin(ahora() * 1.1) * 0.03 + float(cg.lag) * 0.35
	global_transform.basis = global_transform.basis * Basis(Vector3(0, 0, 1), balanceo) * Basis(Vector3(1, 0, 0), -0.05)
	yaw = Rbx.wrap_a(yaw) # la cámara es libre
	vel_real = (pos - prev) / maxf(dt, 1.0 / 240)
	velocity = Vector3.ZERO
	en_suelo = false
	L.hang = {"edge": cg.edge, "n": cg.n, "top": cg.top, "mv": cg.mv, "ph": cg.ph, "giro": cg.giro != null, "manos": manos}


## ---------------------------------------------------------------- bucle principal
func _physics_process(dt: float) -> void:
	if _mouse_delta != Vector2.ZERO:
		_consumir_giro(0.0)
	_gatillos_mando()
	reloj += dt
	duelo.paso(self)
	if moto != null or ragdoll != null or health <= 0 or stance != 0 or levantando_moto != null:
		_cancelar_salto()
	if ragdoll != null:
		arsenal.cancelar_mochila()
		# en el suelo / por los aires: el cuerpo lo lleva la física (Ragdoll); el jugador solo lo sigue
		_paso_ragdoll(dt)
		_paso_salud(dt)
		return
	if moto != null:
		_paso_moto(dt)
		if moto != null:
			arsenal.actualizar(dt)
			_paso_salud(dt)
			return
	move_direction = _leer_movimiento() if health > 0 else Vector3.ZERO
	if duelo.anclado():
		move_direction = duelo.desplazar(self, move_direction)
	if health > 0:
		_corregir_postura_agua()
	if levantando_moto != null:
		_paso_levantar()
	if en_suelo and estado == "Running":
		_ultimo_apoyo = ahora()
		# El contacto se resolvió al final del paso físico anterior.
		if _salto_en_cola >= ahora() - dt:
			_salto_en_cola = -1.0
			jump_or_vault()
	_aproximar_escalada()
	arsenal.dirigir()
	var en_recorrido := vaulting != null
	update_character(dt)
	if levantando_moto != null:
		rotation.y = lerp_angle(float(levantando_moto.desde), float(levantando_moto.giro), Rbx.smooth((reloj - float(levantando_moto.t0)) / LEVANTAR_AGARRE))
	arsenal.actualizar(dt)
	# El último tramo ya integró el desplazamiento de este paso físico.
	if not (en_recorrido and vaulting == null and en_suelo):
		humanoid_step(dt)
	_paso_salud(dt)


func _process(dt: float) -> void:
	update_camera(minf(dt, 0.1))
	_update_hud()
	var vivo := health > 0.0
	var dolor := 1.0 - smoothstep(0.0, 0.55, reloj - _danio_t)
	var esfuerzo := maxf(fatiga, 0.45 if L.sprinting else 0.0)
	var tension := maxf(dolor, 0.74 if aiming else (0.65 if arsenal.cc.accion != null else esfuerzo * 0.55))
	var aliento := (0.62 + 0.38 * sin(reloj * lerpf(3.2, 8.0, esfuerzo))) * esfuerzo
	var boca := maxf(aliento * 0.75, dolor * 0.85)
	rig.rostro.actualizar(dt, tension if vivo else 0.0, boca if vivo else 0.18, dolor * 0.55 if vivo else 0.86, vivo)


## ---------------------------------------------------------------- teletransporte (menú de trucos)
var invencible := false # truco: no recibe daño


## pone al jugador de pie en "pies" (studs) mirando hacia "giro"; suelta la cornisa o el salto en curso
func teletransportar(pies: Vector3, giro: float) -> void:
	duelo.soltar()
	_cancelar_levantar_moto()
	if ragdoll != null:
		ragdoll.terminar(0.0)
		ragdoll = null
		L.knocked = false
		collision_layer = 1
		collision_mask = 1 | 4 | Ragdoll.CAPA
	if moto != null:
		bajar_moto(true)
	if colgado != null:
		soltar_cornisa()
	if vaulting != null:
		vaulting = null
		L.vault = null
	_subir_a = null
	collision_layer = 1
	collision_mask = 1 | 4 | Ragdoll.CAPA
	_cancelar_salto()
	_vel_inercia = Vector3.ZERO
	air_vel = null
	global_position = pies + Vector3(0, center_cur + 0.1, 0)
	velocity = Vector3.ZERO
	vel_real = Vector3.ZERO
	cur_move = 0.0
	yaw = giro
	rotation.y = giro
	reset_physics_interpolation()
	pitch = -0.12
	cam_pivot = null
	var an := get_node_or_null("Animador") as Animador
	if an:
		an.replant = true


## ---------------------------------------------------------------- daño, vida y muerte
## (de momento solo hacen daño los zombis; ver docs/RUIDO_Y_ZOMBIS.md)
const MUERTE_REINICIO := 4.0 # s desde que muere hasta que se reinicia el nivel
var _danio_t := -99.0
var _pierna_herida_hasta := -1.0
var _brazo_herido_hasta := -1.0
var _pieza_ultimo_golpe := "UpperTorso"


static func pieza_cercana(rig_golpeado: RigPersonaje, punto: Vector3) -> String:
	var pieza := "UpperTorso"
	var minimo := INF
	for nombre in rig_golpeado.P:
		var parte: Node3D = rig_golpeado.P[nombre]
		var tam: Vector3 = parte.get_meta("size", Vector3.ONE)
		var local := parte.to_local(punto)
		var exceso := (local.abs() - tam * 0.5).max(Vector3.ZERO)
		var distancia := exceso.length_squared() + local.length_squared() * 0.05
		if distancia < minimo:
			minimo = distancia
			pieza = nombre
	return pieza


func recibir_impacto_local(cantidad: float, desde: Vector3, punto: Vector3) -> void:
	recibir_danio(cantidad, desde, pieza_cercana(rig, punto), punto)

var _muerte_t := -1.0
var _reiniciando := false


func _muerte_con_resumen() -> bool:
	var escena := get_tree().current_scene
	return escena != null and str(escena.scene_file_path).ends_with("barrio_canal.tscn")


## recibe un golpe de cantidad puntos desde la posición "desde" (para el empujón y la reacción)
func recibir_danio(cantidad: float, desde: Vector3 = Vector3.ZERO, pieza := "UpperTorso", punto := Vector3.INF) -> void:
	if health <= 0.0 or cantidad <= 0.0 or invencible:
		return
	# bloqueando de frente (Arsenal.cc_bloquear): pasa solo una parte; parado a tiempo, nada
	var parte := arsenal.cc_bloquear(cantidad, desde) if arsenal != null else 1.0
	if desde != Vector3.ZERO and is_equal_approx(parte, 1.0):
		Efectos.sonido(self, "Punch", global_position + Vector3.UP, 0.9)
	var bloqueado := parte < 1.0
	if parte <= 0.0:
		var an0 := get_node_or_null("Animador") as Animador
		if an0 and not an0.S.is_empty():
			(an0.S.hitPitch as Rbx.Muelle).impulse(-1.5)
		return
	cantidad *= parte
	_pieza_ultimo_golpe = pieza
	if pieza == "Head":
		cantidad *= 1.55
	elif "Leg" in pieza or "Foot" in pieza:
		cantidad *= 0.8
		_pierna_herida_hasta = reloj + clampf(cantidad * 0.4, 2.0, 9.0)
	elif "Arm" in pieza or "Hand" in pieza:
		cantidad *= 0.8
		_brazo_herido_hasta = reloj + clampf(cantidad * 0.3, 1.5, 6.0)
	if punto != Vector3.INF and cantidad >= 7.0 and rig.P.has(pieza):
		var normal := (desde - punto).normalized()
		Efectos.herida(rig.P[pieza], punto, normal, clampf(cantidad / 75.0, 0.12, 0.4), false)
		Efectos.blood_at(self, punto, normal, clampf(cantidad / 35.0, 0.25, 1.2))
	health = maxf(0.0, health - cantidad)
	_danio_t = reloj
	shake = minf(1.0, shake + 0.45)
	if hud_danio:
		var origen = null
		if desde != Vector3.ZERO and Rbx.flat(desde - global_position).length() > 0.6:
			origen = desde
		hud_danio.golpe(cantidad, global_position, origen)
	var dir := Rbx.flat(global_position - desde)
	if dir.length() > 0.01:
		empuje += dir.normalized() * 6.0
		_golpe_dir = dir.normalized()
	if ragdoll != null and dir.length() > 0.01:
		# ya en el suelo: el golpe sacude el cuerpo
		ragdoll.golpe(pieza, dir.normalized() * minf(cantidad * 0.3, 8.0) + Vector3(0, 1, 0))
	elif health > 0.0 and moto == null and ragdoll == null and cantidad >= 15.0 and reloj - _ragdoll_t > DERRIBO_ESPERA \
			and colgado == null and vaulting == null and not bloqueado:
		# un golpe fuerte puede tirarte al suelo (más fácil si ya estás muy herido)
		var prob := 0.12 + (0.3 if health < max_health * 0.35 else 0.0) + clampf((cantidad - 25.0) / 40.0, 0.0, 0.5)
		if randf() < prob:
			var dd := dir.normalized() if dir.length() > 0.01 else -Rbx.look(root_cf())
			ragdoll_iniciar(vel_real, {"comportamiento": "caer", "impulso": dd * (8.0 + cantidad * 0.15) + Vector3(0, 2.5, 0),
				"pieza": pieza, "duracion": 1.4})
	# el cuerpo encaja el golpe (muelles de impacto del animador)
	var an := get_node_or_null("Animador") as Animador
	if an and not an.S.is_empty():
		(an.S.hitPitch as Rbx.Muelle).impulse(-4.0)
		(an.S.hitHead as Rbx.Muelle).impulse(-5.0)
	if health <= 0.0:
		_morir()


func _morir() -> void:
	_muerte_t = reloj
	if moto != null:
		expulsar_moto(moto.vel_h * 0.6 + Vector3(0, 4, 0), 0.0, "muerte")
	_cancelar_levantar_moto()
	if colgado != null:
		soltar_cornisa()
	if vaulting != null:
		# a mitad de un salto de valla: recupera la colisión (el salto la quita) y cae
		vaulting = null
		L.vault = null
		collision_layer = 1
		collision_mask = 1 | 4 | Ragdoll.CAPA
		_set_estado("Freefall")
	firing = false
	aiming = false
	arsenal.guardar_ya()
	# muere con el ragdoll activo: se agarra la herida, le fallan las piernas, cae y se apaga
	if ragdoll != null:
		ragdoll.morir()
	else:
		ragdoll_iniciar(vel_real, {"comportamiento": "morir", "vivo": false, "duracion": -1.0,
			"impulso": _golpe_dir * 9.0 + Vector3(0, 2, 0), "pieza": _pieza_ultimo_golpe})
	# (la pantalla de muerte la pone HudDanio)


## regenera vida si lleva un rato sin recibir daño (ZConfig.PLAYER.RegenDelay / RegenRate); muerto,
## el cuerpo cae y el nivel se reinicia
func _paso_salud(dt: float) -> void:
	if health > 0.0:
		if health < max_health and reloj - _danio_t > C.PLAYER.RegenDelay:
			health = minf(max_health, health + C.PLAYER.RegenRate * dt)
		return
	# (el cuerpo cae con el ragdoll; ver _morir)
	if reloj - _muerte_t > MUERTE_REINICIO and get_tree().current_scene and not _reiniciando:
		if _muerte_con_resumen():
			return
		_reiniciando = true
		get_tree().reload_current_scene()


## Giro con aceleración y frenada, sin saltos al cambiar de dirección.
func _girar_cuerpo_hacia(destino: float, dt: float, rapidez: float) -> void:
	var error := Rbx.wrap_a(destino - rotation.y)
	var objetivo := clampf(error * rapidez, -deg_to_rad(300), deg_to_rad(300))
	_vel_giro_cuerpo = move_toward(_vel_giro_cuerpo, objetivo, deg_to_rad(1200) * dt)
	var paso := _vel_giro_cuerpo * dt
	if paso * error > 0.0 and absf(paso) > absf(error):
		paso = error
		_vel_giro_cuerpo = 0.0
	rotation.y += paso


func update_character(dt: float) -> void:
	if health <= 0:
		if vaulting != null:
			vaulting = null
			L.vault = null
		return
	if vaulting != null:
		if L.knocked:
			vaulting = null
			L.vault = null
		else:
			step_vault(dt)
	if colgado != null:
		step_colgado(dt)

	# Una pulsación nueva de Shift levanta; mantenerlo al tirarse no cancela la caída.
	var shift_postura := (Input.is_physical_key_pressed(KEY_SHIFT) or _correr_mando)
	if shift_postura and not _shift_postura_previo and stance == 2:
		_pedir_levantarse_carrera = true
	_shift_postura_previo = shift_postura
	if not shift_postura:
		_pedir_levantarse_carrera = false
	if _pedir_levantarse_carrera and move_direction.length() > 0.1 and stance == 2 and en_suelo and not L.knocked and not L.gettingUp and ragdoll == null and colgado == null and vaulting == null and levantando_moto == null and arsenal.recogiendo == null:
		if (prone_p <= 0.001 or prone_p >= 0.999) and headroom(5.6):
			var desde_arriba := supine
			set_stance(0)
			if stance == 0:
				_levantarse_carrera_hasta = ahora() + (C.PLAYER.ProneTime if desde_arriba else 0.65)
				_pedir_levantarse_carrera = false
	# estamina y velocidad
	var moving := move_direction.length() > 0.1
	if _apuntar_pedido:
		# La zancada del golpe puede superar momentáneamente el paso normal.
		# No confundir ese impulso con una carrera y perder al rival.
		aiming = _puede_apuntar() and (arsenal.cc.accion != null or arsenal.es_arma_fuego() \
			or Rbx.flat(vel_real).length() <= C.PLAYER.WalkSpeed * 1.1)
	var want_sprint: bool = (Input.is_physical_key_pressed(KEY_SHIFT) or _correr_mando) and moving and not aiming and not _apuntar_pedido and ahora() >= _frenar_combate_hasta and (not firing or arsenal.cfg().get("Slot", "") == "Corta")
	if arsenal.cc.accion != null and arsenal.cc.accion.tipo in ["patada", "pisoton"]:
		want_sprint = false
	# tumbado: Shift = reptar rápido (solo boca abajo y ya tumbado); agachado se corre agachado
	if stance == 2:
		want_sprint = want_sprint and not supine and prone_p > 0.98
	# modo pruebas: estamina infinita (ZConfig.PLAYER.InfiniteStamina)
	if estamina_infinita:
		stamina = C.PLAYER.StaminaMax
		exhausted = false
	if stamina <= 0:
		exhausted = true
	if exhausted and stamina > C.PLAYER.StaminaMax * C.PLAYER.ExhaustRecover:
		exhausted = false
	var sprinting := want_sprint and not exhausted
	if sprinting:
		_carrera_hasta = ahora() + PAUSA_TRAS_CARRERA
	var crouch_sprint := sprinting and stance == 1
	var prone_sprint := sprinting and stance == 2
	# dirección de la carrera respecto a hacia dónde mira el cuerpo: de lado o hacia atrás se va más lento
	var fwd_k := 1.0
	var back_k := 0.0
	var lk := Rbx.look(root_cf())
	var fl := Vector3(lk.x, 0, lk.z)
	if move_direction.length() > 0.1 and fl.length() > 0.1:
		var a := move_direction.normalized().dot(fl.normalized())
		fwd_k = clampf(a, 0, 1)
		back_k = clampf(-a, 0, 1)
	if sprinting:
		var drain: float = C.PLAYER.SprintDrain * (C.PLAYER.CrouchSprintDrain if crouch_sprint else (C.PLAYER.ProneSprintDrain if prone_sprint else 1.0))
		stamina = maxf(0, stamina - drain * dt)
	else:
		stamina = minf(C.PLAYER.StaminaMax, stamina + C.PLAYER.StaminaRegen * dt * (0.6 if moving else 1.0))
	var speed: float
	if prone_sprint:
		speed = C.PLAYER.ProneSprintSpeed
	elif crouch_sprint:
		speed = C.PLAYER.CrouchSprintSpeed
	elif sprinting:
		speed = C.PLAYER.SprintSpeed
	else:
		var paso: float = C.PLAYER.WalkSpeed if stance == 0 else C.PLAYER.StealthSpeed
		speed = (C.PLAYER.AimSpeed if aiming else paso) * C.STANCE[stance].Speed
		# bloqueando o en plena patada / empujón: casi sin moverse (combate cuerpo a cuerpo, Arsenal.cc)
		if arsenal.cc.bloqueo:
			speed *= 0.55
		elif arsenal.cc.accion != null:
			speed *= 0.3
	if sprinting:
		# de frente a tope; de lado ~60 %; hacia atrás ~50 %
		speed *= 0.6 + 0.4 * pow(fwd_k, 1.5) - 0.1 * back_k
		# Pasos tácticos laterales/atrás: no arrastrar la marcha a velocidad de carrera frontal.
		if stance == 0:
			speed = minf(speed, lerpf(C.PLAYER.WalkSpeed * (1.3 - 0.1 * back_k), C.PLAYER.SprintSpeed, pow(fwd_k, 2.0)))
	else:
		speed *= 0.9 + 0.1 * fwd_k - 0.12 * back_k
	# Las diagonales conservan su ritmo. El paso lateral con arma tiene su propia velocidad.
	var marcha_lateral := 0.0
	if moving and stance == 0 and not sprinting and arsenal.armado():
		var lateral := absf(move_direction.normalized().dot(root_cf().basis.x))
		marcha_lateral = smoothstep(0.68, 1.0, lateral)
		var velocidad_lateral := 2.45 if aiming else 3.10
		speed = lerpf(speed, minf(speed, velocidad_lateral), marcha_lateral)
	_marcha_lateral_armada = Rbx.damp(_marcha_lateral_armada, marcha_lateral, 12.0, dt)
	if reloj < _pierna_herida_hasta:
		speed *= 0.62
	# cansancio: por debajo del 40 % de estamina se va notando; agotado, del todo
	var fat_obj := 1.0 if exhausted else clampf((0.4 - stamina / C.PLAYER.StaminaMax) / 0.4, 0.0, 1.0)
	fatiga = Rbx.damp(fatiga, fat_obj, 1.5, dt)
	if sprinting:
		speed *= lerpf(1.0, 0.85, fatiga)
	else:
		speed *= lerpf(1.0, 0.72, fatiga) # andar con fatiga: más lento y pesado
	if ahora() < slow_until:
		speed *= 0.55
	if health / max_health < 0.3:
		speed *= 0.85 # herido: más lento
	# escaleras y cuestas: subiendo se va más despacio (bajando un poco también)
	# pendiente efectiva: la medida del camino (escaleras) o la de la cuesta bajo los pies, la que
	# más pese (la del suelo es instantánea: al entrar en una rampa empinada se nota enseguida)
	var pend_ef := pendiente
	if en_suelo and move_direction.length() > 0.1 and normal_suelo.y < 0.999:
		var md0 := move_direction.normalized()
		var gi := -(normal_suelo.x * md0.x + normal_suelo.z * md0.z) / maxf(normal_suelo.y, 0.3)
		pend_ef = maxf(pendiente, gi) if gi > 0 else minf(pendiente, gi)
	if pend_ef > 0:
		speed *= clampf(1.0 - 0.45 * pend_ef, 0.5, 1.0)
	else:
		speed *= clampf(1.0 + 0.2 * pend_ef, 0.75, 1.0)
	# (2026-11-03) en una escalera se pisa un escalón por paso (corriendo, dos): como mucho ~3,4 pasos por segundo
	# andando y ~4 corriendo (si no, las piernas tendrían que ir a toda velocidad o saltarse escalones)
	var an_esc := get_node_or_null("Animador") as Animador
	if an_esc != null and an_esc.esc_fondo > 0.0 and en_suelo and stance != 2:
		speed = minf(speed, an_esc.esc_fondo * (8.0 if sprinting else 3.4))

	# ladeo (Q izquierda / E derecha, mantener): no se puede corriendo ni tumbado;
	# una pared en ese lado limita cuánto te puedes asomar
	var lean_in := 0.0
	if stance != 2 and not sprinting and not L.knocked and not free_mouse:
		if Input.is_physical_key_pressed(KEY_Q) or (not duelo.anclado() and Mando.pulsado(JOY_BUTTON_DPAD_LEFT)): lean_in -= 1
		if Input.is_physical_key_pressed(KEY_E) or (not duelo.anclado() and Mando.pulsado(JOY_BUTTON_DPAD_RIGHT)): lean_in += 1
	if lean_in != 0:
		var chest := global_position + Vector3(0, 1.2, 0)
		var dir_r := Rbx.right(Rbx.ang(0, yaw, 0)) * lean_in
		var wh := raycast(chest, dir_r * 1.7)
		lean_max = clampf((wh.distance - 0.55) / 1.15, 0, 1) if not wh.is_empty() else 1.0
	else:
		lean_max = 1.0
	var lean_t := lean_in * lean_max
	lean_cur = Rbx.damp(lean_cur, lean_t, 10.0, dt)
	if absf(lean_cur) > 0.2:
		speed *= 0.55 # asomado: te mueves despacio
	# tumbado: reptar hacia delante (hacia la cámara) a velocidad normal; de lado o hacia atrás más lento.
	if stance != 2:
		supine = false
	if stance == 2 and prone_p > 0.98 and move_direction.length() > 0.1:
		var fw := Rbx.look(Rbx.ang(0, yaw, 0))
		var align := maxf(0, fw.dot(move_direction.normalized()))
		speed *= 0.4 + 0.6 * align
		if supine:
			speed *= 0.5
	# durante la transición de cuerpo a tierra no te mueves
	var in_transition := prone_p > 0.001 and prone_p < 0.999
	getup_p = maxf(0.0, getup_p - dt / C.PLAYER.ProneTime * 1.15 * _getup_vel)
	if getup_p <= 0.0:
		_getup_vel = 1.0
		if not _sin_choque_motos.is_empty() and reloj - _ragdoll_t > 1.0:
			for fis in _sin_choque_motos:
				if is_instance_valid(fis) and not _esfera_choca_con(fis, global_position, 1.2):
					remove_collision_exception_with(fis)
			_sin_choque_motos = _sin_choque_motos.filter(func(f): return is_instance_valid(f) and f in get_collision_exceptions())
	if getup_p > 0:
		in_transition = true
	L.gettingUp = getup_p > 0
	# recogiendo algo del suelo: quieto
	if arsenal.recogiendo != null:
		in_transition = true
	if in_transition:
		speed = 0.01
	walk_speed = 0.0 if in_transition else speed
	if en_suelo and profundidad_agua > 0.0:
		walk_speed *= lerpf(1.0, 0.49, smoothstep(0.05, 1.45, profundidad_agua))
	jump_height = C.PLAYER.JumpHeight if (stamina >= C.PLAYER.JumpCost and stance == 0 and not in_transition) else 0.0
	# EN EL AIRE se conserva la inercia: no se puede frenar ni girar en seco (solo un poco de control)
	if (estado == "Freefall" or estado == "Jumping") and vaulting == null and not L.knocked:
		var hv := Vector3(vel_real.x, 0, vel_real.z)
		if air_vel == null:
			air_vel = hv
			air_cap = maxf(hv.length(), 3)
		# chocó con algo (pared): la inercia se pierde
		if hv.length() < (air_vel as Vector3).length() * 0.5:
			air_vel = hv
		if not _salto_recto:
			air_vel += move_direction * C.WORLD.AirControl * dt
		if (air_vel as Vector3).length() > air_cap:
			air_vel = (air_vel as Vector3).normalized() * air_cap
		walk_speed = (air_vel as Vector3).length()
		_move_override = (air_vel as Vector3).normalized() if walk_speed > 0.05 else Vector3.ZERO
	else:
		_salto_recto = false
		air_vel = null
		_move_override = null
	# Z durante carrera: caída rápida y deslizamiento frenado, resuelto por move_and_slide.
	var tumbar_rapido: bool = stance == 2 and ahora() < _tumbar_rapido_hasta and en_suelo and not L.knocked and vaulting == null and ragdoll == null
	if tumbar_rapido:
		var avance_t := clampf(1.0 - (_tumbar_rapido_hasta - ahora()) / 0.45, 0.0, 1.0)
		walk_speed = _vel_tumbar_rapido.length() * (1.0 - smoothstep(0.0, 1.0, avance_t))
		_move_override = _vel_tumbar_rapido.normalized()
		jump_height = 0.0
	# Dar los primeros pasos al terminar de incorporarse, antes de acelerar a carrera.
	if stance == 0 and ahora() < _levantarse_carrera_hasta and prone_p < 0.3 and getup_p <= 0.0 and en_suelo:
		walk_speed = C.PLAYER.WalkSpeed * (1.0 - smoothstep(0.0, 0.3, prone_p))
		cur_move = walk_speed
		_move_override = move_direction
	# altura del cuerpo según la postura. Tumbarse avanza a ritmo constante (fases de la animación)
	var p_t := 1.0 if stance == 2 else 0.0
	var tiempo_tumbar: float = 0.4 if tumbar_rapido else C.PLAYER.ProneTime
	if stance == 0 and ahora() < _levantarse_carrera_hasta and L.levanta_arriba == null:
		tiempo_tumbar = 0.6
	prone_p = prone_p + clampf(p_t - prone_p, -dt / tiempo_tumbar, dt / tiempo_tumbar)
	var base_c: float = C.STANCE[1 if stance == 2 else stance].Center
	non_prone_c = Rbx.damp(non_prone_c, base_c, 3.5, dt)
	var sp := smooth01(maxf(prone_p, getup_p))
	center_cur = non_prone_c + (C.STANCE[2].Center - non_prone_c) * sp
	# cápsula baja al tumbarse: cabe por debajo de un coche
	root_size = PRONE_SIZE if center_cur < 1.3 else STAND_SIZE
	hip_height = maxf(0.05, center_cur - root_size.y / 2)
	_actualizar_formas()

	# orientación
	if not L.knocked and vaulting == null and colgado == null:
		var cy := Rbx.yaw_of(root_cf())
		if stance == 2:
			# cuerpo a tierra (como Ghost Recon): el cuerpo SIEMPRE sigue a la cámara
			#  · boca abajo: la cabeza apunta hacia donde mira la cámara
			#  · si miras hacia atrás (>115°) o hacia arriba: rueda y queda boca arriba
			#  · si vuelves a mirar al frente y abajo: rueda de nuevo boca abajo
			var rel_head := Rbx.wrap_a(yaw - cy)
			var target_yaw = null
			if prone_p > 0.98:
				if not supine and (absf(rel_head) > deg_to_rad(115) or pitch > 0.62):
					supine = true
					roll_side = 1.0 if rel_head >= 0 else -1.0
				elif supine and absf(rel_head) < deg_to_rad(65) and pitch < 0.3:
					supine = false
					roll_side = 1.0 if rel_head >= 0 else -1.0
				if not supine:
					target_yaw = yaw
				elif absf(rel_head) > deg_to_rad(90):
					target_yaw = yaw + PI # boca arriba: los pies hacia la mira
			if target_yaw != null:
				var diff := Rbx.wrap_a(target_yaw - cy)
				var dz := deg_to_rad(4)
				var excess := (diff - signf(diff) * dz) if absf(diff) > dz else 0.0
				# giro con peso: acelera y frena suavemente
				var want_rate := clampf(excess * 5, -deg_to_rad(150), deg_to_rad(150))
				prone_turn_rate = prone_turn_rate + (want_rate - prone_turn_rate) * minf(1, dt * 7)
				var step := prone_turn_rate * dt
				if absf(step) > 1e-5:
					rotation = Vector3(0, cy + step, 0)
		elif _giro_salto_duracion > 0.0 and en_suelo and ahora() - jump_prep_t < _giro_salto_duracion:
			var giro := smooth01((ahora() - jump_prep_t) / _giro_salto_duracion)
			rotation.y = lerp_angle(_giro_salto_desde, _giro_salto_hasta, giro)
		elif arsenal.recogiendo != null:
			# recogiendo: el cuerpo se gira hacia lo que coge (lo deja un poco del lado de la mano)
			var rp: Vector3 = arsenal.recogiendo.pos
			var dv := Rbx.flat(rp - global_position)
			if dv.length() > 0.3:
				var lado_m := 0.35 if arsenal.recogiendo.mano == "R" else -0.35
				var ty := atan2(-dv.x, -dv.z) + lado_m
				rotation = Vector3(0, cy + Rbx.wrap_a(ty - cy) * minf(1, dt * 8), 0)
		elif arsenal.cc.accion != null:
			# No redirigir un puño que ya salió, aunque se cambie de rival.
			var objetivo := arsenal.impacto.rumbo_preparacion(reloj)
			if is_finite(objetivo):
				_girar_cuerpo_hacia(objetivo, dt, 16.0)
			else:
				_vel_giro_cuerpo = 0.0
		elif duelo.anclado():
			_girar_cuerpo_hacia(duelo.rumbo(self), dt, 10.0)
		elif (not sprinting or _salto_recto) and (aiming or arsenal.armado()):
			# Con el arma en mano, el torso sigue la mira también durante el salto.
			var yaw_apuntado := _rumbo_guardia()
			var diff2 := Rbx.wrap_a(yaw_apuntado - cy)
			var margen := deg_to_rad(4.0) if arsenal.cfg().get("Slot", "") == "Larga" and (aiming or firing) else 0.0
			_girar_cuerpo_hacia(yaw_apuntado - signf(diff2) * minf(absf(diff2), margen), dt, 9.0 if aiming else 6.0)
		elif not _salto_recto:
			# sin arma o corriendo: el cuerpo sigue el movimiento; los pies tienen tiempo de dar
			# sus pasos y las piernas no se cruzan al machacar WASD
			var md := move_direction
			if md.length() > 0.1 and getup_p <= 0:
				var ty := atan2(-md.x, -md.z)
				_girar_cuerpo_hacia(ty, dt, 10.0)

	# estado para el sistema de animación
	L.pitch = pitch
	L.aiming = aiming and vaulting == null
	L.firing = firing and vaulting == null
	L.stamina = stamina / C.PLAYER.StaminaMax
	L.exhausted = exhausted
	L.fatigue = fatiga
	L.sprinting = sprinting
	L.stance = stance
	L.stanceT = stance_change_t
	L.stanceFrom = stance_from
	L.proneP = prone_p
	L.yaw = rotation.y if duelo.anclado() or (sprinting and not firing) else yaw
	L.supine = supine
	if L.levanta_arriba != null and (stance == 2 or prone_p <= 0.001):
		L.levanta_arriba = null
	L.rollSide = roll_side
	L.lean = lean_cur


## Formas de colisión: el tronco (HumanoidRootPart) y una caja para las piernas que impide
## subir andando a lo que sea más alto que PASO_MAX (eso se sortea con Espacio).
## De pie o agachado el cuerpo choca como una cápsula que cubre pecho, brazos y mochila (con la
## caja estrecha de Roblox medio cuerpo se metía en las paredes); tumbado, la caja baja de Roblox.
var _capsula: CapsuleShape3D
var _caja_tumbado: BoxShape3D
var _cil_piernas: CylinderShape3D
const RADIO_CUERPO := 0.85
const CABEZA_ALTO := 2.45 # coronilla de pie, sobre el centro del cuerpo (studs)
var _caja_cabeza: BoxShape3D
var forma_cabeza: CollisionShape3D


func _actualizar_formas() -> void:
	if _capsula == null:
		_capsula = CapsuleShape3D.new()
		_capsula.radius = RADIO_CUERPO
		_capsula.height = maxf(STAND_SIZE.y + 0.7, RADIO_CUERPO * 2.0)
		_caja_tumbado = BoxShape3D.new()
		_caja_tumbado.size = PRONE_SIZE
		_cil_piernas = CylinderShape3D.new()
		_cil_piernas.radius = 0.7
		forma_piernas.shape = _cil_piernas
	var prone_shape := root_size.y < STAND_SIZE.y - 0.01
	var want: Shape3D = _capsula
	if prone_shape:
		want = _caja_tumbado
	if forma_cuerpo.shape != want:
		forma_cuerpo.shape = want
	var centro_cuerpo := Vector3.ZERO if prone_shape else Vector3(0, 0.35, 0)
	if forma_cuerpo.position != centro_cuerpo:
		forma_cuerpo.position = centro_cuerpo
	# cabeza (solo de pie): una caja de techo plano entre lo alto de la cápsula y la coronilla. La
	# cápsula llega a los hombros; sin esto la cabeza atravesaba los techos bajos (túneles) y la
	# cápsula, redondeada arriba, se colaba por debajo del borde
	if _caja_cabeza == null:
		_caja_cabeza = BoxShape3D.new()
		_caja_cabeza.size = Vector3(0.9, CABEZA_ALTO - 1.25, 0.9)
		forma_cabeza = CollisionShape3D.new()
		forma_cabeza.name = "FormaCabeza"
		forma_cabeza.shape = _caja_cabeza
		forma_cabeza.position = Vector3(0, (1.25 + CABEZA_ALTO) * 0.5, 0)
		add_child(forma_cabeza)
	var esconder_cabeza := prone_shape or stance != 0 or getup_p > 0.001
	if forma_cabeza.disabled != esconder_cabeza:
		forma_cabeza.disabled = esconder_cabeza
	var top := -root_size.y / 2
	var bottom := -center_cur + PASO_MAX
	var altura_piernas := top - bottom
	var esconder_piernas := altura_piernas <= 0.1
	if forma_piernas.disabled != esconder_piernas:
		forma_piernas.disabled = esconder_piernas
	if not esconder_piernas:
		# En reposo las dimensiones son constantes. Actualizar solo en
		# transiciones evita volver a enviar al servidor de física la misma forma.
		if not is_equal_approx(_cil_piernas.height, altura_piernas):
			_cil_piernas.height = altura_piernas
		var centro_piernas := Vector3(0, (top + bottom) * 0.5, 0)
		if not forma_piernas.position.is_equal_approx(centro_piernas):
			forma_piernas.position = centro_piernas



## ---------------------------------------------------------------- Humanoid (física del cuerpo)
func _set_estado(n: String) -> void:
	if n == estado:
		return
	estado = n
	estado_cambiado.emit(n)


func _sondear_suelo(largo: float) -> Dictionary:
	# el suelo es el que hay justo debajo del centro del cuerpo. Si el centro ya pasó el borde de
	# algo alto (debajo no hay suelo cerca), NO cuenta el suelo de alrededor: el cuerpo cae.
	# Solo si el centro está sobre una superficie muy inclinada se usan los rayos de alrededor.
	var c := raycast(global_position, Vector3(0, -largo, 0))
	if not c.is_empty() and c.normal.y >= 0.3:
		return c
	if c.is_empty():
		return {}
	var best := {}
	var b := Basis(Vector3.UP, rotation.y)
	for off in [Vector3(0.5, 0, 0.25), Vector3(-0.5, 0, 0.25), Vector3(0.5, 0, -0.25), Vector3(-0.5, 0, -0.25)]:
		var o: Vector3 = global_position + b * off
		var r := raycast(o, Vector3(0, -largo, 0))
		if r.is_empty() or r.normal.y < 0.3:
			continue
		if best.is_empty() or r.position.y > best.position.y:
			best = r
	return best


func humanoid_step(dt: float) -> void:
	if estado == "Physics":
		en_suelo = false
		# (2026-11-03) la inercia sigue a la velocidad real mientras se sortea o se trepa: antes se quedaba con la
		# de antes de trepar y, al terminar, el personaje salía disparado hacia delante (y la cámara con él)
		_vel_inercia = Rbx.flat(vel_real)
		return
	var g: float = C.WORLD.Gravity
	var v := velocity
	var mov: Vector3 = move_direction if _move_override == null else _move_override
	var horiz := mov * walk_speed
	if estado == "Running" and _move_override == null and vaulting == null and colgado == null:
		# Solo frenar la componente que entra en la pared. Permite deslizarse
		# junto a una fachada manteniendo la velocidad paralela al muro.
		if horiz.length_squared() > 0.01 and stance != 2:
			var alcance := RADIO_CUERPO + 0.15 + horiz.length_squared() / (2.0 * C.PLAYER.Frenada)
			var pared := raycast(global_position + Vector3.UP * 0.6, horiz.normalized() * alcance)
			if not pared.is_empty() and absf(pared.normal.y) < 0.5:
				var normal := Rbx.flat(pared.normal).normalized()
				var espacio := maxf(0.0, (global_position - pared.position).dot(normal) - RADIO_CUERPO)
				var limite := sqrt(2.0 * C.PLAYER.Frenada * espacio)
				horiz += normal * maxf(0.0, -horiz.dot(normal) - limite)
		_vel_inercia = Locomocion.avanzar(_vel_inercia, Rbx.flat(horiz), _marcha_lateral_armada, dt)
		horiz = _vel_inercia
		cur_move = horiz.length()
	else:
		_vel_inercia = Rbx.flat(vel_real)
	# empujón propio (acometida de un golpe): se suma y se apaga enseguida
	if en_suelo:
		horiz += empuje + arsenal.paso_puno
	empuje = empuje.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * dt))
	var pos := global_position
	if estado == "Running":
		# en el suelo: el cuerpo flota a la altura de la cadera; baja escalones pegado al suelo
		var gnd := _sondear_suelo(center_cur + 1.6)
		if not gnd.is_empty():
			var target: float = gnd.position.y + center_cur
			# en cuesta el cuerpo sube/baja a la vez que avanza (sin quedarse atrás y doblar las piernas)
			var n: Vector3 = gnd.normal
			var ff := -(n.x * horiz.x + n.z * horiz.z) / maxf(n.y, 0.3)
			# la velocidad es a lo largo de la cuesta: en horizontal se avanza menos cuanto más
			# empinada (si no, en una rampa se iba más rápido que en llano)
			var hl := Vector2(horiz.x, horiz.z).length()
			if hl > 0.01 and absf(ff) > 0.01:
				var ks := hl / sqrt(hl * hl + ff * ff)
				horiz *= ks
				ff *= ks
			v.y = clampf(ff + (target - pos.y) * 25.0, -40.0, 60.0)
			en_suelo = true
			normal_suelo = gnd.normal
			# pendiente media del camino recorrido (en escaleras el suelo sube a saltos)
			var gp: Vector3 = gnd.position
			if _suelo_prev != null:
				var dh := Vector2(gp.x - _suelo_prev.x, gp.z - _suelo_prev.z).length()
				if dh > 0.6:
					pendiente = Rbx.damp(pendiente, clampf((gp.y - _suelo_prev.y) / dh, -1.5, 1.5), 4, dt)
					_suelo_prev = gp
				elif dh < 0.01 and move_direction.length() < 0.1:
					pendiente = Rbx.damp(pendiente, 0.0, 2, dt)
			else:
				_suelo_prev = gp
		else:
			_suelo_prev = null
			pendiente = 0.0
			_set_estado("Freefall")
			en_suelo = false
	if estado == "Jumping" or estado == "Freefall":
		en_suelo = false
		v.y -= g * dt
		_aire_t += dt
		if _caida_ragdoll(v):
			return
		if estado == "Jumping" and v.y < 0:
			_set_estado("Freefall")
		if v.y <= 0:
			var gnd2 := _sondear_suelo(center_cur + maxf(0.2, -v.y * dt))
			if not gnd2.is_empty() and pos.y - gnd2.position.y <= center_cur + 0.05:
				# aterrizaje: cuanto más fuerte el golpe, más lejos se oye
				Ruido.emitir(self, gnd2.position, Ruido.radio_aterrizaje(-v.y), Ruido.ATERRIZAJE, self)
				var golpe_pies := -v.y
				if golpe_pies > 9.0:
					Efectos.sonido(self, "Land", gnd2.position, clampf(golpe_pies / 30.0, 0.3, 1.2), 1.0)
				_set_estado("Landed")
				_set_estado("Running")
				en_suelo = true
				v.y = 0
				_aterrizaje_fuerte(golpe_pies)
	if estado != "Jumping" and estado != "Freefall":
		_aire_t = 0.0
	if _despegue >= 0.0 and ahora() >= _despegue:
		_despegue = -1.0
		L.jumpPrep = null
		if (en_suelo or ahora() - _ultimo_apoyo <= 0.085) and jump_height > 0:
			_ultimo_apoyo = -1.0
			v.y = sqrt(2.0 * g * jump_height)
			en_suelo = false
			# Conserva la dirección elegida al pulsar Espacio.
			_salto_recto = true
			if _giro_salto_duracion > 0.0:
				rotation.y = _giro_salto_hasta
				_giro_salto_duracion = 0.0
			if _direccion_salto.length_squared() > 0.1:
				var t_aire := 2.0 * v.y / g
				var hs := _distancia_salto / t_aire
				horiz = _direccion_salto * hs
				air_vel = horiz
				air_cap = hs
			else:
				horiz = Vector3.ZERO
				air_vel = Vector3.ZERO
				air_cap = 0.0
			stamina = maxf(0, stamina - C.PLAYER.JumpCost)
			Efectos.sonido(self, "JumpCloth", global_position, 0.37)
			_set_estado("Jumping")
	velocity = Vector3(horiz.x, v.y, horiz.z)
	move_and_slide()
	# Quitar solo el impulso que entra en la superficie de contacto.
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var cn := col.get_normal()
		if estado == "Running" and absf(cn.y) < 0.5 and _vel_inercia.dot(cn) < 0.0:
			_vel_inercia = _vel_inercia.slide(Rbx.flat(cn).normalized())
		if cn.y < -0.7 and velocity.y > 0:
			velocity.y = 0
		# cayendo y apoyado en un borde (el centro ya está fuera): el cuerpo resbala hacia fuera
		# y termina de caer (no se queda colgado del borde)
		if estado == "Freefall" and cn.y > 0.2:
			var nxz := Vector3(cn.x, 0, cn.z)
			if nxz.length() < 0.05:
				# borde casi justo debajo: empujar en la dirección en la que iba (o hacia delante)
				nxz = Rbx.flat(vel_real) if Rbx.flat(vel_real).length() > 0.1 else Rbx.look(global_transform)
			move_and_collide(nxz.normalized() * 5.0 * dt)
	vel_real = get_real_velocity()


## ---------------------------------------------------------------- cámara al hombro
var _altura_camara_moto := NAN
const REST_CAM_DIST := 3.4          # arma apoyada: distancia de la cámara (de pie o agachado)
const REST_CAM_DIST_TUMBADO := 3.0
const REST_CAM_HOMBRO := 3.1        # hacia el lado (el personaje queda a un lado de la pantalla)
const REST_CAM_FOV := 50.0          # zoom (con el campo de visión de las opciones en 70)


# El ratón se consume antes de mover el cuerpo y al dibujar si llegaron más eventos.
# La palanca se integra una sola vez por imagen para conservar fluidez por encima de 60 Hz.
func _consumir_giro(dt: float) -> void:
	var now_t := ahora()
	var alive := health > 0
	if dt > 0.0 and alive and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not arsenal.interfaz.abierto():
		var giro := Mando.palanca(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if Opciones.invertir_y:
			giro.y = -giro.y
		var rapidez := (1.65 if aiming else 3.55) * Opciones.sensibilidad
		if mira_tele:
			rapidez *= cam_fov / 62.0
		_mouse_delta += giro * Vector2(1.0, 0.78) * rapidez * dt
	if _mouse_delta.length() > 0.0005:
		_ultimo_giro_manual = now_t
	if alive and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if duelo.anclado() and now_t - _ultimo_giro_manual > 0.28:
			var diferencia := Rbx.wrap_a(duelo.rumbo(self) - yaw)
			yaw += clampf(diferencia * (1.0 - exp(-4.5 * dt)), -1.8 * dt, 1.8 * dt)
		yaw -= _mouse_delta.x
		pitch = clampf(pitch - _mouse_delta.y, -1.35, 1.2)
		# tumbado boca abajo no puedes mirar muy arriba (si insistes, el personaje rueda boca arriba)
		if stance == 2:
			pitch = clampf(pitch, -0.3, 1.35) if supine else clampf(pitch, -0.5, 0.75)
		# arma apoyada: se puede girar sobre el apoyo hasta cierto punto (y poco arriba/abajo)
		var ra = arsenal.rest
		if ra != null and not ra.ground:
			var lim := deg_to_rad(C.REST.YawLimit)
			var rel := Rbx.wrap_a(yaw - float(ra.yaw0))
			if absf(rel) > lim:
				yaw = float(ra.yaw0) + signf(rel) * lim
			# apoyada de lado contra una pared se puede subir y bajar bastante más
			pitch = clampf(pitch, -0.5, 0.6) if ra.get("lado", false) else clampf(pitch, -0.06, 0.3)
	_mouse_delta = Vector2.ZERO


func update_camera(dt: float) -> void:
	_consumir_giro(dt)
	var now_t := ahora()
	var alive := health > 0
	# en la moto: si no tocas el ratón, la cámara vuelve sola detrás de la moto (como en un vehículo)
	var en_moto := moto != null
	var v_moto := absf(moto.velocidad()) if en_moto else 0.0
	if en_moto and alive and not aiming and not firing and now_t - _ultimo_giro_manual > 0.9 and v_moto > 0.5:
		# (entra poco a poco con la velocidad: sin saltos al arrancar o casi parado)
		var k_c := (1.0 - exp(-dt * clampf(v_moto / 8.0, 1.6, 3.2))) * clampf((v_moto - 0.5) / 4.0, 0.0, 1.0)
		yaw = yaw + Rbx.wrap_a(moto.rumbo - yaw) * k_c
		pitch = Rbx.damp(pitch, -0.2, 1.5, dt)

	# el hombro se desplaza de un lado a otro (no se teletransporta); al asomarse, la cámara
	# pasa automáticamente al lado del ladeo
	var want_side := side
	if en_moto and not aiming:
		want_side = 0.0 # en la moto la cámara va centrada detrás (al apuntar, al hombro)
	elif en_moto and arsenal.anim != null and arsenal.anim.moto_fuego:
		# apuntando desde la moto: la cámara va al hombro del brazo que dispara (apuntando hacia atrás con la
		# derecha, ese brazo queda a la izquierda de la pantalla: si no, el cuerpo tapaba el arma)
		want_side = arsenal.anim.lado_camara_moto(Rbx.wrap_a(yaw - moto.rumbo))
	if absf(lean_cur) > 0.15:
		want_side = 1.0 if lean_cur > 0 else -1.0
	side_cur += (want_side - side_cur) * minf(1, dt * 5)

	# la cámara baja con la postura (altura de ojos relativa al centro del cuerpo)
	var eye_base: float = C.STANCE[1 if stance == 2 else stance].Eye
	var eye_prone: float = C.STANCE[2].Eye
	var eye_t := eye_base + (eye_prone - eye_base) * smooth01(maxf(prone_p, getup_p))
	eye_cur += (eye_t - eye_cur) * minf(1, dt * 4)
	var pivot := get_global_transform_interpolated().origin + Vector3(0, eye_cur - rest_lower_cur, 0)
	if en_moto:
		if is_nan(_altura_camara_moto) or absf(pivot.y - _altura_camara_moto) > 2.0:
			_altura_camara_moto = pivot.y
		_altura_camara_moto = Rbx.damp(_altura_camara_moto, pivot.y, 12.0, dt)
		pivot.y = clampf(_altura_camara_moto, pivot.y - 0.33, pivot.y + 0.33)
	else:
		_altura_camara_moto = NAN
	# ladeo: la cabeza (y la cámara) salen hacia el lado y bajan un poco
	pivot += Rbx.right(Rbx.ang(0, yaw, 0)) * lean_cur * 1.15 - Vector3(0, absf(lean_cur) * 0.18, 0)
	# la cámara de carrera (más lejos, más campo de visión, balanceo) solo si de verdad se corre: chocando
	# contra una pared con Shift pulsado el personaje se para y la cámara también
	var vel_h := Vector2(vel_real.x, vel_real.z).length()
	var sprinting: bool = walk_speed > C.PLAYER.WalkSpeed + 1 and vel_h > C.PLAYER.WalkSpeed + 1 and not en_moto
	var dist := 7.7 if duelo.anclado() else (5.2 if aiming else (9.5 if sprinting else 8.5))
	if en_moto:
		# más lejos y más campo de visión cuanto más deprisa (sensación de velocidad)
		dist = 6.0 if aiming else 8.5 + clampf(v_moto / 72.0, 0.0, 1.0) * 2.5
	if stance == 2:
		dist = 4.4 if aiming else 7.5
	if not aiming:
		dist *= zoom_cam
	# ARMA APOYADA (2026-11-03, a pedido de KangooG): la cámara se acerca con zoom y deja al personaje a un lado,
	# para apuntar con calma (la mira se hace más pequeña: Arsenal)
	rest_cam = Rbx.damp(rest_cam, 1.0 if (arsenal.rest != null and alive and not en_moto) else 0.0, 6.0, dt)
	if rest_cam > 0.001:
		dist = lerpf(dist, REST_CAM_DIST_TUMBADO if stance == 2 else REST_CAM_DIST, rest_cam)
	var fov := (69.0 if duelo.anclado() else (62.0 if aiming else (76.0 if sprinting else 70.0))) + (Opciones.fov - 70.0)
	if rest_cam > 0.001:
		fov = lerpf(fov, REST_CAM_FOV + (Opciones.fov - 70.0), rest_cam)
	if en_moto and not aiming:
		fov += clampf((v_moto - 15.0) / 55.0, 0.0, 1.0) * 5.0
	# mira telescópica (francotirador): aumento y el personaje no tapa la vista
	var wcfg: Dictionary = arsenal.cfg()
	mira_tele = aiming and wcfg.has("Scope") and arsenal.recargando <= 0.0 and arsenal.switching == null \
		and arsenal.ahora() >= arsenal.draw_until and health > 0
	if mira_tele:
		fov = float(wcfg.Scope)
	# apuntando, la cámara va más al hombro: el personaje tapa menos pantalla
	var shoulder := (2.6 if aiming else 2.4) * side_cur
	var height := 0.55 if aiming else 0.4
	# cuerpo a tierra: la cámara se pone más alta y hacia la cabeza, para ver por encima del cuerpo (antes las
	# piernas, estiradas hacia la cámara, tapaban media pantalla)
	var k_tumb := smooth01(prone_p) if not supine else 0.0
	if k_tumb > 0.0 and not en_moto:
		height = lerpf(height, 0.75 if aiming else 1.7, k_tumb)
		pivot += Rbx.look(Rbx.ang(0, yaw, 0)) * (1.2 if not aiming else 0.6) * k_tumb
	if en_moto:
		height = 0.95 if aiming else 1.3
		if aiming:
			shoulder = 2.7 * side_cur # más hacia el hombro: el cuerpo inclinado tapa menos
	if absf(lean_cur) > 0.05:
		shoulder *= 1 - absf(lean_cur) * 0.35
	if rest_cam > 0.001:
		shoulder = lerpf(shoulder, REST_CAM_HOMBRO * side_cur, rest_cam)
		height = lerpf(height, 0.45 if stance != 2 else 0.7, rest_cam)

	# seguimiento con peso: el punto que sigue la cámara va un pelín por detrás del personaje
	if cam_pivot == null or (cam_pivot - pivot).length() > 15:
		cam_pivot = pivot
	var kH := 15.0 if not en_moto else 22.0
	# sorteando o trepando, la cámara sigue con más calma (el cuerpo frena de golpe contra la pared y sube: la cámara
	# no da el tirón con él)
	if vaulting != null:
		kH = 7.0
	var kV := 9.0 if not en_moto else 12.0
	# cayendo rápido: la cámara no se queda atrás (sigue al cuerpo) y mira un poco hacia abajo
	var fall_v := maxf(0, -vel_real.y)
	if fall_v > 12:
		kV = 9 + (fall_v - 12) * 1.2
	fall_bias += (clampf((fall_v - 14) / 40, 0, 0.55) - fall_bias) * minf(1, dt * 3)
	var cp: Vector3 = cam_pivot
	cam_pivot = Vector3(
		cp.x + (pivot.x - cp.x) * minf(1, dt * kH),
		cp.y + (pivot.y - cp.y) * minf(1, dt * kV),
		cp.z + (pivot.z - cp.z) * minf(1, dt * kH))
	pivot = cam_pivot

	# aterrizajes: la cámara se hunde y rebota (muelle)
	var vy := vel_real.y
	if prev_vel_y < -12 and vy > prev_vel_y * 0.4:
		land_vel -= minf(10, -prev_vel_y * 0.22)
	prev_vel_y = vy
	land_vel += (-land_off * 90 - land_vel * 13) * dt
	land_off += land_vel * dt
	pivot += Vector3(0, land_off, 0)

	var rot := Rbx.ang(0, yaw, 0) * Rbx.ang(clampf(pitch - fall_bias, -1.35, 1.2), 0, 0)

	# techo bajo: la cámara baja y se acerca
	var up_hit := raycast(pivot, Vector3(0, 2.4, 0))
	if not up_hit.is_empty():
		height = minf(height, up_hit.distance - 0.7)
		dist = minf(dist, 5.5)
	height_cur += (height - height_cur) * minf(1, dt * 8)

	# pared al lado del hombro: la cámara se comprime hacia el centro (rápido al entrar, suave al salir)
	var comp := 1.0
	if absf(shoulder) > 0.05:
		var side_vec := Rbx.right(rot) * shoulder
		var sh := spherecast(pivot, 0.35, side_vec)
		if sh >= 0:
			comp = clampf((sh - 0.15) / absf(shoulder), 0, 1)
	comp_cur += (comp - comp_cur) * minf(1, dt * (18.0 if comp < comp_cur else 3.5))
	shoulder *= comp_cur
	# hombro bloqueado: la cámara sube por encima de la cabeza para no quedar tapada por el cuerpo
	if stance != 2:
		height_cur = maxf(height_cur, height + (1 - comp_cur) * 0.55)

	# poco sitio detrás (de espaldas a una pared): la cámara sube por encima de la cabeza para ver por
	# encima de ella en vez de pegarse a la nuca (sin pasar del techo)
	var apretado := clampf((4.5 - cam_dist) / 3.0, 0.0, 1.0) if stance != 2 else 0.0
	# (sube al momento: girando de espaldas a una pared la cámara no puede pasar por dentro de la cabeza)
	if apretado > apretado_cur:
		apretado_cur = apretado
	else:
		apretado_cur += (apretado - apretado_cur) * minf(1, dt * 3.0)
	var sube := apretado_cur * 1.4
	if not up_hit.is_empty():
		sube = minf(sube, maxf(0.0, up_hit.distance - 0.7 - height_cur))
	# colisión esférica hacia atrás: acercarse al instante, alejarse despacio
	var shoulder_pt := (Rbx.cfp(pivot) * rot * Rbx.cf(shoulder, height_cur + sube, 0)).origin
	# el punto de partida nunca puede quedar dentro de una pared (girando la cámara pegado a una
	# pared, el hombro acababa dentro y la cámara se iba a la nuca): se acerca al centro hasta que cabe
	if _esfera_choca(shoulder_pt, 0.42):
		for k in [0.66, 0.33, 0.0]:
			var p2 := (Rbx.cfp(pivot) * rot * Rbx.cf(shoulder * k, height_cur + sube, 0)).origin
			shoulder_pt = p2
			if not _esfera_choca(p2, 0.42):
				break
	# la distancia deseada cambia con suavidad (apuntar, tumbarse, dejar de correr): antes saltaba de golpe
	# hasta 4 studs en un fotograma. Las paredes siguen acercándola al instante (abajo)
	if dist_suave < 0.0:
		dist_suave = dist

	# (acercarse rápido solo al apuntar; dejar de correr, frenar contra una pared o trepar la acercan con calma: antes
	# daba un tirón)
	dist_suave += (dist - dist_suave) * minf(1, dt * (13.0 if (dist < dist_suave and (aiming or rest_cam > 0.05)) else 5.0))
	var back := -Rbx.look(rot) * dist_suave
	var c_hit := spherecast(shoulder_pt, 0.4, back)
	var allowed := maxf(0.5, c_hit - 0.1) if c_hit >= 0 else dist_suave
	if allowed < cam_dist:
		cam_dist = allowed
	else:
		cam_dist += (allowed - cam_dist) * minf(1, dt * (3.0 if c_hit >= 0 else 7.0))
	cam_fov += (fov - cam_fov) * minf(1, dt * 8)
	camara.fov = cam_fov
	var want := shoulder_pt - Rbx.look(rot) * cam_dist

	# temblor
	shake = maxf(0, shake - dt * 2.5)
	var t := now_t
	var shk := shake * (0.007 if en_moto else 0.02)
	if aiming and reloj < _brazo_herido_hasta:
		shk += 0.003
	var shake_rot := Rbx.ang(sin(t * 37.1) * shk, sin(t * 29.3 + 1.0) * shk, sin(t * 23.7 + 2.0) * shk * 0.5)
	# balanceo al correr
	var bob := Transform3D.IDENTITY
	if move_direction.length() > 0.1 and en_suelo and vel_h > 0.5:
		var k := minf(walk_speed, vel_h) / 20.0
		bob = Rbx.ang(sin(t * 9 * k) * 0.004 * k, 0, sin(t * 4.5 * k) * 0.006 * k)
	# ladeo: la cámara se inclina un poco con el cuerpo
	var roll := Rbx.ang(0, 0, -lean_cur * 0.08)
	if en_moto:
		# la cámara se inclina un poco con la moto en las curvas
		_cam_roll_moto = Rbx.damp(_cam_roll_moto, moto.inclinacion * 0.075, 4.0, dt)
		roll = Rbx.ang(0, 0, _cam_roll_moto)
	else:
		_cam_roll_moto = 0.0
	camara.global_transform = Rbx.cfp(want) * Rbx.rot(rot) * shake_rot * bob * roll

	# si la cámara queda pegada al cuerpo (paredes, rincones), el personaje se vuelve semitransparente
	var head: Node3D = rig.P.get("Head")
	var fade_t := 0.0
	if head:
		var d := (want - head.global_position).length()
		fade_t = clampf((2.6 - d) / 1.4, 0, 1) * 0.75
		if comp_cur < 0.5 and cam_dist < 5:
			fade_t = maxf(fade_t, (0.5 - comp_cur) * 1.1)
		fade_t = maxf(fade_t, apretado_cur * 0.9)
		# cámara metida en la cabeza (o casi): el personaje no se dibuja
		if d < 1.0:
			fade_t = 1.0
	# se vuelve transparente AL MOMENTO (si no, durante unos fotogramas se veía el interior de la cabeza);
	# vuelve a verse poco a poco
	if fade_t > fade_cur:
		fade_cur = fade_t
	else:
		fade_cur += (fade_t - fade_cur) * minf(1, dt * 10)
	if fade_cur < 0.01:
		fade_cur = 0
	rig.set_fade(fade_cur)
	# con la mira telescópica puesta (ya con aumento) el personaje no se dibuja
	rig.visible = not (mira_tele and cam_fov < 30.0)


## ---------------------------------------------------------------- MOTO (v0.4)
## F junto a una moto: subir (o levantarla si está tirada). En la moto: W gas, S freno / marcha atrás,
## A/D girar, Espacio freno de mano (derrape), Shift/Ctrl en el aire echar el cuerpo atrás/adelante,
## F bajar (en marcha, salta), L luces, ratón para mirar (la cámara vuelve sola detrás de la moto).
## Armas: solo las de una mano (Armas.en_moto): se dispara/golpea con la derecha, la izquierda
## sigue en el manillar. Ver scripts/vehiculos/moto.gd.
var moto: Moto = null
var _moto_t0 := -9.0
var _moto_desde := Transform3D.IDENTITY
var _ultimo_giro_manual := -9.0
var _moto_v_prev := 0.0
var _moto_acel := 0.0
var _cam_roll_moto := 0.0
var _moto_parada := true
const MOTO_SUBIR_DUR := 0.72 # s que tarda en pasar la pierna y sentarse


const MOTO_BAJAR_DUR := 0.68
var _moto_subir_dur := MOTO_SUBIR_DUR
var _moto_montaje_rapido := false
var _moto_lado := -1.0
var _moto_bajar_t := -1.0


func _al_alcance_moto(m: Moto) -> bool:
	var asiento := m.asiento_cf().origin
	var delta := global_position - asiento
	var lateral := absf(delta.dot(Rbx.flat(m.derecha()).normalized()))
	return lateral >= 1.2 and lateral <= 3.3 and absf(delta.dot(Rbx.flat(m.adelante()).normalized())) < 1.6 and absf(delta.y) < 1.4


func _pedir_montar(m: Moto) -> void:
	if not en_suelo or levantando_moto != null or not _al_alcance_moto(m):
		return
	var tramo := m.asiento_cf().origin - global_position
	if not raycast(global_position, tramo, [m.get_rid()]).is_empty():
		return
	subir_moto(m, true)


func _sitio_moto(m: Moto, lado: float) -> Vector3:
	var pie := m.asiento_cf().origin + Rbx.flat(m.derecha()).normalized() * (lado * 2.5)
	var piso := raycast(pie + Vector3.UP * 2.0, Vector3.DOWN * 8.0, [m.get_rid()])
	if piso.is_empty() or (piso.normal as Vector3).y < 0.43:
		return Vector3.INF
	return piso.position


## la moto más cercana a la que se puede subir (o levantar), o null
func moto_cercana() -> Moto:
	var mejor: Moto = null
	var dmin := Moto.ALCANCE_SUBIR
	for m in get_tree().get_nodes_in_group(Moto.GRUPO):
		var mm := m as Moto
		if mm == null or mm.piloto != null:
			continue
		var d := (mm.global_position + Vector3(0, 2.0, 0) - global_position).length()
		if d < dmin and (_al_alcance_levantar(mm) if mm.caida else mm.se_puede_subir() and absf(mm.velocidad()) < 0.8 and _al_alcance_moto(mm)):
			dmin = d
			mejor = mm
	return mejor


func subir_moto(m: Moto, desde_f := false) -> void:
	if not desde_f and (L.sprinting or ahora() < _carrera_hasta):
		return
	if moto != null or m == null or not m.se_puede_subir():
		return
	if health <= 0 or colgado != null or vaulting != null or L.knocked or L.gettingUp:
		return
	if stance == 2 or prone_p > 0.01:
		notify("Levántate primero")
		return
	if arsenal.recogiendo != null:
		return
	arsenal.ir_a_recoger = null
	arsenal.end_rest()
	# las armas de dos manos se guardan (en la moto una mano va en el manillar)
	if arsenal.switching != null or (arsenal.armado() and not Armas.en_moto(arsenal.equipado)):
		arsenal.guardar_ya()
	if stance == 1:
		set_stance(0)
	lean_cur = 0.0
	_subir_a = null
	air_vel = null
	_move_override = null
	_moto_bajar_t = -1.0
	_moto_montaje_rapido = desde_f and L.sprinting
	_moto_subir_dur = 0.52 if _moto_montaje_rapido else MOTO_SUBIR_DUR
	_moto_lado = 1.0 if (global_position - m.global_position).dot(m.derecha()) > 0.0 else -1.0
	moto = m
	m.subir(self)
	collision_layer = 0
	collision_mask = 0
	_moto_t0 = reloj
	_moto_desde = global_transform
	_moto_acel = 0.0
	_moto_v_prev = m.velocidad()
	_moto_parada = absf(_moto_v_prev) < 1.4
	_ultimo_giro_manual = -9.0
	_vel_inercia = Vector3.ZERO
	velocity = Vector3.ZERO
	L.moto = _estado_moto(0.0)
	notify("MOTO: W gas · S freno · A/D girar · Espacio derrapar · F bajar · L luces")


## mandos y cuerpo sobre el asiento (cada fotograma, en lugar de andar)
func _paso_moto(dt: float) -> void:
	var m := moto
	if not is_instance_valid(m):
		moto = null
		_fin_moto(null)
		return
	var mandos := {"freno_mano": true} if _moto_bajar_t >= 0.0 else {}
	if health > 0 and not free_mouse and not arsenal.interfaz.abierto() and _moto_bajar_t < 0.0 and reloj - _moto_t0 >= _moto_subir_dur:
		var g := 1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0
		var f := 1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0
		var giro := 0.0
		if Input.is_physical_key_pressed(KEY_D): giro += 1.0
		if Input.is_physical_key_pressed(KEY_A): giro -= 1.0
		g = maxf(g, Mando.gatillo(JOY_AXIS_TRIGGER_RIGHT))
		f = maxf(f, Mando.gatillo(JOY_AXIS_TRIGGER_LEFT))
		if is_zero_approx(giro):
			giro = Mando.palanca(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y).x
		mandos = {"gas": g, "freno": f, "giro": giro, "freno_mano": Input.is_physical_key_pressed(KEY_SPACE) or Mando.pulsado(JOY_BUTTON_A)}
	m.paso(dt, mandos)
	if moto == null:
		return # se ha caído en este paso (expulsar_moto ya lo ha colocado)
	# el cuerpo va sentado (al subir, pasa de donde estaba al asiento)
	var objetivo := m.asiento_cf()
	var k := Rbx.smooth((reloj - _moto_t0) / _moto_subir_dur)
	if _moto_bajar_t >= 0.0:
		k = 1.0 - Rbx.smooth((reloj - _moto_bajar_t) / MOTO_BAJAR_DUR)
		if k <= 0.0:
			moto = null
			m.bajar()
			_fin_moto(m)
			return
	if k < 1.0:
		var desde := _moto_desde.interpolate_with(objetivo, k)
		if _moto_bajar_t < 0.0:
			# Primero carga el pie de apoyo, luego cruza la cadera mientras gira hacia el manillar.
			var cruce := smoothstep(0.0 if _moto_montaje_rapido else 0.10, 0.86, k)
			var giro := smoothstep(0.03, 0.62, k)
			desde.basis = _moto_desde.basis.slerp(objetivo.basis, giro)
			desde.origin = _moto_desde.origin.lerp(objetivo.origin, cruce)
			desde.origin += m.adelante() * (sin(PI * cruce) * 0.24)
			desde.origin.y += sin(PI * cruce) * (0.75 if _moto_montaje_rapido else 0.56) - sin(PI * clampf(k / 0.28, 0.0, 1.0)) * 0.16
		else:
			var desnivel := absf(_moto_desde.origin.y - objetivo.origin.y)
			desde.origin.y += sin(PI * k) * (0.48 + desnivel * 0.45)
		global_transform = desde
	else:
		global_transform = objetivo
	var v := m.velocidad()
	_moto_acel = Rbx.damp(_moto_acel, (v - _moto_v_prev) / maxf(dt, 1e-3), 6.0, dt)
	_moto_v_prev = v
	vel_real = m.vel_mundo()
	velocity = Vector3.ZERO
	en_suelo = true
	empuje = Vector3.ZERO
	cur_move = 0.0
	move_direction = Vector3.ZERO
	# estamina: sentado se recupera
	if not estamina_infinita:
		stamina = minf(C.PLAYER.StaminaMax, stamina + C.PLAYER.StaminaRegen * dt)
	if stamina > C.PLAYER.StaminaMax * C.PLAYER.ExhaustRecover:
		exhausted = false
	# estado para el animador
	L.pitch = pitch
	L.aiming = aiming
	L.firing = firing
	L.stamina = stamina / C.PLAYER.StaminaMax
	L.exhausted = false
	L.fatigue = 0.0
	L.sprinting = false
	L.stance = 0
	L.proneP = 0.0
	L.yaw = yaw
	L.lean = 0.0
	L.moto = _estado_moto(k)
	m.sincronizar_contacto_piloto(self, k >= 0.86 and _moto_bajar_t < 0.0)


## lo que el animador necesita saber de la moto (ver Animador, rama "EN LA MOTO")
func _estado_moto(k_subir: float) -> Dictionary:
	var m := moto
	var cpo := m.cuerpo_cf()
	var izq := -m.derecha()
	# pie al suelo: con margen (si no, a ~2 studs/s el pie sube y baja sin parar)
	var vm := absf(m.velocidad())
	if m.en_aire or vm > 3.2:
		_moto_parada = false
	elif vm < 1.4:
		_moto_parada = true
	# donde apoyaría el pie izquierdo parado (en el suelo, junto a la moto)
	var pie := m.global_position + izq * 1.25 + m.adelante() * 0.35
	var gs := raycast(pie + Vector3(0, 3.0, 0), Vector3(0, -6.0, 0))
	if not gs.is_empty():
		pie = gs.position
	return {
		"selector": m.selector, "freno": maxf(m.frenando, m.derrapando),
		"cuerpo": cpo, "vel": m.velocidad(), "acel": _moto_acel, "incl": m.inclinacion,
		"aire": m.en_aire, "direccion": m.direccion, "subir": k_subir, "lado": _moto_lado, "montaje_rapido": _moto_montaje_rapido and _moto_bajar_t < 0.0,
		"bajando": _moto_bajar_t >= 0.0,
		"punoL": m.puno("L"), "punoR": m.puno("R"),
		"estriboL": m.estribo("L"), "estriboR": m.estribo("R"),
		"pie_suelo": pie, "parada": _moto_parada and not gs.is_empty(),
		"pie_acceso": _moto_desde.origin - Vector3.UP * center_cur,
	}


## para la moto en el aire (Moto._cabeceo_aire): Shift = cuerpo atrás (morro arriba), Ctrl = adelante
func _mando_inclinar() -> float:
	var v := 0.0
	if Input.is_physical_key_pressed(KEY_SHIFT) or Mando.pulsado(JOY_BUTTON_DPAD_UP): v += 1.0
	if Input.is_physical_key_pressed(KEY_CTRL) or Mando.pulsado(JOY_BUTTON_DPAD_DOWN): v -= 1.0
	return v


## bajarse con F. Parado: se baja por la izquierda (o la derecha si hay pared). En marcha: salta
func bajar_moto(inmediato := false) -> void:
	var m := moto
	if m == null:
		return
	if not inmediato and (_moto_bajar_t >= 0.0 or reloj - _moto_t0 < _moto_subir_dur):
		return
	if not inmediato and absf(m.velocidad()) <= 0.8 and not m.en_aire:
		var pie := _sitio_moto(m, -1.0)
		var lado_salida := -1.0
		if not _salida_moto_libre(m, pie):
			lado_salida = 1.0
			pie = _sitio_moto(m, lado_salida)
		if not _salida_moto_libre(m, pie):
			notify("No hay espacio para bajar")
			return
		m.vel_h = Vector3.ZERO
		_moto_lado = lado_salida
		_moto_desde = Transform3D(Basis(Vector3.UP, m.rumbo), pie + Vector3.UP * center_cur)
		_moto_bajar_t = reloj
		return
	var vh := m.vel_h
	var rapida := not inmediato and (absf(m.velocidad()) > 0.8 or m.en_aire)
	var asiento := m.asiento_cf().origin
	moto = null
	m.bajar()
	_fin_moto(m)
	var izq := -m.derecha()
	var base := m.global_position
	var lado := izq
	if not raycast(base + Vector3(0, 2.5, 0), izq * 3.0).is_empty():
		lado = -izq
	if rapida:
		# salta en marcha: sale por el lado con la inercia de la moto
		global_position = asiento + lado * 1.0 + Vector3(0, 0.4, 0)
		var vel := vh + lado * 6.0 + Vector3(0, 7.0, 0)
		var vv := vh.length()
		if vv > 14.0:
			# demasiado deprisa para caer de pie: rueda por el suelo (los golpes hacen el daño)
			ragdoll_iniciar(vel, {"comportamiento": "caer", "giro": Vector3.UP.cross(Rbx.flat(vh).normalized()) * 3.0, "duracion": 1.4})
		else:
			_lanzar(vel)
		notify("¡Saltas de la moto!")
		return
	var sitio := base + lado * 2.5
	var gs := raycast(sitio + Vector3(0, 5.0, 0), Vector3(0, -10.0, 0))
	var y_pies := (gs.position as Vector3).y if not gs.is_empty() else base.y
	global_position = Vector3(sitio.x, y_pies + center_cur + 0.1, sitio.z)
	velocity = Vector3.ZERO
	vel_real = Vector3.ZERO


func _salida_moto_libre(m: Moto, pie: Vector3) -> bool:
	if pie == Vector3.INF:
		return false
	var desde := m.asiento_cf().origin
	var hasta := pie + Vector3.UP * center_cur
	# En una ladera el trayecto primero sube, luego pasa la pierna y aterriza.
	var altura := maxf(desde.y, hasta.y) + 0.55
	var sobre_asiento := Vector3(desde.x, altura, desde.z)
	var sobre_pie := Vector3(hasta.x, altura, hasta.z)
	return raycast(desde, sobre_asiento - desde).is_empty() \
		and raycast(sobre_asiento, sobre_pie - sobre_asiento).is_empty() \
		and raycast(hasta, Vector3.UP * maxf(2.5, altura - hasta.y)).is_empty()


## la moto tira al piloto (choque, mal aterrizaje): sale despedido con "imp" y recibe "danio"
func expulsar_moto(imp: Vector3, danio: float, motivo := "") -> void:
	var m := moto
	if m == null:
		return
	var pose_asiento := global_transform
	moto = null
	_fin_moto(m)
	global_transform = pose_asiento
	global_position += Vector3.UP * 0.56
	_soltado_t = reloj # sale despedido: no se agarra a ningún borde
	shake = 1.0
	# sale despedido con el ragdoll activo: vuela, se protege con los brazos y rueda por el suelo
	var plano := Rbx.flat(imp)
	var giro := Vector3.UP.cross(plano.normalized()) * clampf(plano.length() * 0.15, 1.0, 6.0) if plano.length() > 0.5 else Vector3.ZERO
	ragdoll_iniciar(imp, {"comportamiento": "caida_libre", "giro": giro, "duracion": 1.8})
	if motivo != "muerte":
		notify("¡Te has caído de la moto!")
	if danio > 0.0:
		recibir_danio(danio, global_position - Rbx.flat(imp))


func _lanzar(vel: Vector3) -> void:
	velocity = vel
	vel_real = vel
	en_suelo = false
	_set_estado("Freefall")
	air_vel = Rbx.flat(vel)
	air_cap = maxf(3.0, (air_vel as Vector3).length())


## de vuelta a pie: colisiones, cuerpo derecho y los pies vuelven a apoyarse
func _fin_moto(m: Moto) -> void:
	_vel_inercia = Vector3.ZERO
	_moto_bajar_t = -1.0
	collision_layer = 1
	collision_mask = 1 | 4 | Ragdoll.CAPA
	L.moto = null
	var giro := m.rumbo if m != null else rotation.y
	global_transform = Transform3D(Basis(Vector3.UP, giro), global_position)
	_set_estado("Running")
	stance = 0
	var an := get_node_or_null("Animador") as Animador
	if an:
		an.replant = true
		an.rel_aim = 0.0


## ---------------------------------------------------------------- levantar una moto tirada (F junto a ella)
## Se pone al lado del asiento mirando a la moto, se agacha, la agarra del manillar y del asiento y la
## levanta empujando con las piernas (Animador: "levanta"). La moto acaba en la pata de cabra.
var levantando_moto = null # {moto, t0, dir, giro}
const LEVANTAR_AGARRE := 0.35 # s agachándose y agarrándola antes de empezar a subirla


func _al_alcance_levantar(m: Moto) -> bool:
	if not m.se_puede_levantar() or not m.de_lado(global_position):
		return false
	var asiento := m.cuerpo_cf() * ModeloMoto.ASIENTO
	return Rbx.flat(asiento - global_position).length() <= 3.5 and absf(asiento.y - global_position.y) < 3.4


func _cancelar_levantar_moto() -> void:
	if levantando_moto == null:
		return
	var m: Moto = levantando_moto.moto
	if is_instance_valid(m):
		m.cancelar_levantar()
	levantando_moto = null
	L.levanta = null


func levantar_moto(m: Moto) -> void:
	if not en_suelo or not _al_alcance_levantar(m):
		return
	if L.sprinting or ahora() < _carrera_hasta:
		return
	if health <= 0 or colgado != null or vaulting != null or L.knocked or arsenal.recogiendo != null:
		return
	if stance == 2 or prone_p > 0.01:
		notify("Levántate primero")
		return
	var hacia_contacto := Rbx.flat(m.cuerpo_cf() * ModeloMoto.ASIENTO - global_position)
	var giro := atan2(-hacia_contacto.x, -hacia_contacto.z)
	var puno_alto := "R" if m.puno("R").origin.y > m.puno("L").origin.y else "L"
	var asiento := m.cuerpo_cf() * (ModeloMoto.ASIENTO + Vector3(0, 0.1, 0.55))
	var a_mano := m.puno(puno_alto).origin
	if not raycast(global_position, (asiento + a_mano) * 0.5 - global_position, m.exclusion_levantar()).is_empty():
		return
	var derecha := Basis(Vector3.UP, giro).x
	if not m.empezar_a_levantar():
		notify("Hace falta espacio firme para levantar la moto")
		return
	if stance == 1:
		set_stance(0)
	arsenal.ir_a_recoger = null
	if arsenal.armado() or arsenal.switching != null:
		arsenal.guardar_ya() # hacen falta las dos manos
	arsenal.end_rest()
	_vel_inercia = Vector3.ZERO
	levantando_moto = {"moto": m, "t0": reloj, "giro": giro, "desde": rotation.y,
		"puno": puno_alto, "puno_derecha": (a_mano - asiento).dot(derecha) > 0.0}
	notify("Levantando la moto…")


func _paso_levantar() -> void:
	var lm: Dictionary = levantando_moto
	var m: Moto = lm.moto
	move_direction = Vector3.ZERO
	if not is_instance_valid(m) or health <= 0 or not en_suelo:
		_cancelar_levantar_moto()
		return
	var t := reloj - float(lm.t0)
	var total := LEVANTAR_AGARRE + Moto.LEVANTAR_DUR
	var k := clampf(t / total, 0.0, 1.0)
	m.actualizar_levantamiento(clampf((t - LEVANTAR_AGARRE) / Moto.LEVANTAR_DUR, 0.0, 1.0))
	# Las manos conservan la asignación durante todo el levantamiento.
	var puno_alto: Vector3 = m.puno(lm.puno).origin
	var asiento: Vector3 = m.cuerpo_cf() * (ModeloMoto.ASIENTO + Vector3(0, 0.1, 0.55))
	var mano_r := puno_alto if lm.puno_derecha else asiento
	var mano_l := asiento if lm.puno_derecha else puno_alto
	L.levanta = {"k": k, "L": mano_l, "R": mano_r}
	if k >= 1.0:
		levantando_moto = null
		L.levanta = null
		if m.caida:
			m.levantar()
		Efectos.sonido(self, "BikeStand", m.global_position, 0.58)
		notify("Moto levantada · [F] para subir")


## ---------------------------------------------------------------- RAGDOLL (cuerpo con física, estilo GTA IV)
## Se activa cuando la situación lo pide: salir despedido de la moto (o saltar de ella deprisa), caídas
## largas (en el aire) o aterrizajes fuertes, golpes fuertes de zombi (a veces) y al morir. Los golpes del
## cuerpo contra el suelo hacen daño (ZShared.FallDamage de Roblox). Al pararse, se levanta solo: boca
## abajo se apoya en las manos y se pone de pie; boca arriba primero rueda (Animador.levantarse).
var ragdoll: Ragdoll = null
var _ragdoll_t := -99.0
var _golpe_dir := Vector3.ZERO
var _aire_t := 0.0
const LEVANTARSE_VEL := 1.4 # rapidez de la animación de levantarse tras un ragdoll (1 = la de cuerpo a tierra)
const DERRIBO_ESPERA := 6.0 # s mínimos entre dos derribos por golpes


func ragdoll_iniciar(vel: Vector3, op := {}) -> void:
	if ragdoll != null:
		if op.has("impulso"):
			ragdoll.golpe(op.get("pieza", "UpperTorso"), op.impulso)
		return
	if colgado != null:
		soltar_cornisa()
	if vaulting != null:
		vaulting = null
		L.vault = null
	_cancelar_levantar_moto()
	_subir_a = null
	arsenal.ir_a_recoger = null
	arsenal.recogiendo = null
	if arsenal.armado() or arsenal.switching != null:
		arsenal.guardar_ya()
	arsenal.end_rest()
	firing = false
	aiming = false
	L.knocked = true
	collision_layer = 0
	collision_mask = 0
	stance = 0
	prone_p = 0.0
	getup_p = 0.0
	supine = false
	lean_cur = 0.0
	velocity = Vector3.ZERO
	_ragdoll_t = reloj
	var an := get_node_or_null("Animador") as Animador
	if an:
		an.levantarse = null
	ragdoll = Ragdoll.iniciar(self, rig, vel, op)
	ragdoll.impacto.connect(_ragdoll_impacto)
	ragdoll.recuperado.connect(_ragdoll_levantarse)


func _paso_ragdoll(dt: float) -> void:
	move_direction = Vector3.ZERO
	if ragdoll.cuerpos.is_empty():
		return
	var pel := ragdoll.pelvis()
	# el "jugador" (cámara, zombis que lo buscan) va con la pelvis
	global_position = pel
	# por si acaso: vivo y en el suelo, nunca se queda más de 3 s pasado su tiempo sin levantarse
	if health > 0.0 and ragdoll.vivo and ragdoll.duracion >= 0.0 and ragdoll._t > ragdoll.duracion + 3.0 \
			and ragdoll._dist_suelo < 3.0:
		_ragdoll_levantarse()
		return
	vel_real = ragdoll.torso().linear_velocity
	en_suelo = false
	if not estamina_infinita:
		stamina = minf(C.PLAYER.StaminaMax, stamina + C.PLAYER.StaminaRegen * 0.5 * dt)


## daño por velocidad de impacto (curva de Roblox: leve al principio, se dispara en caídas altas)
static func danio_caida(vel: float) -> float:
	var F: Dictionary = C.FALL
	if vel <= F.SafeSpeed:
		return 0.0
	return pow((vel - F.SafeSpeed) / (F.LethalSpeed - F.SafeSpeed), 1.5) * 110.0


## el cuerpo (en ragdoll) se estrella contra algo
func _ragdoll_impacto(vel: float) -> void:
	if ragdoll == null or health <= 0.0:
		return
	# caer de cabeza o de espaldas hace más daño que caer de pie
	var arriba := ragdoll.torso().global_transform.basis.y.y
	var mult := 1.5 if arriba < -0.25 else (1.15 if arriba < 0.45 else 1.0)
	var dmg := danio_caida(vel) * mult
	if dmg > 0.5:
		var pieza := "Head" if arriba < -0.25 else ("LeftFoot" if arriba > 0.55 else "UpperTorso")
		var punto: Vector3 = (rig.P[pieza] as Node3D).global_position
		recibir_danio(dmg, punto - Vector3.UP, pieza, punto)
		if health <= 0.0 and vel >= float(C.FALL.LethalSpeed) * 1.65 and is_instance_valid(ragdoll):
			ragdoll.separar(pieza, Vector3.UP)
	if health <= 0.0:
		return
	var sev := clampf(dmg / 70.0, 0.0, 1.0)
	if dmg > 0.5 or ragdoll.comportamiento == "caida_libre":
		ragdoll.gravedad = sev
		ragdoll.duracion = ragdoll._t + 0.6 + sev * 1.5
		if ragdoll.comportamiento in ["caer", "caida_libre"]:
			ragdoll.cambiar("impacto")


## caída larga: pierde el equilibrio en el aire y cae como un muñeco (ZClient de Roblox: RagdollSpeed,
## RagdollMinAir, RagdollGround). Devuelve true si ha empezado el ragdoll
func _caida_ragdoll(v: Vector3) -> bool:
	var F: Dictionary = C.FALL
	if ragdoll != null or moto != null or colgado != null or vaulting != null or health <= 0.0:
		return false
	if _aire_t > float(F.RagdollMinAir) and -v.y > float(F.RagdollSpeed):
		var g := raycast(global_position, Vector3(0, -90, 0))
		if g.is_empty() or float(g.distance) - center_cur > float(F.RagdollGround):
			ragdoll_iniciar(Vector3(vel_real.x, v.y, vel_real.z), {"comportamiento": "caida_libre", "duracion": 30.0,
				"giro": Vector3(randf() - 0.5, (randf() - 0.5) * 0.4, randf() - 0.5) * 1.5})
			return true
	return false


## aterrizó de pie: si fue muy fuerte hace daño y, pasado un punto, las piernas no aguantan y se desploma
func _aterrizaje_fuerte(vel: float) -> void:
	var F: Dictionary = C.FALL
	if vel <= float(F.SafeSpeed) or health <= 0.0:
		return
	var dmg := danio_caida(vel)
	recibir_danio(dmg, global_position + Vector3(0, -3, 0), "LeftFoot")
	if health > 0.0 and vel >= float(F.KnockSpeed) and ragdoll == null:
		var sev := clampf(dmg / 70.0, 0.0, 1.0)
		ragdoll_iniciar(Rbx.flat(vel_real) * 0.3 + Vector3(0, -2, 0), {"comportamiento": "impacto", "gravedad": sev,
			"duracion": 0.6 + sev * 1.5})


## suelo bajo "p" (sin contar las motos, que no son suelo para ponerse de pie) y si cabe de pie ahí; prueba
## alrededor hasta 4,5 studs. Devuelve el punto del suelo donde levantarse.
func _sitio_para_levantarse(p: Vector3) -> Vector3:
	var sin_motos: Array = []
	for mt in get_tree().get_nodes_in_group("motos"):
		sin_motos.append((mt as CollisionObject3D).get_rid())
		var fis = mt.get("_fisica")
		if fis != null and is_instance_valid(fis):
			sin_motos.append((fis as CollisionObject3D).get_rid())
	var primero := Vector3.INF
	for r: float in [0.0, 1.5, 3.0, 4.5]:
		for i in (1 if r == 0.0 else 8):
			var a := TAU * float(i) / 8.0
			var c := p + Vector3(cos(a), 0, sin(a)) * r
			var gs := raycast(c + Vector3(0, 3.0, 0), Vector3(0, -12.0, 0), sin_motos)
			if gs.is_empty():
				continue
			var g: Vector3 = gs.position
			if primero == Vector3.INF:
				primero = g
			if g.y > p.y + 2.5:
				continue # (encima de algo alto: no)
			if _cabe_de_pie(g):
				return g
	return primero if primero != Vector3.INF else p - Vector3(0, 0.5, 0)


## ¿una esfera en "p" toca el cuerpo "obj"? (para saber si ya se ha separado de la moto caída)
func _esfera_choca_con(obj: CollisionObject3D, p: Vector3, radio: float) -> bool:
	var sh := SphereShape3D.new()
	sh.radius = radio
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = obj.collision_layer
	for r in get_world_3d().direct_space_state.intersect_shape(q, 8):
		if r.collider == obj:
			return true
	return false


## ¿cabe el jugador en el suelo "g", tumbado (al empezar a levantarse) y de pie? (con margen; la moto caída cuenta)
func _cabe_de_pie(g: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var caja := BoxShape3D.new()
	caja.size = Vector3(2.6, 0.9, 2.6)
	q.shape = caja
	q.transform = Transform3D(Basis.IDENTITY, g + Vector3(0, 0.6, 0))
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var cap := CapsuleShape3D.new()
	cap.radius = 0.95
	cap.height = 4.4
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, g + Vector3(0, 2.75, 0))
	return space.intersect_shape(q, 1).is_empty()


## el cuerpo se ha parado: se levanta donde quedó, mirando hacia donde apunta la cabeza
func _ragdoll_levantarse() -> void:
	if ragdoll == null or health <= 0.0:
		return
	var arriba := ragdoll.boca_arriba()
	var dir := ragdoll.direccion_cabeza()
	var pel := ragdoll.pelvis()
	# (2026-10-28) sitio libre para ponerse de pie: antes, junto a la moto caída (o pegado a una pared) aparecía
	# dentro de ella y se quedaba atascado en el suelo
	var sitio := _sitio_para_levantarse(pel)
	var giro := atan2(-dir.x, -dir.z)
	global_transform = Transform3D(Basis(Vector3.UP, giro), Vector3(sitio.x, sitio.y + float(C.STANCE[2].Center), sitio.z))
	velocity = Vector3.ZERO
	vel_real = Vector3.ZERO
	collision_layer = 1
	collision_mask = 1 | 4 | Ragdoll.CAPA
	L.knocked = false
	stance = 0
	prone_p = 0.0
	supine = false
	# levantarse lleva lo que la animación de cuerpo a tierra (y antes, rodar si está boca arriba)
	getup_p = 1.0 + (0.75 * 1.15 / float(C.PLAYER.ProneTime) if arriba else 0.0)
	_getup_vel = LEVANTARSE_VEL
	center_cur = float(C.STANCE[2].Center)
	_set_estado("Running")
	en_suelo = true
	var an := get_node_or_null("Animador") as Animador
	if an:
		an.levantarse = {"t0": an.ahora(), "arriba": arriba, "vel": LEVANTARSE_VEL}
		an.replant = true
	ragdoll.terminar(0.35)
	ragdoll = null
	# mientras se levanta no choca con una moto caída que tenga al lado (el cuerpo que la sostenía desaparece y la
	# moto se recoloca; si chocaran, el jugador la empujaría como un muro)
	for mt in get_tree().get_nodes_in_group("motos"):
		var fis = mt.get("_fisica")
		if fis != null and is_instance_valid(fis) and ((fis as Node3D).global_position - global_position).length() < 9.0:
			add_collision_exception_with(fis)
			_sin_choque_motos.append(fis)
