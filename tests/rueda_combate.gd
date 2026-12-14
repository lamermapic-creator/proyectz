extends SceneTree
## Rueda completa en el nivel real y encadenamiento de acciones a pie.
var fallos := 0
var total := 0

func _initialize() -> void:
	probar.call_deferred()

func verificar(ok: bool, caso: String) -> void:
	total += 1
	if not ok:
		fallos += 1
		printerr("MAL rueda ", caso)

func boton(id: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = id
	e.pressed = true
	root.push_input(e)
	e.pressed = false
	root.push_input(e)

func probar() -> void:
	change_scene_to_file("res://escenas/pruebas_movimiento.tscn")
	await scene_changed
	for i in 20:
		await process_frame
	var j := current_scene.get_node("Jugador") as Jugador
	var a := j.arsenal
	var r = a.interfaz
	var tiempo := Engine.time_scale
	var audio := AudioServer.playback_speed_scale
	boton(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	verificar(r.abierto() and r._indices_rueda.size() == 5, "abrir con mochila")
	verificar(is_equal_approx(Engine.time_scale, tiempo * 0.2), "tiempo de selección")
	boton(JOY_BUTTON_A)
	verificar(r.abierto(), "confirmar sin selección no cierra")
	boton(JOY_BUTTON_DPAD_LEFT)
	verificar(r._sector_mando == 3, "saltar huecos vacíos hacia atrás")
	boton(JOY_BUTTON_DPAD_RIGHT)
	verificar(r._sector_mando == 0, "volver al primero")
	verificar(r._sector_palanca(Vector2.DOWN) in [2, 3], "abajo no mantiene la selección superior")
	r._resaltar(2)
	verificar(r._sector_palanca(Vector2.DOWN) == 2, "estabilidad entre dos sectores")
	r._resaltar(0)
	a.recargando = a.ahora() + 0.5
	boton(JOY_BUTTON_A)
	verificar(r.abierto() and not r._aviso.is_empty(), "recarga bloquea y explica")
	a.recargando = 0.0
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = r._disco_mando.size * 0.5 + Vector2.from_angle(-PI / 2 + TAU * 2 / 5) * 135 * r._escala()
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)
	verificar(not r.abierto() and a.equipado == "Cuchillo", "clic sobre el sector dibujado")
	verificar(Engine.time_scale == tiempo and is_equal_approx(AudioServer.playback_speed_scale, audio), "restaurar tiempo y sonido")
	for i in 50:
		await process_frame
	a.melee()
	verificar(a.cc.accion != null, "comenzar golpe")
	var inicio := a.last_melee
	for i in 60:
		await process_frame
		if a.ahora() >= inicio + 0.41:
			break
	a.melee()
	a.melee()
	verificar(a._siguiente_golpe != "", "aceptar una petición durante la recuperación")
	for i in 52:
		await process_frame
	verificar(a.last_melee > inicio + 0.49 and a.last_melee < inicio + 0.75 and a._siguiente_golpe.is_empty(), "encadenar solo una vez y respetar espera")
	a.melee()
	j.L.knocked = true
	a._cc_paso(1.0 / 60.0)
	verificar(a.cc.accion == null and a.cc_golpes.is_empty(), "interrumpir sin impacto residual")
	j.L.knocked = false
	r._mostrar(true)
	boton(JOY_BUTTON_X)
	verificar(not r.abierto() and a.switching != null, "guardar con mando")
	for i in 35:
		await process_frame
	verificar(a.equipado.is_empty(), "fin de guardado")
	a.mochila_puesta = false
	r._mostrar(true)
	verificar(r._indices_rueda.size() == 3, "tres sectores sin mochila")
	for i in 3:
		var v := Vector2.from_angle(-PI / 2 + i * TAU / 3) * 140
		verificar(r._sector(v) == i, "sector %s" % i)
	r._mostrar(false)
	r._mostrar(true)
	boton(JOY_BUTTON_B)
	verificar(not r.abierto() and Engine.time_scale == tiempo and j.stance == 0, "cancelar tras alternar vistas")
	print("RUEDA comprobaciones=%d fallos=%d" % [total, fallos])
	quit(int(fallos > 0))
