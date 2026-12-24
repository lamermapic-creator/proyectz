extends SceneTree
## Distracciones, señuelo arrojable y presión coordinada del director.
## godot --headless --fixed-fps 60 -s tests/distraccion_y_director.gd

const Senuelo := preload("res://scripts/ruido/senuelo_arrojable.gd")

var fallos := 0
var comprobaciones := 0
var nivel: Node3D
var J: Jugador
var dz: DirectorZombis


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if ok:
		print("  [bien] ", texto)
	else:
		fallos += 1
		printerr("MAL distraccion_y_director: ", texto)


func esperar(segundos: float) -> void:
	for i in maxi(1, int(segundos * 60.0)):
		await process_frame


func pies() -> Vector3:
	return J.global_position - Vector3(0, J.center_cur, 0)


func cargar() -> void:
	Zombi.ciegos = false
	Zombi.sordos = false
	ExposicionLuz.invalidar()
	if nivel != null and is_instance_valid(nivel):
		nivel.queue_free()
		await esperar(0.2)
	nivel = (load("res://escenas/pruebas_movimiento.tscn") as PackedScene).instantiate()
	nivel.set_meta("sin_zombis", true)
	root.add_child(nivel)
	current_scene = nivel
	await esperar(0.6)
	J = nivel.get_node("Jugador")
	dz = nivel.get_node("Zombis")
	J.invencible = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.3)


