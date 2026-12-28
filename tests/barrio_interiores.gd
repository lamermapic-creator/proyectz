extends SceneTree

func _initialize() -> void:
	call_deferred("_probar")


func _probar() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	for i in 4:
		await physics_frame
	var director := current_scene.get_node("Zombis") as DirectorZombis
	var mapa := director.get_world_3d().navigation_map
	for i in 120:
		if NavigationServer3D.map_get_iteration_id(mapa) > 0 and NavigationServer3D.map_get_closest_point_owner(mapa, Vector3.ZERO) == director.region.get_rid():
			break
		await physics_frame
	var posiciones := {}
	for z in director.zombis():
		posiciones[z.global_position.round()] = true
	if posiciones.size() != 28 or get_nodes_in_group(Moto.GRUPO).size() != 5:
		printerr("MAL población del Canal")
		quit(1)
		return
	var izq := director.zombis()[1] as Zombi
	var der := director.zombis()[2] as Zombi
	var meta := Vector3(0, 3.1, 35)
	var a := izq._interceptar(meta, Vector3.FORWARD * 4)
	var b := der._interceptar(meta, Vector3.FORWARD * 4)
	print("Pinza ", a, " ", b)
	if a.x * b.x >= 0 or a.z >= meta.z or b.z >= meta.z:
		printerr("MAL interceptación")
		quit(1)
		return
	var j := current_scene.get_node("Jugador") as Jugador
	for i in current_scene.EDIFICIOS.size():
		var casa := current_scene.get_node("Casa%d" % i) as Node3D
		var entrada := casa.to_global(Vector3(0,0,17))
		var dentro := casa.to_global(Vector3(0, 0, 5))
		var ruta := NavigationServer3D.map_get_path(mapa, Vector3.ZERO, dentro, true)
		if ruta.is_empty() or ruta[-1].distance_to(dentro) > 1.5:
			printerr("MAL ruta a casa ", i, " ", ruta)
			quit(1)
			return
		var salida := casa.to_global(Vector3(0, 0, -15))
		var paso := NavigationServer3D.map_get_path(mapa, dentro, salida, true)
		if paso.size() < 2 or paso[-1].distance_to(salida) > 1.5:
			printerr("MAL salida posterior de casa ", i)
			quit(1)
			return
		var pared := j.raycast(casa.to_global(Vector3(-7, 3, 1)), casa.global_basis * Vector3(0, 0, -5))
		if pared.is_empty():
			printerr("MAL mampara de casa ", i)
			quit(1)
			return
		j.teletransportar(entrada, casa.rotation.y)
		var tecla := InputEventKey.new()
		tecla.physical_keycode = KEY_W
		tecla.pressed = true
		Input.parse_input_event(tecla)
		for k in 150:
			await physics_frame
		tecla.pressed = false
		Input.parse_input_event(tecla)
		var local := casa.to_local(j.global_position)
		print("Casa ",i," interior ",local)
		if local.z >= 12 or local.z < -13 or local.y < 0:
			quit(1)
			return
		var hallado := false
		for item in j.arsenal.suelo:
			if item.name == current_scene.EQUIPO_CASAS[current_scene.EDIFICIOS[i][3]] and casa.to_local(item.nodo.global_position).length() < 8:
				hallado = true
		if not hallado:
			printerr("MAL equipo casa ", i)
			quit(1)
			return
	var disponibles := {}
	for item in j.arsenal.suelo:
		disponibles[item.name] = true
	for item in j.arsenal.inventario.values():
		disponibles[item.name] = true
	var fallos := 0
	for nombre in Armas.WEAPONS:
		if not disponibles.has(nombre):
			printerr("MAL falta ", nombre)
			fallos += 1
	for xz in [Vector2(-10, 57), Vector2(-10, 39), Vector2(10, 34), Vector2(12, 47)]:
		var hit := j.raycast(Vector3(xz.x, 12, xz.y), Vector3.DOWN * 14)
		if hit.is_empty() or hit.position.y < 2.7:
			fallos += 1
	# Verificar las funciones del jugador en el propio mapa, además de las formas.
	j.teletransportar(Vector3(-10, 0, 59.3), 0)
	for i in 12:
		await physics_frame
	var salto = j.find_vault()
	if salto == null or not j.start_vault(salto):
		printerr("MAL inicio de salto sobre la barrera")
		fallos += 1
	for i in 90:
		await physics_frame
	if j.vaulting != null or j.global_position.z >= 56.3:
		printerr("MAL fin del salto ", j.global_position)
		fallos += 1
	j.teletransportar(Vector3(-10, 0, 41.0), 0)
	j.arsenal.select_slot(1)
	for i in 70:
		await physics_frame
	j.arsenal.set_rest(true)
	if j.arsenal.rest == null:
		printerr("MAL apoyo en pretil ", j.arsenal.rest_motivo)
		fallos += 1
	j.arsenal.end_rest()
	for x in [-3, 0, 3]:
		if not j.raycast(Vector3(x, 1.5, 81), Vector3(0, 0, -60)).is_empty():
			printerr("MAL carril central ", x)
			fallos += 1
	var taller := current_scene.get_node("Casa2") as Node3D
	var alto := taller.to_global(Vector3(-11, 7.45, -6.5))
	var escaleras := NavigationServer3D.map_get_path(mapa, taller.to_global(Vector3(-11, .22, 11)), alto, true)
	if escaleras.size() < 2 or escaleras[-1].distance_to(alto) > 1.5:
		printerr("MAL ruta al altillo del taller")
		fallos += 1
	j.teletransportar(taller.to_global(Vector3(-12.9, .22, 11.1)), taller.rotation.y)
	var subir := InputEventKey.new()
	subir.physical_keycode = KEY_W
	subir.pressed = true
	Input.parse_input_event(subir)
	for i in 260:
		await physics_frame
	subir.pressed = false
	Input.parse_input_event(subir)
	if taller.to_local(j.global_position).y < 9.9:
		printerr("MAL recorrido del jugador al altillo ", taller.to_local(j.global_position))
		fallos += 1
	var mirador := Vector3(124, 0.1, 2)
	var puente := NavigationServer3D.map_get_path(mapa, Vector3(94, 0.2, 0), mirador, true)
	if puente.size() < 2 or puente[-1].distance_to(mirador) > 1.5:
		printerr("MAL ruta por el puente")
		fallos += 1
	# La clínica tiene una albardilla 0,67 studs por encima de la cubierta.
	var clinica := current_scene.get_node("Casa1") as Node3D
	var borde := clinica.to_global(Vector3(0, 11.35, 12.45))
	var normal := clinica.global_basis.z
	j.global_position = j._pos_colgado(borde, normal)
	j.colgarse({"edge": borde, "top": borde.y, "n": normal})
	j.trepar_cornisa()
	var trepa := j.vaulting != null
	for i in 160:
		await physics_frame
	var final := clinica.to_local(j.global_position)
	if not trepa or j.colgado != null or final.z >= 12.0 or final.y < 12.5:
		printerr("MAL subir a la cubierta de la clínica ", final)
		fallos += 1
	print("BARRIO casas=16 equipo=", disponibles.size(), " fallos=", fallos)
	quit(int(fallos > 0))
