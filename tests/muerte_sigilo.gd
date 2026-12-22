extends SceneTree
## Muerte con resumen en el Mapa libre, regresión de Sobrevivir y de la Zona de pruebas,
## y marcas de sospecha sobre los zombis.

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL muerte_sigilo: ", texto)


func esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


## process_frame se emite antes de _process. Entre dos señales el HUD ya ha actualizado
## sus Label, incluso cuando hay varios pasos de física por imagen.
func esperar_hud() -> void:
	await process_frame
	await process_frame


func comprobar_bloqueo(jugador: Jugador) -> void:
	for codigo in [KEY_ESCAPE, KEY_ESCAPE, KEY_F1]:
		await tecla(codigo)
		var trucos := jugador.get_node_or_null("MenuTrucos") as MenuTrucos
		comprobar(paused and ResumenPartida.hay_visible(jugador), "el resumen mantiene la pausa")
		comprobar(not (jugador.get_node("MenuPausa") as MenuPausa).pausado(), "Escape respeta el resumen")
		comprobar(trucos == null or not trucos._abierto, "F1 respeta el resumen")


func tecla(codigo: int) -> void:
	for pressed in [true, false]:
		var evento := InputEventKey.new()
		evento.keycode = codigo
		evento.physical_keycode = codigo
		evento.pressed = pressed
		Input.parse_input_event(evento)
		await esperar(2)


func cargar(ruta: String) -> void:
	paused = false
	change_scene_to_file(ruta)
	await scene_changed
	await esperar(10)


func hud_muerte(jugador: Jugador) -> HudDanio:
	return jugador.hud_danio


func texto_has_muerto(jugador: Jugador) -> String:
	var hud := hud_muerte(jugador)
	return hud._muerte_titulo.text if hud != null and hud._muerte != null and hud._muerte.visible else ""


func cuenta_atras(jugador: Jugador) -> String:
	var hud := hud_muerte(jugador)
	return hud._muerte_sub.text if hud != null else ""


func esperar_hasta(limite: int, cond: Callable) -> bool:
	for i in limite:
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func pared_entre(cam: Camera3D, punto: Vector3) -> StaticBody3D:
	var muro := StaticBody3D.new()
	muro.collision_layer = 1
	muro.collision_mask = 0
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(6, 6, 0.6)
	forma.shape = caja
	muro.add_child(forma)
	current_scene.add_child(muro)
	var medio := cam.global_position.lerp(punto, 0.45)
	muro.global_position = medio
	muro.look_at(punto, Vector3.UP)
	return muro


func comprobar_eleccion_unica() -> void:
	for indice in [0, 1]:
		var panel := ResumenPartida.new()
		root.add_child(panel)
		var llamadas := []
		panel.mostrar("Resumen", "", false, func(): llamadas.append(0), func(): llamadas.append(1))
		var botones := panel.find_children("*", "Button", true, false)
		# Dos señales en el mismo fotograma y una de la otra opción ya encolada.
		for i in [indice, indice, 1 - indice]:
			(botones[i] as Button).pressed.emit()
		comprobar(llamadas == [indice], "solo se ejecuta la primera elección del resumen")
		comprobar(botones.all(func(b): return b.disabled), "se bloquean las dos opciones al confirmar")
		panel.free()
		paused = false


