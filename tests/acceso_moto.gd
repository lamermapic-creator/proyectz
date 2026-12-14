extends SceneTree
## Entrar por ambos lados y salir con y sin obstáculos. A 60 Hz se mide
## el recorrido máximo de las cuatro extremidades entre cuadros consecutivos.

func _initialize() -> void:
	probar.call_deferred()


func probar() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	for i in 15:
		await process_frame
	var j := current_scene.get_node("Jugador") as Jugador
	var moto := get_first_node_in_group(Moto.GRUPO) as Moto
	var fallos := 0
	for lado in [-1.0, 1.0]:
		var pie: Vector3 = moto.global_position + moto.derecha() * lado * 2.5
		pie.y = 0
		j.teletransportar(pie, moto.rumbo)
		for i in 18:
			await process_frame
		j.subir_moto(moto)
		var ant := {}
		var pico := 0.0
		for i in 142:
			if i == 70 and lado > 0:
				var pared := StaticBody3D.new()
				var col := CollisionShape3D.new()
				var forma := BoxShape3D.new()
				forma.size = Vector3(0.5, 12, 5)
				col.shape = forma
				pared.add_child(col)
				current_scene.add_child(pared)
				pared.global_position = moto.global_position - moto.derecha() * 1.9
				pared.rotation.y = moto.rumbo
			if i == 81:
				if j.moto != moto or j._moto_lado != lado:
					fallos += 1
				j.bajar_moto()
				if j._moto_lado != lado:
					fallos += 1
			await process_frame
			for parte in ["LeftFoot", "RightFoot", "LeftHand", "RightHand"]:
				var pos: Vector3 = j.rig.P[parte].global_position
				if ant.has(parte):
					pico = maxf(pico, pos.distance_to(ant[parte]))
				ant[parte] = pos
		print("Acceso lado=", lado, " pico=", pico)
		if j.moto != null or moto.piloto != null or not is_finite(pico) or pico > 0.42:
			fallos += 1
	print("ACCESO_MOTO fallos=", fallos)
	quit(int(fallos > 0))
