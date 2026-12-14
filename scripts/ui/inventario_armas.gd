extends CanvasLayer
## Dos vistas del inventario del Arsenal con una escala de tiempo compartida.
const FACTOR_TIEMPO := 0.2
const RADIO_INTERIOR := 76.0
const RADIO_EXTERIOR := 204.0
const SEPARACION := 0.035
var _indices_rueda: Array[int] = []

var _filtro: ColorRect
var _transicion: Tween
var _intensidad := 0.0

var arsenal: Arsenal
var _raiz: ColorRect
var _centro: CenterContainer
var _raton_anterior := Input.MOUSE_MODE_CAPTURED
var _rueda := false
var _escala_anterior := 1.0
var _velocidad_audio_anterior := 1.0


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	_filtro = ColorRect.new()
	_filtro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ui/efecto_rueda.gdshader")
	_filtro.material = mat
	_filtro.hide()
	add_child(_filtro)
	_filtro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz = ColorRect.new()
	_raiz.color = Color(0.025, 0.035, 0.04, 0.87)
	_raiz.theme = EstiloUI.tema()
	_raiz.hide()
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centro = CenterContainer.new()
	_raiz.add_child(_centro)
	_centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


var _sector_mando := -1
var _disco_mando: Control
var _aviso := ""
var _stick_activo := false
var _con_mando := false
var _ultima_arma := ""
var _ultimo_tick := -100


func _resaltar(i: int) -> void:
	if i != _sector_mando:
		_sector_mando = i
		var ahora := Time.get_ticks_msec()
		if i >= 0 and ahora - _ultimo_tick >= 70 and not arsenal.arma_en_hueco(Armas.SLOTS[_indices_rueda[i]].Id).is_empty():
			_ultimo_tick = ahora
			Efectos.sonido(self, "UiTick", null, 0.16)
		_aviso = ""
		_disco_mando.queue_redraw()


func _recorrer(sentido: int) -> void:
	var n := _indices_rueda.size()
	var i := _sector_mando
	if i == -1 and sentido < 0:
		i = 0
	for paso in n:
		i = posmod(i + sentido, n)
		if not arsenal.arma_en_hueco(Armas.SLOTS[_indices_rueda[i]].Id).is_empty():
			_resaltar(i)
			return


func _entrada_rueda(e: InputEvent) -> bool:
	var boton := -1
	var tecla := -1
	if e is InputEventJoypadButton and e.pressed:
		boton = e.button_index
		_con_mando = true
	elif e is InputEventKey and e.pressed and not e.echo:
		tecla = e.physical_keycode if e.physical_keycode else e.keycode
		_con_mando = false
	elif e is InputEventMouseMotion or e is InputEventMouseButton:
		_con_mando = false
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_RIGHT:
				_cerrar()
			elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_recorrer(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			elif e.button_index == MOUSE_BUTTON_LEFT:
				var delta := _desplazamiento(e.position)
				_resaltar(_sector(delta))
				if delta.length() < RADIO_INTERIOR:
					_guardar()
				elif _sector_mando >= 0:
					_elegir(_indices_rueda[_sector_mando])
		elif e is InputEventMouseMotion:
			_resaltar(_sector(_desplazamiento(e.position)))
		return true
	else:
		return false
	_disco_mando.queue_redraw()
	if boton in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN] or tecla in [KEY_RIGHT, KEY_DOWN]:
		_recorrer(1)
	elif boton in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP] or tecla in [KEY_LEFT, KEY_UP]:
		_recorrer(-1)
	elif boton == JOY_BUTTON_A or tecla in [KEY_ENTER, KEY_KP_ENTER]:
		if _sector_mando >= 0:
			_elegir(_indices_rueda[_sector_mando])
	elif boton == JOY_BUTTON_X or tecla == KEY_SPACE:
		_guardar()
	else:
		return false
	return true


func _input(evento: InputEvent) -> void:
	if abierto() and _rueda and _entrada_rueda(evento):
		get_viewport().set_input_as_handled()
		return
	if evento is InputEventJoypadButton and evento.pressed:
		if abierto() and evento.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
			_cerrar()
			get_viewport().set_input_as_handled()
			return
	evento = Mando.tecla_equivalente(evento, {JOY_BUTTON_LEFT_SHOULDER: KEY_TAB, JOY_BUTTON_BACK: KEY_I})
	if not evento is InputEventKey or not evento.pressed or evento.echo:
		return
	var tecla: int = evento.physical_keycode if evento.physical_keycode else evento.keycode
	if _raiz.visible:
		if tecla == KEY_ESCAPE or tecla == (KEY_TAB if _rueda else KEY_I):
			_cerrar()
		elif tecla in [KEY_I, KEY_TAB]:
			_mostrar(tecla == KEY_TAB)
		else:
			return
	elif tecla in [KEY_I, KEY_TAB] and not get_tree().paused and arsenal.J.health > 0 and arsenal.cambio_mochila.is_empty():
		_mostrar(tecla == KEY_TAB)
	else:
		return
	get_viewport().set_input_as_handled()


