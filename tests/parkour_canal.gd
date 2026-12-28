extends SceneTree

var fallos := 0

func _initialize() -> void:
	call_deferred("_probar")

func comprobar(ok: bool, mensaje: String) -> void:
	if not ok:
		fallos += 1
		printerr("MAL ", mensaje)

func _probar() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	var j := current_scene.get_node("Jugador") as Jugador
	j.invencible = true
	j.estamina_infinita = true
	for z in current_scene.get_node("Zombis").zombis():
		z.queue_free()
	for lado in [-1, 1]:
		var orilla: float = 114 + lado * 17
		j.teletransportar(Vector3(orilla - lado * 0.92, -4.65, 112.5), -lado * PI / 2)
		for i in 30:
			await physics_frame
		j.jump_or_vault()
		for i in 60:
			await physics_frame
			if j.colgado != null:
				print("Agarre ", j.colgado.edge)
				for k in 16:
					await physics_frame
				var continuo = j._seguir_borde(j.colgado.edge + Vector3.BACK * 0.5, j.colgado.n, j.colgado.top)
				comprobar(continuo != null, "desplazamiento lateral por el pasamanos")
				j.trepar_cornisa()
				break
		for i in 110:
			await physics_frame
		print("Paseo ", j.position)
		comprobar(j.en_suelo and (j.position.x - orilla) * lado > 1.0 and absf(j.position.y - 3.28) < 0.1, "salida del agua")
		for offset in [0.0, 1.94]:
			j.teletransportar(Vector3(orilla + lado * 3.65, 0.18, 125 + offset), lado * PI / 2)
			for i in 35:
				await physics_frame
			j.jump_or_vault()
			for i in 75:
				await physics_frame
			print("Banco ", j.position)
			comprobar(j.en_suelo and absf(j.position.y - 4.71) < 0.1 and absf(j.position.x - orilla - lado * 1.7) < 0.45, "subir al asiento")
		comprobar(j.collision_mask != 0 and j.collision_layer != 0, "recuperar colisiones")
	# Banco despejado en Jardines del Puerto y luego con el paso cortado.
	for cerrado in [false, true]:
		j.teletransportar(Vector3(402, 0.16, 60), -PI / 2)
		if cerrado:
			var muro := StaticBody3D.new()
			var col := CollisionShape3D.new()
			var forma := BoxShape3D.new()
			forma.size = Vector3(0.4, 6, 5)
			col.shape = forma
			muro.add_child(col)
			current_scene.add_child(muro)
			muro.position = Vector3(408.1, 3, 60)
		for i in 20:
			await physics_frame
		j.vel_real = Vector3.RIGHT * 14.9
		j.jump_or_vault()
		comprobar(j.vaulting != null and j.vaulting.get("paso", false) == cerrado, "elegir apoyo según espacio")
		for i in 90:
			await physics_frame
			if j.vaulting == null:
				break
		print("Carrera ", j.position, " cerrado=", cerrado)
		if cerrado:
			comprobar(absf(j.position.x - 406) < 0.4 and j.en_suelo, "apoyo ante muro")
		else:
			comprobar(j.position.x > 407.5 and j.en_suelo and j.vel_real.x > 0, "conservar impulso al cruzar")
	print("PARKOUR_CANAL fallos=", fallos)
	quit(int(fallos > 0))
