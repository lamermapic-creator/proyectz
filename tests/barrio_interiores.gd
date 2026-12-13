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
		if NavigationServer3D.map_get_closest_point_owner(mapa, Vector3.ZERO) == director.region.get_rid():
			break
		await physics_frame
	var posiciones := {}
	for z in director.zombis():
		posiciones[z.global_position.round()] = true
	if posiciones.size() != 12 or get_first_node_in_group(Moto.GRUPO) == null:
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
	for i in 4:
		var casa := current_scene.get_node("Casa%d" % i) as Node3D
		var entrada := casa.to_global(Vector3(0,0,17))
		var dentro := casa.to_global(Vector3(0, 0, 5))
		var ruta := NavigationServer3D.map_get_path(mapa, Vector3.ZERO, dentro, true)
		if ruta.is_empty() or ruta[-1].distance_to(dentro) > 1.5:
			printerr("MAL ruta a casa ", i, " ", ruta)
			quit(1)
			return
		j.teletransportar(entrada,casa.rotation.y)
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
		if current_scene.pendientes.size() != 3 - i or local.z >= 12 or local.z < -13 or local.y < 0:
			quit(1)
			return
	j.teletransportar(current_scene.SALIDA, 0)
	for i in 12:
		await physics_frame
	print("BARRIO completada=", current_scene.completada, " fallos=", 0 if current_scene.completada else 1)
	quit(0 if current_scene.completada else 1)
