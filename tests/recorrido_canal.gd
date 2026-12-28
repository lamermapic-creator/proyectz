extends SceneTree
## Conducción con contacto físico sobre el mapa real y rutas entre orillas.
var fallos := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, caso: String) -> void:
	if not ok:
		fallos += 1
		printerr("MAL Canal ", caso)


func vehiculo(pos: Vector3, angulo: float) -> Moto:
	var m := Moto.new()
	m.position = pos
	m.rotation.y = angulo
	current_scene.add_child(m)
	m.piloto = Node.new()
	m.add_child(m.piloto)
	m.aparcada = false
	m.motor_on = true
	return m


func probar() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	var dz := current_scene.get_node("Zombis") as DirectorZombis
	var mapa: RID = current_scene.get_world_3d().navigation_map
	comprobar(dz.tiempo_horneado_ms == 0, "la malla distribuida debe coincidir con los sólidos")
	for i in 180:
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(mapa) > 0 and NavigationServer3D.map_get_closest_point_owner(mapa, Vector3.ZERO) == dz.region.get_rid():
			break
	for p in current_scene.RONDAS + current_scene.MOTOS:
		comprobar(NavigationServer3D.map_get_closest_point(mapa, p).distance_to(p) < 1.0, "aparición en %s" % p)
	# Desde todos los tramos del cauce hay una escalera a cada orilla.
	for z in [-505, -360, -120, 120, 360, 505]:
		for lado in [-1, 1]:
			var meta := Vector3(114 + lado * 23, 0, z)
			var camino := NavigationServer3D.map_get_path(mapa, Vector3(114, -4.65, z), meta, true)
			comprobar(not camino.is_empty() and camino[-1].distance_to(meta) < 1.0, "salida del cauce hacia %s" % meta)
	# Aislar la calzada. Los atropellos se prueban en contactos_moto.gd.
	for zombi in dz.zombis():
		zombi.queue_free()
	await physics_frame
	await physics_frame
	for z in current_scene.PUENTES:
		var meta := Vector3(150, 0, z)
		var ruta := NavigationServer3D.map_get_path(mapa, Vector3(78, 0, z), meta, true)
		comprobar(not ruta.is_empty() and ruta[-1].distance_to(meta) < 1.0, "sin ruta por puente %s" % z)
		for p in ruta:
			comprobar(absf(p.z - z) < 12, "desvío en puente %s" % z)
		var m := vehiculo(Vector3(78, 0, z + 4), -PI / 2)
		var altura := 0.0
		for i in 210:
			m.paso(1.0 / 60.0, {"gas": 1.0})
			altura = maxf(altura, absf(m.position.y))
			if m.position.x > 148 or m.caida:
				break
		comprobar(m.position.x > 148 and altura < 0.07 and m.velocidad() > 35 and not m.caida, "cruce en moto %s hasta %s" % [z, m.position])
		m.free()

	var moto := vehiculo(Vector3(328, 0, 260), 0)
	var desvio := 0.0
	var giros := Vector2.ZERO
	for i in 1200:
		var pos := moto.global_position
		if pos.z < -242 or moto.caida:
			break
		var destino := clampf(pos.z - 13, -240, 240)
		var objetivo := Vector3(current_scene.eje_astillero(destino), 0, pos.z - 13)
		var delta := moto.adelante().signed_angle_to((objetivo - pos).normalized(), Vector3.UP)
		var gas := clampf((34 - moto.velocidad()) * 0.35, 0, 1)
		moto.paso(1.0 / 60, {"gas": gas, "giro": clampf(-delta * 4.2, -1, 1)})
		desvio = maxf(desvio, absf(pos.x - current_scene.eje_astillero(clampf(pos.z, -240, 240))))
		giros.x = minf(giros.x, moto.rumbo)
		giros.y = maxf(giros.y, moto.rumbo)
	comprobar(not moto.caida and moto.position.z < -242 and desvio < 6.0, "trazado en S hasta %s" % moto.position)
	comprobar(giros.x < -0.32 and giros.y > 0.32, "cambios de sentido con el manillar")
	moto.free()
	# Vuelta de 3.593 studs. Las cuatro rectas son tangentes a sus arcos.
	var pista := PackedVector3Array()
	for i in 4:
		var centro: Vector3 = [Vector3(458, 0, 350), Vector3(-230, 0, 350), Vector3(-230, 0, -350), Vector3(458, 0, -350)][i]
		for j in 41:
			var a := (i + j / 40.0) * PI * 0.5
			pista.append(centro + Vector3(cos(a), 0, sin(a)) * 130)
		var proximo: Vector3 = [Vector3(-230, 0, 480), Vector3(-360, 0, -350), Vector3(458, 0, -480), Vector3(588, 0, 350)][i]
		var fin := pista[-1]
		for j in range(1, 141):
			pista.append(fin.lerp(proximo, j / 140.0))
	var ronda := vehiculo(pista[0], PI)
	var indice := 0
	var max_error := 0.0
	for i in 6500:
		var pos := ronda.global_position
		while indice < pista.size() - 1 and pos.distance_squared_to(pista[indice + 1]) <= pos.distance_squared_to(pista[indice]):
			indice += 1
		max_error = maxf(max_error, pos.distance_to(pista[indice]))
		if indice == pista.size() - 1 or ronda.caida or max_error > 10:
			break
		var objetivo := pista[mini(indice + 4, pista.size() - 1)]
		var giro := ronda.adelante().signed_angle_to((objetivo - pos).normalized(), Vector3.UP)
		ronda.paso(1.0 / 60, {"gas": 1.0, "giro": clampf(-giro * 3.7, -1, 1)})
	comprobar(indice == pista.size() - 1 and max_error < 6.0 and not ronda.caida, "vuelta por la ronda hasta %s, tramo %d, error %s" % [ronda.position, indice, max_error])
	print("RONDA puntos=", indice + 1," distancia_máxima_a_muestra=", max_error," velocidad=", ronda.velocidad())
	ronda.free()
	print("RECORRIDO_CANAL puentes=", current_scene.PUENTES.size()," desvío=", desvio," giros=", giros," fallos=", fallos)
	quit(int(fallos > 0))
