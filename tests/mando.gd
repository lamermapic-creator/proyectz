extends SceneTree

func _initialize() -> void:
	probar.call_deferred()


func boton(indice: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = indice
	e.pressed = true
	Input.parse_input_event(e)
	var suelto := e.duplicate() as InputEventJoypadButton
	suelto.pressed = false
	Input.parse_input_event(suelto)


func probar() -> void:
	var fallos := 0
	if Mando.filtrar(Vector2(0.12, 0.10)) != Vector2.ZERO:
		fallos += 1
	if not is_equal_approx(Mando.filtrar(Vector2.ONE).length(), 1.0):
		fallos += 1
	change_scene_to_file("res://escenas/pruebas_movimiento.tscn")
	await scene_changed
	await process_frame
	var j: Jugador = current_scene.get_node("Jugador")
	boton(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	if not j.arsenal.interfaz.abierto():
		fallos += 1
	boton(JOY_BUTTON_B)
	await process_frame
	if j.arsenal.interfaz.abierto() or j.stance != 0:
		fallos += 1
	boton(JOY_BUTTON_BACK)
	await process_frame
	if not j.arsenal.interfaz.abierto() or j.arsenal.interfaz._rueda:
		fallos += 1
	boton(JOY_BUTTON_B)
	await process_frame
	boton(JOY_BUTTON_B)
	await process_frame
	if j.stance != 1:
		fallos += 1
	boton(JOY_BUTTON_START)
	await process_frame
	if not paused:
		fallos += 1
	boton(JOY_BUTTON_START)
	await process_frame
	if paused:
		fallos += 1
	change_scene_to_file("res://escenas/menu_principal.tscn")
	await scene_changed
	await process_frame
	var menu := current_scene
	var opciones: Button = menu._botones.get_child(1)
	boton(JOY_BUTTON_DPAD_DOWN)
	await process_frame
	if not opciones.has_focus():
		fallos += 1
	boton(JOY_BUTTON_A)
	await process_frame
	if not menu._opciones.visible:
		fallos += 1
	boton(JOY_BUTTON_B)
	await process_frame
	if not menu._cerrando:
		fallos += 1
	print("MANDO comprobaciones=11 fallos=", fallos)
	quit(fallos)
