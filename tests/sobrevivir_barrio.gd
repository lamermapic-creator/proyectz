extends SceneTree
## Comportamiento visible del modo Sobrevivir y del mapa libre del Barrio del Canal.

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL sobrevivir: ", texto)


func esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


func tecla_f() -> void:
	for pressed in [true, false]:
		var evento := InputEventKey.new()
		evento.keycode = KEY_F
		evento.physical_keycode = KEY_F
		evento.pressed = pressed
		Input.parse_input_event(evento)
		await esperar(2)


func cargar_barrio() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	await esperar(8)


func partida() -> SobrevivirBarrio:
	return current_scene.get_node_or_null("Sobrevivir") as SobrevivirBarrio


func probar() -> void:
	Zombi.ciegos = true
	Zombi.sordos = true
	ModoBarrio.sobrevivir = false
	await cargar_barrio()
	comprobar(partida() == null, "el mapa libre no crea la partida de Sobrevivir")
	comprobar(current_scene.find_child("Suministro0", true, false) == null, "el mapa libre no coloca suministros nuevos")
	comprobar(current_scene.find_child("SalidaNorte", true, false) == null, "el mapa libre no añade la salida de Sobrevivir")
	comprobar(current_scene.find_child("HudSobrevivir", true, false) == null, "el mapa libre no muestra objetivo ni contador")
	var jugador := current_scene.get_node("Jugador") as Jugador
	comprobar(jugador.global_position.z > 70.0, "el mapa libre conserva el inicio actual")

	ModoBarrio.sobrevivir = true
	await cargar_barrio()
	var modo := partida()
	jugador = current_scene.get_node("Jugador") as Jugador
	jugador.invencible = true
	comprobar(modo != null, "Sobrevivir crea la partida")
	var estado := jugador._hud.estado as Control
	for tam in [Vector2i(640, 480), Vector2i(800, 600), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1920, 800)]:
		root.size = tam
		await process_frame
		await process_frame
		modo._ajustar_panel()
		await process_frame
		var panel := modo._panel.get_global_rect()
		var hud := estado.get_global_rect()
		comprobar(not panel.intersects(hud), "el objetivo respeta el HUD compacto en %s (panel=%s hud=%s)" % [tam, panel, hud])
		comprobar(panel.position.x >= -1.0 and panel.end.x <= root.get_visible_rect().size.x + 1.0, "el objetivo cabe en %s" % tam)
	root.size = Vector2i(1280, 720)
	await process_frame
	comprobar(jugador.global_position.z > 70.0, "Sobrevivir empieza en la entrada sur")
	comprobar(current_scene.find_child("Suministro0", true, false) != null \
		and current_scene.find_child("Suministro1", true, false) != null \
		and current_scene.find_child("Suministro2", true, false) != null, "hay tres suministros")
	var casas := {}
	for i in 3:
		var nodo := current_scene.find_child("Suministro%d" % i, true, false) as Node3D
		var mejor := -1
		var dist := INF
		for c in 4:
			var casa := current_scene.get_node("Casa%d" % c) as Node3D
			var d := nodo.global_position.distance_to(casa.global_position)
			if d < dist:
				dist = d
				mejor = c
		casas[mejor] = true
		comprobar(dist < 18.0, "el suministro %d está dentro de una casa" % i)
	comprobar(casas.size() == 3, "los suministros están en casas distintas")
	comprobar(modo.texto_contador() == "Suministros 0/3", "el contador empieza en 0/3")
	comprobar(modo.texto_objetivo() == "Recoge el suministro más cercano", "el objetivo pide el suministro")
	var primero := modo.objetivo_actual()
	comprobar(primero.z > -20.0, "el primer marcador no apunta todavía a la salida norte")

	for i in 3:
		var caja := current_scene.find_child("Suministro%d" % i, true, false) as Node3D
		comprobar(caja != null, "sigue el suministro %d antes de recogerlo" % i)
		if i == 0:
			var origen := caja.global_position
			ObjetoDinamico.impactar(caja, origen, Vector3.RIGHT * 9.0)
			await esperar(6)
			comprobar(caja.global_position.distance_to(origen) > 0.035, "el suministro responde al impacto")
			caja.global_position = Vector3(0, -16, 0)
			await esperar(4)
			comprobar(caja.global_position.distance_to(origen) < 0.4, "se recupera un suministro perdido fuera del mapa")
		jugador.teletransportar(caja.global_position + Vector3(0, 0, 1.4), 0.0)
		await esperar(6)
		await tecla_f()
		await esperar(4)
		comprobar(modo.recogidos == i + 1, "F recoge el suministro %d" % i)
		comprobar(modo.texto_contador() == "Suministros %d/3" % (i + 1), "el contador pasa a %d/3" % (i + 1))

	comprobar(modo.texto_objetivo() == "Llega a la salida norte", "al recoger los 3 el objetivo es la salida")
	comprobar(modo.objetivo_actual().distance_to(SobrevivirBarrio.SALIDA) < 0.1, "el marcador señala la salida norte")
	comprobar(current_scene.find_child("SalidaNorte", true, false) != null, "la salida norte está en el barrio")

	jugador.teletransportar(SobrevivirBarrio.SALIDA, PI)
	await esperar(10)
	comprobar(modo.ganado, "llegar a la salida termina la partida")
	comprobar(modo.resumen_visible(), "aparece el resumen de escape")
	var titulo := modo._resumen_titulo as Label
	comprobar(titulo != null and titulo.text == "Has escapado", "el resumen dice Has escapado")
	var cuerpo := modo._resumen_cuerpo as Label
	comprobar(cuerpo != null and "Suministros  3/3" in cuerpo.text, "el escape muestra los suministros")
	comprobar(cuerpo != null and "Zombis eliminados" in cuerpo.text, "el escape muestra los zombis eliminados")
	comprobar(cuerpo != null and "Tiempo" in cuerpo.text, "el escape muestra el tiempo")

	modo._reintentar()
	await esperar(20)
	var limite := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < limite:
		if current_scene != null and current_scene.get_node_or_null("Sobrevivir") != null \
				and (current_scene.get_node("Sobrevivir") as SobrevivirBarrio).recogidos == 0 \
				and not (current_scene.get_node("Sobrevivir") as SobrevivirBarrio).ganado:
			break
		await process_frame
		OS.delay_msec(2)
	modo = partida()
	jugador = current_scene.get_node("Jugador") as Jugador
	comprobar(modo != null and modo.recogidos == 0 and not modo.ganado, "Reintentar empieza de cero")
	comprobar(modo.texto_contador() == "Suministros 0/3", "Reintentar reinicia el contador")
	comprobar(jugador.global_position.z > 70.0, "Reintentar vuelve a la entrada sur")

	jugador.invencible = false
	var caja0 := current_scene.find_child("Suministro0", true, false) as Node3D
	jugador.teletransportar(caja0.global_position + Vector3(0, 0, 1.4), 0.0)
	await esperar(6)
	await tecla_f()
	await esperar(4)
	comprobar(modo.recogidos == 1, "en la segunda partida se puede recoger")
	jugador.recibir_danio(1.0e6)
	comprobar(jugador.health <= 0.0, "el jugador muere")
	await esperar(30)
	comprobar(not modo.resumen_visible(), "primero se ve HAS MUERTO")
	var espera := 0
	while espera < 280 and not modo.resumen_visible():
		await physics_frame
		espera += 1
	comprobar(modo.resumen_visible(), "después de HAS MUERTO aparece el resumen")
	comprobar(modo._resumen_titulo.text == "Resumen de la partida", "el resumen de muerte tiene título")
	comprobar("Suministros  1/3" in modo._resumen_cuerpo.text, "el resumen de muerte muestra el progreso")
	modo._reintentar()
	limite = Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < limite:
		if current_scene != null and current_scene.get_node_or_null("Jugador") != null \
				and (current_scene.get_node("Jugador") as Jugador).health > 0.0 \
				and current_scene.get_node_or_null("Sobrevivir") != null \
				and (current_scene.get_node("Sobrevivir") as SobrevivirBarrio).recogidos == 0:
			break
		await process_frame
		OS.delay_msec(2)
	modo = partida()
	jugador = current_scene.get_node("Jugador") as Jugador
	comprobar(modo != null and modo.recogidos == 0, "Reintentar tras morir empieza de cero")
	comprobar(jugador.health > 0.0, "Reintentar tras morir revive al jugador")

	ModoBarrio.sobrevivir = false
	print("SOBREVIVIR comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(1 if fallos else 0)
