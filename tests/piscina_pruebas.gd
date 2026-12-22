extends SceneTree
## Comprueba la piscina desde la escena jugable y las ondas generadas por los pasos reales.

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
	var pulsos := 0
	var estela_recta := false
	tecla(KEY_W, true)
	tecla(KEY_SHIFT, true)
	for i in 270:
		j.yaw = float(i) * TAU / 270.0
		await physics_frame
		distancia += Rbx.flat(j.global_position - anterior).length()
		anterior = j.global_position
		pulsos = maxi(pulsos, agua._pulsos.size())
		estela_recta = estela_recta or agua._emisores.has(j.get_instance_id()) or not agua._estelas.is_empty()
	tecla(KEY_W, false)
	tecla(KEY_SHIFT, false)
	var cierre := Rbx.flat(j.global_position - inicio).length()
	await esperar(100)
	var disipa: bool = agua._pulsos.is_empty()
	print("GIRO_AGUA recorrido=", snappedf(distancia, 0.01), " cierre=", snappedf(cierre, 0.01),
		" ondas=", pulsos, " estela_recta=", estela_recta, " disipa=", disipa)
	return distancia > 10.0 and cierre < distancia * 0.28 and pulsos >= 3 and not estela_recta and disipa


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
	await esperar(81)
	tecla(KEY_W, false)
	var pisadas: PackedVector4Array = agua._pulsos.duplicate()
	var pasos := pisadas.size() >= 2
	var huellas_distintas := false
	for i in range(1, pisadas.size()):
		huellas_distintas = huellas_distintas or absf(pisadas[i].x - pisadas[i - 1].x) > 0.16
	await esperar(100)
	var silencio: bool = agua._pulsos.is_empty()
	var giro := await _correr_en_circulo(j, agua, suelo)
	var lado: Vector3 = agua.global_position + Vector3.RIGHT * (agua.ancho_agua * 0.5 - 0.65)
	lado.y -= 0.62
	agua.paso_en_agua(lado, Vector3.FORWARD * 3.2, 0.8)
	var pulsos: PackedVector4Array = agua._pulsos
	var rebote: bool = pulsos.size() == 2 and pulsos[0].x < lado.x + 0.1 and pulsos[1].x > lado.x + 0.9 and pulsos[1].w < pulsos[0].w
	var borde := lado + Vector3.RIGHT * 1.0
	var limite: bool = agua.contiene_xz(lado) and not agua.contiene_xz(borde) and not agua.contiene_xz(Vector3.ZERO)
	var ok := giro and pasos and vadeando and huellas_distintas and silencio and rebote and limite
	print("PISCINA_PRUEBAS vadeo=", vadeando, " pulsos=", pisadas.size(), " huellas=", huellas_distintas,
		" disipa=", silencio, " rebote=", rebote, " límite=", limite, " fallos=", int(not ok))
	current_scene.queue_free()
	await process_frame
	quit(int(not ok))