func probar() -> void:
	comprobar_eleccion_unica()
	Zombi.ciegos = true
	Zombi.sordos = true
	ModoBarrio.sobrevivir = false

	# --- Mapa libre: HAS MUERTO, resumen, sin reinicio solo, Reintentar y Menú ---
	await cargar("res://escenas/barrio_canal.tscn")
	var muerte := current_scene.get_node_or_null("MuerteMapaLibre") as MuerteMapaLibre
	var jugador := current_scene.get_node("Jugador") as Jugador
	comprobar(muerte != null, "el mapa libre crea el control de muerte")
	comprobar(current_scene.get_node_or_null("Sobrevivir") == null, "el mapa libre no crea Sobrevivir")
	var recogibles := current_scene.get_node("Recogibles") as RecogiblesCanal
	var bot := current_scene.find_child("Botiquin0", true, false) as Node3D
	jugador.health = 50.0
	jugador._danio_t = jugador.reloj
	jugador.teletransportar(bot.global_position + Vector3(0, 0, 1.3), 0.0)
	await esperar(8)
	await tecla(KEY_F)
	await esperar(4)
	comprobar(recogibles.contar("botiquin") == 3, "antes de morir se recoge un botiquín")
	var director := current_scene.get_node("Zombis") as DirectorZombis
	var victima := director.zombis()[0] as Zombi
	victima.recibir_danio(1.0e6, "UpperTorso", Vector3.ZERO)
	await esperar(4)
	comprobar(muerte.eliminados == 1, "el mapa libre cuenta el zombi eliminado")
	await esperar(70)
	var escena_muerte := current_scene
	jugador.recibir_danio(1.0e6)
	comprobar(jugador.health <= 0.0, "el jugador muere en el mapa libre")
	await esperar(20)
	comprobar(texto_has_muerto(jugador) == "HAS MUERTO", "en el mapa libre se ve HAS MUERTO")
	comprobar(cuenta_atras(jugador) == "", "en el mapa libre no hay cuenta atrás")
	comprobar(not muerte.resumen_visible(), "el resumen espera a que caiga el cuerpo")
	var espera := 0
	while espera < 280 and not muerte.resumen_visible():
		await physics_frame
		espera += 1
	comprobar(muerte.resumen_visible(), "después de HAS MUERTO aparece el resumen")
	comprobar(muerte.texto_titulo() == "Resumen de la partida", "el resumen del mapa libre tiene título")
	comprobar("Tiempo" in muerte.texto_cuerpo(), "el resumen del mapa libre muestra el tiempo")
	comprobar("Zombis eliminados  1" in muerte.texto_cuerpo(), "el resumen del mapa libre muestra el zombi eliminado")
	comprobar(not ("Suministros" in muerte.texto_cuerpo()), "el mapa libre no pone línea de suministros")
	var resumen := current_scene.find_child("ResumenPartida", true, false)
	var botones := resumen.find_children("*", "Button", true, false) if resumen != null else []
	var textos := []
	for b in botones:
		textos.append((b as Button).text)
	comprobar("Reintentar" in textos and "Menú" in textos, "el resumen ofrece Reintentar y Menú")
	await comprobar_bloqueo(jugador)
	await esperar(180)
	comprobar(current_scene == escena_muerte and jugador.health <= 0.0, "el mapa libre no se reinicia solo")
	comprobar(muerte.resumen_visible(), "el resumen sigue visible pasados más de 4 segundos")

	await tecla(KEY_ENTER)  # Reintentar tiene el foco.
	var limite := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < limite:
		if current_scene != null and current_scene.get_node_or_null("Jugador") != null \
				and (current_scene.get_node("Jugador") as Jugador).health > 0.0 \
				and current_scene.get_node_or_null("Recogibles") != null \
				and (current_scene.get_node("Recogibles") as RecogiblesCanal).contar("botiquin") == 4:
			break
		await process_frame
		OS.delay_msec(2)
	jugador = current_scene.get_node("Jugador") as Jugador
	recogibles = current_scene.get_node("Recogibles") as RecogiblesCanal
	muerte = current_scene.get_node_or_null("MuerteMapaLibre") as MuerteMapaLibre
	comprobar(jugador.health > 0.0, "Reintentar revive al jugador")
	comprobar(recogibles.contar("botiquin") == 4 and recogibles.contar("municion") == 6, "Reintentar repone botiquines y munición")
	comprobar(current_scene.find_child("Suelo_Hacha", true, false) != null \
		and current_scene.find_child("Suelo_Palanca", true, false) != null, "Reintentar deja las armas del suelo como al principio")
	comprobar(muerte != null and not muerte.resumen_visible(), "Reintentar cierra el resumen")

	jugador.recibir_danio(1.0e6)
	espera = 0
	while espera < 280 and (muerte == null or not muerte.resumen_visible()):
		await physics_frame
		espera += 1
		muerte = current_scene.get_node_or_null("MuerteMapaLibre") as MuerteMapaLibre
	comprobar(muerte != null and muerte.resumen_visible(), "la segunda muerte vuelve a mostrar el resumen")
	await tecla(KEY_DOWN)
	await tecla(KEY_ENTER)
	await tecla(KEY_ENTER)
	var cargas := root.get_children().filter(func(n): return n is PantallaCarga)
	comprobar(cargas.size() == 1, "doble Enter en Menú inicia una sola carga")
	limite = Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < limite:
		if current_scene != null and str(current_scene.scene_file_path).ends_with("menu_principal.tscn"):
			break
		await process_frame
		OS.delay_msec(2)
	comprobar(current_scene != null and str(current_scene.scene_file_path).ends_with("menu_principal.tscn"), "Menú vuelve al menú principal")
	comprobar(not get_tree_paused_safe(), "al volver al menú el árbol no queda en pausa")

	# --- Sobrevivir: el resumen de muerte sigue con suministros ---
	ModoBarrio.sobrevivir = true
	await cargar("res://escenas/barrio_canal.tscn")
	var modo := current_scene.get_node_or_null("Sobrevivir") as SobrevivirBarrio
	jugador = current_scene.get_node("Jugador") as Jugador
	comprobar(modo != null, "Sobrevivir sigue creando su partida")
	comprobar(current_scene.get_node_or_null("MuerteMapaLibre") == null, "Sobrevivir no crea el resumen del mapa libre")
	jugador.recibir_danio(1.0e6)
	await esperar(20)
	comprobar(texto_has_muerto(jugador) == "HAS MUERTO", "Sobrevivir sigue mostrando HAS MUERTO")
	espera = 0
	while espera < 280 and not modo.resumen_visible():
		await physics_frame
		espera += 1
	comprobar(modo.resumen_visible(), "Sobrevivir sigue mostrando el resumen al morir")
	comprobar(modo._resumen_titulo.text == "Resumen de la partida", "el resumen de Sobrevivir conserva el título")
	comprobar("Suministros" in modo._resumen_cuerpo.text, "el resumen de Sobrevivir conserva los suministros")
	comprobar(current_scene.find_children("ResumenPartida", "", true, false).size() == 1, "Sobrevivir no duplica el resumen")
	await comprobar_bloqueo(jugador)
	modo._reintentar()
	limite = Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < limite:
		if current_scene != null and current_scene.get_node_or_null("Sobrevivir") != null \
				and (current_scene.get_node("Jugador") as Jugador).health > 0.0:
			break
		await process_frame
		OS.delay_msec(2)
	modo = current_scene.get_node("Sobrevivir") as SobrevivirBarrio
	jugador = current_scene.get_node("Jugador") as Jugador
	jugador.invencible = true
	for i in 3:
		var caja := current_scene.find_child("Suministro%d" % i, true, false) as Node3D
		jugador.teletransportar(caja.global_position + Vector3(0, 0, 1.4), 0.0)
		await esperar(6)
		await tecla(KEY_F)
		await esperar(4)
	jugador.teletransportar(SobrevivirBarrio.SALIDA, PI)
	await esperar(12)
	comprobar(modo.ganado, "escapar en Sobrevivir sigue terminando la partida")
	comprobar(modo._resumen_titulo.text == "Has escapado", "escapar sigue mostrando Has escapado")
	await comprobar_bloqueo(jugador)

	# --- Zona de pruebas: cuenta atrás y reinicio automático ---
	ModoBarrio.sobrevivir = false
	await cargar("res://escenas/pruebas_movimiento.tscn")
	jugador = current_scene.get_node("Jugador") as Jugador
	var escena_pruebas := current_scene
	jugador.recibir_danio(1.0e6)
	await esperar(20)
	comprobar(texto_has_muerto(jugador) == "HAS MUERTO", "la zona de pruebas sigue mostrando HAS MUERTO")
	comprobar(cuenta_atras(jugador).begins_with("Volviendo a empezar"), "la zona de pruebas conserva la cuenta atrás")
	await esperar(260)
	comprobar(current_scene != escena_pruebas and current_scene != null, "la zona de pruebas se reinicia sola")
	jugador = current_scene.get_node("Jugador") as Jugador
	comprobar(jugador.health > 0.0, "tras el reinicio de la zona de pruebas el jugador revive")

	# --- Marcas de sospecha ---
	Zombi.ciegos = true
	Zombi.sordos = true
	await cargar("res://escenas/pruebas_movimiento.tscn")
	jugador = current_scene.get_node("Jugador") as Jugador
	jugador.invencible = true
	var medidor := jugador.get_node("MedidorRuido") as MedidorRuido
	var dz := current_scene.get_node("Zombis") as DirectorZombis
	for otro in dz.zombis():
		(otro as Zombi).sospecha = 0.0
	await esperar(8)
	var pies := jugador.global_position - Vector3(0, jugador.center_cur, 0)
	var z := dz.crear_zombi(pies + Vector3(0, 0, -10), 180.0, false)
	z.sospecha = 0.0
	await esperar(10)
	comprobar(medidor.texto_marca(z) == "", "un zombi tranquilo no tiene marca")
	comprobar(not medidor.marca_visible(z), "un zombi tranquilo no muestra marca")

	# persecución solo por ruido: ciego, oye disparos, no te ha visto.
	# El jugador mira al lado contrario para que las balas no maten al zombi de prueba.
	Zombi.sordos = false
	jugador.teletransportar(jugador.global_position, PI)
	jugador.arsenal.select_slot(0)
	await esperar(90)
	for i in 6:
		jugador.arsenal.shoot()
		await esperar(12)
	var persigue_oido := await esperar_hasta(180, func(): return is_instance_valid(z) and z.vivo() and (z.estado == Zombi.Estado.PERSEGUIR or z.estado == Zombi.Estado.ATACAR))
	comprobar(persigue_oido, "con zombis ciegos los disparos le hacen perseguir")
	comprobar(z.sospecha < 1.0 and not z._visto, "al perseguir por ruido no te ha visto")
	comprobar(medidor.texto_marca(z) != "!", "perseguir solo por ruido no muestra !")
	comprobar(z.sospecha < float(ZConfig.ZOMBI.VistaSospecha) and medidor.texto_marca(z) == "", "si solo te oyó no lleva marca")

	# sospecha y vista reales: el zombi deja de estar ciego y te mira
	Zombi.ciegos = false
	Zombi.sordos = true
	z.sospecha = 0.0
	z._visto = false
	var sospecha_vista := await esperar_hasta(240, func(): return z.sospecha >= float(ZConfig.ZOMBI.VistaSospecha) and z.sospecha < 1.0)
	comprobar(sospecha_vista, "al mirarte la sospecha llega al umbral sin llenarse aún")
	comprobar(medidor.texto_marca(z) == "?", "la sospecha usa la marca ?")
	await esperar_hud()
	comprobar(medidor.marca_visible(z), "la marca de sospecha se ve si el zombi está a la vista")
	var te_vio := await esperar_hasta(240, func(): return z.sospecha >= 1.0 or z._visto)
	comprobar(te_vio, "el zombi llega a verte")
	comprobar(medidor.texto_marca(z) == "!", "si te ha visto la marca es !")
	await esperar_hud()
	comprobar(medidor.marca_visible(z), "la marca roja se ve si el zombi está a la vista")
	var mantiene := true
	for i in 45:
		await physics_frame
		if z.sospecha < 1.0 and not z._visto:
			mantiene = false
			break
		if medidor.texto_marca(z) != "!" or not medidor.marca_visible(z):
			mantiene = false
			break
	comprobar(mantiene, "mientras te ve mantiene la marca !")
	# Aísla la oclusión del ajuste automático de distancia de la cámara.
	# Si el muro empuja la cámara hacia delante, el zombi puede quedar del mismo lado.
	var cam := jugador.camara
	var antes := cam.global_transform
	jugador.set_process(false)
	z.set_physics_process(false)
	var cabeza := medidor._cabeza(z)
	cam.global_position = cabeza + Vector3(0, 6, 6)
	cam.look_at(cabeza)
	await esperar_hud()
	comprobar(medidor.marca_visible(z), "el zombi está dentro del encuadre de prueba")
	var muro := pared_entre(cam, cabeza)
	await esperar(3)
	await esperar_hud()
	var rayo := PhysicsRayQueryParameters3D.create(cam.global_position, medidor._cabeza(z), 1)
	var golpe := cam.get_world_3d().direct_space_state.intersect_ray(rayo)
	comprobar(golpe.get("collider") == muro, "el muro corta el rayo de cámara a cabeza")
	comprobar(not medidor.marca_visible(z), "detrás de una pared no se ve la marca")
	muro.queue_free()
	await esperar(3)
	await esperar_hud()
	comprobar(medidor.marca_visible(z), "al quitar la pared vuelve la marca")
	cam.global_transform = antes
	jugador.set_process(true)
	z.set_physics_process(true)

	# al dejar de verte y calmarse, la marca se va
	Zombi.ciegos = true
	Zombi.sordos = true
	var calmado := await esperar_hasta(360, func(): return medidor.texto_marca(z) == "" and z.sospecha < float(ZConfig.ZOMBI.VistaSospecha) and not z._visto)
	comprobar(calmado, "al calmarse desaparece la marca")
	await esperar_hud()
	comprobar(not medidor.marca_visible(z), "al calmarse la marca deja de verse")
	z.recibir_danio(1.0e6, "UpperTorso", Vector3.ZERO)
	await esperar(8)
	comprobar(not z.vivo(), "el zombi muere")
	comprobar(medidor.texto_marca(z) == "", "al morir desaparece la marca")
	comprobar(not medidor.marca_visible(z), "el zombi muerto no muestra marca")
	var id := z.get_instance_id()
	z.queue_free()
	await esperar_hud()
	comprobar(not medidor._marcas_por_zombi.has(id), "no se retiene la etiqueta del zombi eliminado")

	ModoBarrio.sobrevivir = false
	print("MUERTE_SIGILO comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(1 if fallos else 0)


func get_tree_paused_safe() -> bool:
	return paused
