class_name Mando
extends RefCounted

const ZONA_MUERTA := 0.18


static func dispositivo() -> int:
	var conectados := Input.get_connected_joypads()
	return conectados[0] if not conectados.is_empty() else -1


static func palanca(x: JoyAxis, y: JoyAxis) -> Vector2:
	var id := dispositivo()
	if id < 0:
		return Vector2.ZERO
	return filtrar(Vector2(Input.get_joy_axis(id, x), Input.get_joy_axis(id, y)))


static func filtrar(valor: Vector2) -> Vector2:
	var magnitud := valor.length()
	return valor.normalized() * smoothstep(ZONA_MUERTA, 1.0, magnitud)


static func gatillo(eje: JoyAxis) -> float:
	var id := dispositivo()
	return smoothstep(0.12, 1.0, Input.get_joy_axis(id, eje)) if id >= 0 else 0.0


static func pulsado(boton: JoyButton) -> bool:
	var id := dispositivo()
	return id >= 0 and Input.is_joy_button_pressed(id, boton)


static func tecla_equivalente(evento: InputEvent, asignacion: Dictionary) -> InputEvent:
	if not evento is InputEventJoypadButton or not asignacion.has(evento.button_index):
		return evento
	var tecla := InputEventKey.new()
	tecla.physical_keycode = asignacion[evento.button_index]
	tecla.pressed = evento.pressed
	return tecla


static func configurar_interfaz() -> void:
	for accion in ["ui_accept", "ui_cancel"]:
		var evento := InputEventJoypadButton.new()
		evento.device = -1
		evento.button_index = JOY_BUTTON_A if accion == "ui_accept" else JOY_BUTTON_B
		if not InputMap.action_has_event(accion, evento):
			InputMap.action_add_event(accion, evento)