func abierto() -> bool:
	return is_instance_valid(_raiz) and _raiz.visible


func _process(_dt: float) -> void:
	if abierto() and _rueda and is_instance_valid(_disco_mando):
		if _ultima_arma != arsenal.equipado or (_aviso == "Recarga en curso" and arsenal.recargando <= 0.0):
			_ultima_arma = arsenal.equipado
			_aviso = ""
			_disco_mando.queue_redraw()
		var eje := Mando.palanca(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		if eje.length() < 0.22:
			_stick_activo = false
		elif eje.length() > 0.42 or _stick_activo:
			_stick_activo = true
			_con_mando = true
			_resaltar(_sector_palanca(eje))
	if abierto() and (arsenal.J.health <= 0 or get_tree().paused):
		_cerrar()


func _exit_tree() -> void:
	if abierto():
		_cerrar(false)


func _retirar_disco() -> void:
	if is_instance_valid(_disco_mando):
		_disco_mando.hide()
		_disco_mando.queue_free()
		_disco_mando = null


func _mostrar(rueda: bool) -> void:
	_retirar_disco()
	_aviso = ""
	_stick_activo = false
	_con_mando = Mando.dispositivo() >= 0
	arsenal.cancelar_pedidos()
	_sector_mando = -1
	if not _raiz.visible:
		arsenal.cc_espacio(false)
		_raton_anterior = Input.mouse_mode
		arsenal.J.firing = false
		arsenal.J.aiming = false
		arsenal.J._apuntar_pedido = false
		arsenal.impacto.soltar()
		_escala_anterior = Engine.time_scale
		Engine.time_scale = _escala_anterior * FACTOR_TIEMPO
		_velocidad_audio_anterior = AudioServer.playback_speed_scale
		AudioServer.playback_speed_scale = _velocidad_audio_anterior * FACTOR_TIEMPO
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_raiz.show()
		Efectos.sonido(self, "UiOpen", null, 0.31)
	_rueda = rueda
	_raiz.color.a = 0.23 if rueda else 0.72
	_animar_filtro(rueda)
	for hijo in _centro.get_children():
		_centro.remove_child(hijo)
		hijo.queue_free()
	if rueda:
		_crear_rueda()
		return
	var pila := VBoxContainer.new()
	pila.add_theme_constant_override("separation", 12)
	_centro.add_child(pila)
	var titulo := EstiloUI.titulo("INVENTARIO", 26)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pila.add_child(titulo)
	var capacidad := Label.new()
	capacidad.text = "%d / %d armas · %s" % [arsenal.inventario.size(), arsenal.capacidad(), "Mochila puesta" if arsenal.mochila_puesta else "Sin mochila"]
	pila.add_child(capacidad)
	for i in Armas.SLOTS.size():
		var id: String = Armas.SLOTS[i].Id
		if not arsenal.mochila_puesta and id in ["Corta3", "BlancaLarga"]:
			continue
		var fila := Label.new()
		fila.text = _texto_hueco(i, true)
		pila.add_child(fila)
	var accion := "Quitar mochila · dejar el excedente en el suelo" if arsenal.mochila_puesta else "Ponerse la mochila"
	var boton_mochila := EstiloUI.boton(accion, func():
		_cerrar()
		arsenal.solicitar_mochila()
	)
	boton_mochila.disabled = not arsenal.mochila_puesta and not arsenal.mochila_al_alcance()
	pila.add_child(boton_mochila)
	var cerrar := EstiloUI.boton("Cerrar · Esc", _cerrar)
	cerrar.alignment = HORIZONTAL_ALIGNMENT_CENTER
	pila.add_child(cerrar)
	if Mando.dispositivo() >= 0:
		cerrar.grab_focus()


func _animar_filtro(visible_filtro: bool) -> void:
	if _transicion != null:
		_transicion.kill()
	if not visible_filtro and not _filtro.visible:
		return
	_filtro.show()
	var mat := _filtro.material as ShaderMaterial
	_transicion = create_tween().set_ignore_time_scale(true)
	_transicion.tween_method(func(valor: float):
		_intensidad = valor
		mat.set_shader_parameter("intensidad", valor)
	, _intensidad, 1.0 if visible_filtro else 0.0, 0.16)
	if not visible_filtro:
		_transicion.tween_callback(_filtro.hide)


func _crear_rueda() -> void:
	_ultima_arma = arsenal.equipado
	_indices_rueda.clear()
	for i in Armas.SLOTS.size():
		if arsenal.mochila_puesta or Armas.SLOTS[i].Id in ["Corta", "Corta2", "Larga"]:
			_indices_rueda.append(i)
	_disco_mando = Control.new()
	_disco_mando.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_disco_mando)
	_disco_mando.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# El fundido dura lo mismo con el tiempo ralentizado y deja pulsar de inmediato.
	_disco_mando.modulate.a = 0.35
	var entrada := _disco_mando.create_tween().set_ignore_time_scale(true)
	entrada.tween_property(_disco_mando, "modulate:a", 1.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_disco_mando.draw.connect(_dibujar_rueda)
	_disco_mando.resized.connect(_disco_mando.queue_redraw)


func _escala() -> float:
	var tam := _disco_mando.size
	return clampf(minf(tam.x / 480.0, tam.y / 520.0), 0.1, 1.6)


func _desplazamiento(pos: Vector2) -> Vector2:
	return (pos - _disco_mando.size * 0.5) / _escala()


func _rotulo(texto: String, pos: Vector2, tam: int, color: Color, ancho: float) -> void:
	var fuente := _disco_mando.get_theme_default_font()
	while tam > 10 and fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ancho:
		tam -= 1
	_disco_mando.draw_string(fuente, pos + Vector2(-ancho * 0.5, tam * 0.34), texto, HORIZONTAL_ALIGNMENT_CENTER, ancho, tam, color)


func _dibujar_rueda() -> void:
	var d := _disco_mando
	d.draw_set_transform(d.size / 2.0, 0.0, Vector2.ONE * _escala())
	var oro := Color("ffc269")
	var gris := Color("a7b6bd")
	var blanco := Color("faf6ed")
	var paso := TAU / _indices_rueda.size()
	var accion := "GUARDAR" if arsenal.armado() else "SIN ARMA"
	var destino := arsenal.equipado if arsenal.armado() else "Manos libres"
	_rotulo("E Q U I P O", Vector2(0,-232), 17, blanco, 220)
	for i in _indices_rueda.size():
		var id: String = Armas.SLOTS[_indices_rueda[i]].Id
		var nombre := arsenal.arma_en_hueco(id)
		var vacio := nombre.is_empty()
		var activo := not vacio and nombre == arsenal.equipado
		var foco := i == _sector_mando
		var ang := -PI / 2.0 + i * paso
		var pos := Vector2.from_angle(ang) * 139.0
		var pol := _poligono_sector(Vector2.ZERO, i)
		var fondo := Color("10171dea") if not vacio else Color("10171dbd")
		d.draw_colored_polygon(pol, Color("634522f5") if foco else fondo)
		pol.append(pol[0])
		d.draw_polyline(pol, oro if foco else Color("62717a"), 1.5, true)
		if activo or foco:
			var arco := paso * 0.5 - SEPARACION
			d.draw_arc(Vector2.ZERO, RADIO_EXTERIOR - 4, ang - arco, ang + arco, 48, oro if activo else blanco, 5.0, true)
		var categoria := "CORTA" if id.begins_with("Corta") else "LARGA"
		_rotulo("EN MANO" if activo else categoria, pos - Vector2(0,21), 12, oro if activo else gris, 96)
		_rotulo(nombre if not vacio else "Vacío", pos, 19, blanco if not vacio else gris, 105)
		if not vacio:
			var detalle := _texto_hueco(_indices_rueda[i], false).split("\n")
			_rotulo(detalle[1] if detalle.size() > 1 else "CONTACTO", pos + Vector2(0,22), 13, gris, 94)
		if foco:
			destino = categoria if vacio else nombre
			accion = "VACÍO" if vacio else ("GUARDAR" if activo else "EQUIPAR")
	d.draw_circle(Vector2.ZERO, 68, Color("0c1116f5"), true, -1, true)
	d.draw_arc(Vector2.ZERO, 68, 0, TAU, 80, oro, 1.5, true)
	_rotulo(accion, Vector2(0,-10), 16, oro, 112)
	_rotulo(destino, Vector2(0,12), 13, blanco, 108)
	var ayuda := "Cruceta / stick   ·   A / × elegir   ·   X / □ guardar   ·   B / ○ cerrar" if _con_mando else "Clic / Intro elegir   ·   Espacio guardar   ·   Esc cerrar"
	_rotulo(_aviso if _aviso else ayuda, Vector2(0,232), 15, oro if _aviso else blanco, 452)


func _poligono_sector(centro: Vector2, indice: int) -> PackedVector2Array:
	var angulo := -PI / 2.0 + indice * TAU / _indices_rueda.size()
	var puntos := PackedVector2Array()
	var semi := PI / _indices_rueda.size() - SEPARACION
	for paso in range(21):
		var direccion := Vector2.from_angle(angulo + lerpf(-semi, semi, paso / 20.0))
		puntos.append(centro + direccion * RADIO_EXTERIOR)
	for paso in range(20, -1, -1):
		var direccion := Vector2.from_angle(angulo + lerpf(-semi, semi, paso / 20.0))
		puntos.append(centro + direccion * RADIO_INTERIOR)
	return puntos


# Las separaciones son decorativas para la palanca. Al apuntar justo hacia
# abajo entre dos sectores conservar el contiguo, nunca uno del otro lado.
func _sector_palanca(eje: Vector2) -> int:
	var paso := TAU / _indices_rueda.size()
	var angulo := eje.angle() + PI / 2.0
	if _sector_mando >= 0 and absf(wrapf(angulo - _sector_mando * paso, -PI, PI)) <= paso * 0.5 + 0.07:
		return _sector_mando
	return posmod(roundi(angulo / paso), _indices_rueda.size())


func _sector(desde_centro: Vector2) -> int:
	var radio := desde_centro.length()
	if radio < RADIO_INTERIOR or radio > RADIO_EXTERIOR:
		return -1
	var angulo := desde_centro.angle() + PI / 2.0
	var paso := TAU / _indices_rueda.size()
	var indice := roundi(angulo / paso)
	if absf(angulo - indice * paso) > paso / 2.0 - SEPARACION:
		return -1
	return posmod(indice, _indices_rueda.size())


func _texto_hueco(i: int, detalle: bool) -> String:
	var hueco: Dictionary = Armas.SLOTS[i]
	var item: Dictionary = arsenal.inventario.get(hueco.Id, {})
	var nombre: String = item.get("name", "Vacío")
	var texto := "%s  ·  %s" % [hueco.Name, nombre] if detalle else nombre
	if not item.is_empty() and Armas.WEAPONS[nombre].Kind == "Gun":
		var municion := "%d / %s" % [item.mag, "∞" if arsenal.balas_infinitas else str(item.reserve)]
		texto += "  ·  " + municion + " balas" if detalle else "\n" + municion
	if detalle and not item.is_empty() and arsenal.equipado == nombre:
		texto += "  ✓"
	return texto


func _elegir(i: int) -> void:
	if arsenal.arma_en_hueco(Armas.SLOTS[i].Id).is_empty():
		return
	if arsenal.select_slot(i):
		_cerrar()
	else:
		_aviso = "Espera a terminar la acción"
		if arsenal.recargando > 0.0:
			_aviso = "Recarga en curso"
		elif arsenal.J.moto != null and not Armas.en_moto(arsenal.arma_en_hueco(Armas.SLOTS[i].Id)):
			_aviso = "En moto solo puedes equipar armas de una mano"
		elif arsenal.J.stance == 2:
			_aviso = "No disponible en esta postura"
		_disco_mando.queue_redraw()


func _guardar() -> void:
	for i in Armas.SLOTS.size():
		if arsenal.arma_en_hueco(Armas.SLOTS[i].Id) == arsenal.equipado:
			_elegir(i)
			return


func _cerrar(animar := true) -> void:
	if not abierto():
		return
	_retirar_disco()
	if _raiz.visible and animar:
		Efectos.sonido(self, "UiClose", null, 0.29)
	_raiz.hide()
	if animar:
		_animar_filtro(false)
	arsenal.impacto.soltar()
	Engine.time_scale = _escala_anterior
	AudioServer.playback_speed_scale = _velocidad_audio_anterior
	if not get_tree().paused:
		Input.mouse_mode = _raton_anterior