func pared(centro: Vector3, tam: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	sb.add_child(cs)
	var geo := nivel.get_node_or_null("Geometria")
	if geo:
		geo.add_child(sb)
	else:
		nivel.add_child(sb)
	sb.global_position = centro
	return sb


func esperar_visto(z: Zombi, max_s: float) -> bool:
	var t := 0.0
	while t < max_s and not z._visto:
		await process_frame
		t += 1.0 / 60.0
	return z._visto


func mirando_al_jugador(dir: Vector3, lejos: float, de_espaldas := false) -> Zombi:
	var d := dir.normalized()
	var giro := rad_to_deg(atan2(-d.x, -d.z) if de_espaldas else atan2(d.x, d.z))
	return dz.crear_zombi(pies() + d * lejos, giro, false)


func emitir_distraccion(pos: Vector3, radio := -1.0) -> void:
	var r := radio if radio > 0.0 else float(ZConfig.RUIDO.Distraccion)
	Ruido.emitir(J, pos, r, Ruido.DISTRACCION, null)


func emitir_impacto(pos: Vector3) -> void:
	Ruido.emitir(J, pos, float(ZConfig.RUIDO.Impacto), Ruido.IMPACTO, null)


func destino_de(z: Zombi) -> Vector3:
	if z._destino != null:
		return z._destino as Vector3
	if z.pista != null:
		return z.pista.pos
	return z.global_position


func probar() -> void:
	await _senuelo_balistico()
	await _visto_ignora_sin_los_investiga()
	await _habituacion()
	await _sordos_y_muro()
	await _cupo_y_perimetro()
	await _contencion_sin_telepatia()
	print("DISTRACCION_Y_DIRECTOR comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(0 if fallos == 0 else 1)


## (a) El señuelo vuela con gravedad, choca con el escenario y suena sin delatar al jugador.
func _senuelo_balistico() -> void:
	await cargar()
	comprobar(Ruido.PESO.has(Ruido.DISTRACCION) and Ruido.COLOR.has(Ruido.DISTRACCION),
		"DISTRACCION está en PESO y COLOR")
	comprobar(ZConfig.RUIDO.has("Distraccion"), "ZConfig.RUIDO trae el radio Distraccion")
	var origen := pies() + Vector3(0, 6.5, 0)
	var vel := Vector3(-14.0, 9.0, 0.0)
	var s: Node3D = Senuelo.lanzar(nivel, origen, vel)
	comprobar(s != null and is_instance_valid(s), "lanzar crea el señuelo")
	await esperar(0.12)
	comprobar(is_instance_valid(s), "el señuelo sigue en vuelo a los 0,12 s")
	if is_instance_valid(s):
		var p: Vector3 = s.global_position
		comprobar(p.x < origen.x - 0.6, "avanza en horizontal (x=%.2f desde %.2f)" % [p.x, origen.x])
		comprobar(p.y < origen.y + vel.y * 0.12 - 0.05,
			"la gravedad curva la trayectoria (y=%.2f)" % p.y)
	var t := 0.0
	var sono := false
	while t < 3.0:
		await process_frame
		t += 1.0 / 60.0
		if Ruido.ultimo != null and Ruido.ultimo.tipo == Ruido.DISTRACCION:
			sono = true
			break
	comprobar(sono, "al impactar emite Ruido.DISTRACCION (%.2f s)" % t)
	if sono:
		comprobar(Ruido.ultimo.fuente == null, "la distracción no lleva fuente")
		comprobar(Ruido.ultimo.posicion.distance_to(J.global_position) > 2.0,
			"el impacto no coincide con el jugador (%.1f)" % Ruido.ultimo.posicion.distance_to(J.global_position))
		comprobar(is_equal_approx(Ruido.ultimo.radio, float(ZConfig.RUIDO.Distraccion)),
			"usa el radio base Distraccion (%.1f)" % Ruido.ultimo.radio)
	var vida := float(ZConfig.ZOMBI.get("SenueloVida", 4.0))
	await esperar(vida + 0.4)
	comprobar(s == null or not is_instance_valid(s), "el señuelo se limpia solo tras un breve tiempo")


## (b) Con vista vigente ignora la distracción; sin LOS sí gira e investiga.
func _visto_ignora_sin_los_investiga() -> void:
	await cargar()
	var z := mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	comprobar(await esperar_visto(z, 4.0), "el zombi confirma al jugador con la vista")
	var pista_antes := z.pista.pos if z.pista else Vector3.ZERO
	var foco := z.global_position + Vector3(0, 0, 10.0)
	emitir_distraccion(foco)
	await esperar(0.25)
	comprobar(z._visto, "sigue viendo al jugador tras la distracción")
	comprobar(z.pista != null and z.pista.del_jugador, "con _visto no abandona al jugador por DISTRACCION")
	comprobar(z.estado == Zombi.Estado.PERSEGUIR or z.estado == Zombi.Estado.ATACAR,
		"con vista vigente sigue persiguiendo o atacando (%s)" % z.nombre_estado())
	if z.pista:
		comprobar(z.pista.pos.distance_to(foco) > 4.0, "la pista no salta al señuelo (%.1f)" % z.pista.pos.distance_to(foco))
		comprobar(z.pista.pos.distance_to(pista_antes) < 6.0 or z.pista.del_jugador,
			"conserva el rastro del jugador")
	emitir_impacto(foco)
	await esperar(0.2)
	comprobar(z._visto and z.pista != null and z.pista.del_jugador,
		"con _visto también ignora Ruido.IMPACTO")

	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	var sordo_vista := dz.crear_zombi(pies() + Vector3(-22, 0, 0), -90.0, false) # mira al jugador, ciego
	await esperar(0.25)
	comprobar(not sordo_vista._visto, "sin LOS no tiene _visto")
	var giro0 := sordo_vista.rotation.y
	var punto := sordo_vista.global_position + Vector3(-12, 0, 0)
	emitir_distraccion(punto)
	await esperar(0.2)
	comprobar(sordo_vista.estado == Zombi.Estado.INVESTIGAR or sordo_vista.estado == Zombi.Estado.BUSCAR,
		"sin LOS la distracción le hace investigar (%s)" % sordo_vista.nombre_estado())
	comprobar(sordo_vista.pista != null and not sordo_vista.pista.del_jugador,
		"la pista de la distracción no revela al jugador")
	if sordo_vista.pista:
		comprobar(sordo_vista.pista.pos.distance_to(punto) < 4.0,
			"investiga el punto del impacto (%.1f)" % sordo_vista.pista.pos.distance_to(punto))
		comprobar(sordo_vista.pista.pos.distance_to(J.global_position) > 8.0,
			"no usa la posición viva del jugador")
	var t_giro := 0.0
	while t_giro < 1.2 and absf(angle_difference(sordo_vista.rotation.y, giro0)) < 0.25:
		await process_frame
		t_giro += 1.0 / 60.0
	comprobar(absf(angle_difference(sordo_vista.rotation.y, giro0)) >= 0.25,
		"sin LOS se gira hacia la distracción (%.2f rad)" % absf(angle_difference(sordo_vista.rotation.y, giro0)))
	var t_llega := 0.0
	while t_llega < 14.0 and sordo_vista.estado != Zombi.Estado.BUSCAR:
		await process_frame
		t_llega += 1.0 / 60.0
	comprobar(sordo_vista.estado == Zombi.Estado.BUSCAR,
		"al llegar registra el punto (%s, %.1f s)" % [sordo_vista.nombre_estado(), t_llega])


## (c) Distracciones repetidas en la misma zona pierden atractivo y se recuperan tras la calma.
func _habituacion() -> void:
	await cargar()
	Zombi.ciegos = true
	var z := dz.crear_zombi(pies() + Vector3(-24, 0, 0), 90.0, false)
	await esperar(0.25)
	var zona := z.global_position + Vector3(-11, 0, 0)
	emitir_distraccion(zona)
	await esperar(0.2)
	comprobar(z.estado != Zombi.Estado.DEAMBULAR, "la primera distracción atrae (%s)" % z.nombre_estado())
	var fuerza1 := z.pista.fuerza if z.pista else 0.0
	comprobar(fuerza1 > 0.2, "la primera llega con fuerza útil (%.2f)" % fuerza1)
	for i in 5:
		emitir_distraccion(zona + Vector3(0.4 * float(i % 2), 0, 0.3))
		await esperar(0.18)
	var hab := z._dist_hab
	comprobar(hab >= 3, "acumula habituación en la misma zona (%d)" % hab)
	var estado_hab := z.estado
	var pista_t := z.pista.t if z.pista else -1.0
	var dest_antes := destino_de(z)
	var otra := zona + Vector3(2.0, 0, 0)
	emitir_distraccion(otra)
	await esperar(0.2)
	var ignora := z.estado == estado_hab and (z.pista == null or z.pista.t <= pista_t + 0.001 \
			or destino_de(z).distance_to(dest_antes) < 2.5)
	var mirada := z._reaccion_hasta > z.reloj - 0.05 and destino_de(z).distance_to(otra) > 3.0
	comprobar(ignora or mirada or z._dist_hab >= 4,
		"tras el spam ignora o solo mira (estado %s, hab %d)" % [z.nombre_estado(), z._dist_hab])
	comprobar(z._dist_hab >= 4 or (z.pista != null and z.pista.fuerza < fuerza1 - 0.04),
		"el peso efectivo decae o queda habituado (hab %d, fuerza %.2f)" % [z._dist_hab, z.pista.fuerza if z.pista else -1.0])
	var calma := float(ZConfig.ZOMBI.DistraccionCalma)
	await esperar(calma + 0.4)
	comprobar(z._dist_hab == 0, "tras la calma se reinicia la habituación (%d)" % z._dist_hab)
	z.estado = Zombi.Estado.DEAMBULAR
	z.pista = null
	z._destino = null
	await esperar(0.1)
	emitir_distraccion(zona)
	await esperar(0.2)
	comprobar(z.estado != Zombi.Estado.DEAMBULAR, "recuperado, una distracción nueva vuelve a atraer (%s)" % z.nombre_estado())
	comprobar(z.pista != null and not z.pista.del_jugador, "la distracción recuperada sigue sin delatar al jugador")


## (d) Respeta Zombi.sordos y la atenuación por muro.
func _sordos_y_muro() -> void:
	await cargar()
	Zombi.ciegos = true
	Zombi.sordos = true
	var z := dz.crear_zombi(pies() + Vector3(-22, 0, 0), 90.0, false)
	await esperar(0.2)
	emitir_distraccion(z.global_position + Vector3(-8, 0, 0))
	await esperar(0.25)
	comprobar(z.estado == Zombi.Estado.DEAMBULAR and z.pista == null,
		"con Zombi.sordos no oye la distracción (%s)" % z.nombre_estado())

	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	var abierto := dz.crear_zombi(pies() + Vector3(-28, 0, 0), 90.0, false)
	await esperar(0.2)
	var foco_libre := abierto.global_position + Vector3(-20, 0, 0)
	emitir_distraccion(foco_libre)
	await esperar(0.2)
	comprobar(abierto.estado != Zombi.Estado.DEAMBULAR,
		"a 20 studs en campo abierto sí oye la distracción (%s)" % abierto.nombre_estado())

	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	pared(pies() + Vector3(-22, 6, 0), Vector3(1.2, 12, 24))
	await esperar(0.15)
	var tapado := dz.crear_zombi(pies() + Vector3(-42, 0, 0), 90.0, false)
	await esperar(0.2)
	var foco_muro := pies() + Vector3(-16, 1.2, 0)
	emitir_distraccion(foco_muro)
	await esperar(0.25)
	comprobar(tapado.estado == Zombi.Estado.DEAMBULAR,
		"con muro, lejos, el radio ocluido no llega (%s)" % tapado.nombre_estado())
	var cerca := dz.crear_zombi(pies() + Vector3(-25.2, 0, 0), 90.0, false)
	await esperar(0.15)
	emitir_distraccion(foco_muro)
	await esperar(0.25)
	comprobar(cerca.estado != Zombi.Estado.DEAMBULAR,
		"detrás del muro, más cerca, sí puede oír el resto atenuado (%s)" % cerca.nombre_estado())


## (e) Varios zombis: cupo al punto exacto y el resto al perímetro.
func _cupo_y_perimetro() -> void:
	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	var foco := pies() + Vector3(-22, 1.2, 0)
	var grupo: Array[Zombi] = []
	var offsets := [Vector3(-10, 0, -8), Vector3(-10, 0, 8), Vector3(-16, 0, -6),
		Vector3(-16, 0, 6), Vector3(-4, 0, 0), Vector3(-8, 0, 3)]
	for off in offsets:
		grupo.append(dz.crear_zombi(foco + off, 90.0, false))
	await esperar(0.25)
	emitir_distraccion(foco)
	await esperar(0.35)
	var cupo := int(ZConfig.ZOMBI.DistraccionCupo)
	var directos := 0
	var perimetro := 0
	var alertados := 0
	for z in grupo:
		if z.estado == Zombi.Estado.DEAMBULAR:
			continue
		alertados += 1
		comprobar(z.pista != null and not z.pista.del_jugador, "ningún alertado recibe la posición del jugador")
		var d := destino_de(z).distance_to(foco)
		if d <= 3.2:
			directos += 1
		elif d <= float(ZConfig.ZOMBI.DistraccionPerimetro) + 4.0:
			perimetro += 1
		if z.pista:
			comprobar(z.pista.pos.distance_to(J.global_position) > 3.0,
				"la pista queda en el foco o el perímetro, no en el jugador")
	comprobar(alertados >= 4, "la distracción alerta a varios zombis (%d)" % alertados)
	comprobar(directos <= cupo, "como mucho %d van al punto exacto (%d)" % [cupo, directos])
	comprobar(directos >= 1, "al menos un zombi cubre el punto exacto (%d)" % directos)
	comprobar(perimetro >= 1, "otros cubren perímetro o flanco (%d)" % perimetro)
	comprobar(directos + perimetro >= alertados - 1,
		"casi todos los alertados tienen destino directo o de perímetro (%d+%d / %d)" % [directos, perimetro, alertados])
	# Los más cercanos ocupan el cupo directo.
	var orden := grupo.duplicate()
	orden.sort_custom(func(a: Zombi, b: Zombi) -> bool:
		return a.global_position.distance_to(foco) < b.global_position.distance_to(foco)
	)
	var cercanos_directos := 0
	for i in mini(cupo, orden.size()):
		if destino_de(orden[i]).distance_to(foco) <= 3.2:
			cercanos_directos += 1
	comprobar(cercanos_directos >= 1, "prioriza a los más cercanos para el punto exacto (%d)" % cercanos_directos)


## (f) Al perder de vista, buscadores y vigías no siguen al jugador oculto y vuelven a deambular.
func _contencion_sin_telepatia() -> void:
	await cargar()
	Zombi.sordos = true
	var grupo: Array[Zombi] = []
	grupo.append(mirando_al_jugador(Vector3(-1, 0, 0), 16.0))
	grupo.append(mirando_al_jugador(Vector3(-0.85, 0, 0.4), 17.0))
	grupo.append(mirando_al_jugador(Vector3(-0.85, 0, -0.4), 17.0))
	grupo.append(mirando_al_jugador(Vector3(-0.7, 0, 0.7), 18.0))
	var vistos := 0
	for z in grupo:
		if await esperar_visto(z, 4.5):
			vistos += 1
	comprobar(vistos >= 3, "el grupo confirma al jugador (%d)" % vistos)
	var ultima := dz.posicion_jauria()
	J.teletransportar(Vector3(24.2, 0, 0) / 0.31, -PI / 2)
	await esperar(0.5)
	var t := 0.0
	while t < 12.0:
		var buscando := 0
		for z in grupo:
			if z.estado == Zombi.Estado.BUSCAR or z.estado == Zombi.Estado.INVESTIGAR:
				buscando += 1
		if buscando >= 3:
			break
		await process_frame
		t += 1.0 / 60.0
	var vigias := 0
	var buscadores := 0
	for z in grupo:
		if z.rol_vigia:
			vigias += 1
		elif z.estado == Zombi.Estado.BUSCAR or z.pista != null and z.pista.del_jugador:
			buscadores += 1
	comprobar(vigias >= 1 and vigias <= 2, "asigna 1–2 vigías de perímetro o salida (%d)" % vigias)
	comprobar(buscadores >= 1, "quedan buscadores activos (%d)" % buscadores)
	var destinos: Array[Vector3] = []
	for z in grupo:
		destinos.append(destino_de(z))
		if z.pista:
			comprobar(z.pista.pos.distance_to(J.global_position) > 8.0,
				"nadie lee al jugador oculto (pista a %.1f)" % z.pista.pos.distance_to(J.global_position))
	# Mover otra vez al jugador oculto no debe desviar a buscadores ni vigías.
	J.teletransportar(Vector3(-40, 0, 40), PI)
	await esperar(0.6)
	for i in grupo.size():
		var z := grupo[i]
		var ahora := destino_de(z)
		comprobar(ahora.distance_to(J.global_position) > 8.0,
			"tras mover al oculto, el destino no es el jugador (%.1f)" % ahora.distance_to(J.global_position))
		comprobar(ahora.distance_to(destinos[i]) < 10.0 or ahora.distance_to(ultima) < 22.0,
			"buscadores y vigías siguen la última observación, no al jugador movido")
		if z.rol_vigia:
			var eje := Rbx.flat(dz.velocidad_jauria())
			if eje.length() < 0.3:
				eje = Rbx.flat(ultima - z.global_position)
			comprobar(ahora.distance_to(ultima) > 3.0,
				"el vigía no se apelotona en el último punto (%.1f)" % ahora.distance_to(ultima))
	var limite := float(ZConfig.ZOMBI.ContencionTiempo) + float(ZConfig.ZOMBI.BuscarTiempo) + 4.0
	var t_calma := 0.0
	var todos_deambulan := false
	while t_calma < limite:
		todos_deambulan = true
		for z in grupo:
			if z.estado != Zombi.Estado.DEAMBULAR:
				todos_deambulan = false
				break
		if todos_deambulan:
			break
		await process_frame
		t_calma += 1.0 / 60.0
	comprobar(todos_deambulan, "sin nueva evidencia vuelven a DEAMBULAR (%.1f s)" % t_calma)
	var vigias_fin := 0
	for z in grupo:
		if z.rol_vigia:
			vigias_fin += 1
	comprobar(vigias_fin == 0, "al calmarse se sueltan los roles de vigía (%d)" % vigias_fin)
