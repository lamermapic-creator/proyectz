extends SceneTree
## Ejecutar con --headless --fixed-fps 60. Incluye arranque, marcha y frenada.

func _initialize() -> void:
	_medir.call_deferred()


func _medir() -> void:
	# Un ataque o derribo introduce una rotación ajena al ciclo de marcha.
	var nivel := (load("res://escenas/pruebas_movimiento.tscn") as PackedScene).instantiate()
	nivel.set_meta("sin_zombis", true)
	root.add_child(nivel)
	current_scene = nivel
	await process_frame
	var j: Jugador = current_scene.get_node("Jugador")
	j.teletransportar(Vector3(-100, 0, 100), 0.0)
	var fallos := 0
	for modo in ["cojera", "agachado", "normal"]:
		j.health = j.max_health * (0.25 if modo == "cojera" else 1.0)
		j.set_stance(1 if modo == "agachado" else 0)
		for i in 80:
			await process_frame
		var pecho: Node3D = j.rig.P.UpperTorso
		var mano: Node3D = j.rig.P.LeftHand
		var rotacion := pecho.global_basis.get_rotation_quaternion()
		var posicion := mano.global_position - j.global_position
		var giro := 0.0
		var avance := 0.0
		var inicio := j.global_position
		for cuadro in 240:
			if cuadro == 0 or cuadro == 180:
				var tecla := InputEventKey.new()
				tecla.keycode = KEY_W
				tecla.physical_keycode = KEY_W
				tecla.pressed = cuadro == 0
				Input.parse_input_event(tecla)
			await process_frame
			var relativa := mano.global_position - j.global_position
			var actual := pecho.global_basis.get_rotation_quaternion()
			giro = maxf(giro, rad_to_deg(actual.angle_to(rotacion)))
			avance = maxf(avance, posicion.distance_to(relativa))
			posicion = relativa
			rotacion = actual
		print("PESO ", modo, " giro máximo del pecho=", giro, " desplazamiento máximo de la mano=", avance)
		if inicio.distance_to(j.global_position) < 1.0 or giro > 1.0 or avance > 0.16:
			fallos += 1
	print("PESO_MARCHA fallos=", fallos)
	quit(fallos)
