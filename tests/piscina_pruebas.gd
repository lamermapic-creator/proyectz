extends SceneTree
## Comprueba la piscina desde la escena jugable y la evolución del campo de agua.
const Campo := preload("res://scripts/nivel/superficie_agua.gd")

func _initialize() -> void:
	probar.call_deferred()


func tecla(codigo: Key, pulsada: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = codigo
	e.pressed = pulsada
	Input.parse_input_event(e)


func esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


func _correr_en_circulo(j: Jugador, agua: Node, suelo: Vector3) -> bool:
	j.teletransportar(suelo + Vector3.RIGHT * 3.3, 0.0)
	await esperar(14)
	var inicio := j.global_position
	var anterior := inicio
	var distancia := 0.0
	var altura := 0.0
	var estela_recta := false
	tecla(KEY_W, true)
	tecla(KEY_SHIFT, true)
	for i in 270:
		j.yaw = float(i) * TAU / 270.0
		await physics_frame
		distancia += Rbx.flat(j.global_position - anterior).length()
		anterior = j.global_position
		altura = maxf(altura, agua._superficie.altura_maxima)
		estela_recta = estela_recta or agua._emisores.has(j.get_instance_id()) or not agua._estelas.is_empty()
	tecla(KEY_W, false)
	tecla(KEY_SHIFT, false)
	var cierre := Rbx.flat(j.global_position - inicio).length()
	await esperar(220)
	var disipa: bool = agua._superficie.altura_maxima < 0.0001
	print("GIRO_AGUA recorrido=", snappedf(distancia, 0.01), " cierre=", snappedf(cierre, 0.01),
		" cresta=", snappedf(altura, 0.001), " estela_recta=", estela_recta, " disipa=", disipa)
	return distancia > 10.0 and cierre < distancia * 0.28 and altura > 0.024 and not estela_recta and disipa


func _probar_desplazamiento() -> bool:
	var campo := Campo.new()
	campo.preparar(Vector2.ZERO, Vector2(24.0, 130.0), Vector2.ZERO)
	var punto := Vector2(1.3, 4.0)
	campo.empujar(punto, Vector2.RIGHT, 0.54, 3.8)
	campo.avanzar(Campo.INTERVALO)
	var antes := campo.muestra(punto)
	var origen := campo.origen
	campo.enfocar(Vector2(0, 6))
	var despues := campo.muestra(punto)
	print("CAMPO_DESPLAZADO antes=", antes, " después=", despues)
	return absf(antes) > 0.01 and campo.origen != origen and is_equal_approx(antes, despues)


func _probar_superficie() -> bool:
	var junto_a_muro := Campo.new()
	var abierto := Campo.new()
	var cancelado := Campo.new()
	junto_a_muro.preparar(Vector2.ZERO, Vector2(9.2, 18.4), Vector2.ZERO)
	abierto.preparar(Vector2.ZERO, Vector2(18.4, 18.4), Vector2.ZERO)
	cancelado.preparar(Vector2.ZERO, Vector2(9.2, 18.4), Vector2.ZERO)
	var fuente := Vector2(3.45, 0.23)
	var sonda := Vector2(1.84, 0.23)
	for agua in [junto_a_muro, abierto, cancelado]:
		agua.empujar(fuente, Vector2.RIGHT, 0.5, 5.3)
	cancelado.empujar(fuente, Vector2.RIGHT, 0.5, -5.3)
	var rebote := 0.0
	var viaja := 0.0
	var vuelo := false
	for i in 34:
		for agua in [junto_a_muro, abierto, cancelado]:
			agua.avanzar(Campo.INTERVALO)
		var nivel := junto_a_muro.muestra(sonda)
		if i < 3:
			vuelo = vuelo or absf(nivel) > 0.02
		else:
			viaja = maxf(viaja, absf(nivel))
		rebote = maxf(rebote, absf(nivel - abierto.muestra(sonda)))
	var cancela := cancelado.altura_maxima < 0.0001
	var fuera := junto_a_muro.muestra(Vector2(5.4, 0.23)) == 0.0
	print("CAMPO_AGUA propagación=", viaja, " reflejo=", rebote, " cancela=", cancela, " fuera=", fuera)
	return not vuelo and viaja > 0.01 and rebote > 0.004 and cancela and fuera


func probar() -> void:
	change_scene_to_file("res://escenas/pruebas_movimiento.tscn")
	await scene_changed
	var j: Jugador = current_scene.get_node("Jugador")
	var agua := current_scene.get_node("Geometria/PiscinaPruebas/Agua")
	var suelo: Vector3 = agua.global_position - Vector3.UP * (0.45 / 0.31)
	j.invencible = true
	j.teletransportar(suelo, 0.0)
	await esperar(12)
	var vadeando := j.profundidad_agua > 1.05
	tecla(KEY_W, true)
	var altura := 0.0
	for i in 81:
		await physics_frame
		altura = maxf(altura, agua._superficie.altura_maxima)
	tecla(KEY_W, false)
	var mover_superficie := altura > 0.012
	await esperar(220)
	var silencio: bool = agua._superficie.altura_maxima < 0.0001
	var giro := await _correr_en_circulo(j, agua, suelo)
	var centro: Vector3 = agua.global_position
	var limite: bool = agua.contiene_xz(centro) and not agua.contiene_xz(Vector3.ZERO)
	var interaccion := _probar_superficie() and _probar_desplazamiento()
	var ok := interaccion and giro and mover_superficie and vadeando and silencio and limite
	print("PISCINA_PRUEBAS vadeo=", vadeando, " superficie=", mover_superficie,
		" disipa=", silencio, " interacción=", interaccion, " límite=", limite, " fallos=", int(not ok))
	current_scene.queue_free()
	await process_frame
	quit(int(not ok))
