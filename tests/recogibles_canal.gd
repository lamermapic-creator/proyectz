extends SceneTree
## Botiquines y munición del Barrio del Canal: curar, no gastar, máximos y reaparición.

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL recogibles: ", texto)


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
	await esperar(10)


func recogibles() -> RecogiblesCanal:
	return current_scene.get_node_or_null("Recogibles") as RecogiblesCanal


func aviso() -> String:
	var jugador := current_scene.get_node("Jugador") as Jugador
	return str(jugador._hud["aviso"].text)


func reservas(jugador: Jugador) -> Dictionary:
	var out := {}
	for hueco in jugador.arsenal.inventario:
		var datos: Dictionary = jugador.arsenal.inventario[hueco]
		var arma: Dictionary = Armas.WEAPONS[datos.name]
		if str(arma.get("Kind", "")) == "Gun":
			out[datos.name] = int(datos.reserve)
	return out


func poner_reservas(jugador: Jugador, valor_maximo: bool, resta: int) -> void:
	for hueco in jugador.arsenal.inventario:
		var datos: Dictionary = jugador.arsenal.inventario[hueco]
		var arma: Dictionary = Armas.WEAPONS[datos.name]
		if str(arma.get("Kind", "")) != "Gun":
			continue
		var maximo := int(arma.get("MaxReserve", arma.get("StartReserve", 0)))
		datos.reserve = maximo if valor_maximo else maxi(0, maximo - resta)


func quitar_armas_fuego(jugador: Jugador) -> void:
	jugador.arsenal._desequipar_ya()
	for hueco in jugador.arsenal.inventario.keys():
		var datos: Dictionary = jugador.arsenal.inventario[hueco]
		if str(Armas.WEAPONS[datos.name].get("Kind", "")) == "Gun":
			jugador.arsenal.inventario.erase(hueco)
	jugador.arsenal._refrescar_enfundadas()


func ir_a(nodo: Node3D, jugador: Jugador) -> void:
	jugador.teletransportar(nodo.global_position + Vector3(0, 0, 1.3), 0.0)
	await esperar(8)


func recoger(nodo: Node3D, jugador: Jugador) -> void:
	await ir_a(nodo, jugador)
	await tecla_f()
	await esperar(4)


func comprobar_mapa(modo: String) -> void:
	var rec := recogibles()
	comprobar(rec != null, modo + ": existe el nodo de recogibles")
	comprobar(rec.contar("botiquin") == 4, modo + ": hay 4 botiquines")
	comprobar(rec.contar("municion") == 6, modo + ": hay 6 cajas de munición")
	for i in 4:
		var nodo := current_scene.find_child("Botiquin%d" % i, true, false) as Node3D
		comprobar(nodo != null, modo + ": botiquín %d presente" % i)
		var dentro := false
		for c in 4:
			var casa := current_scene.get_node("Casa%d" % c) as Node3D
			if nodo.global_position.distance_to(casa.global_position) < 18.0:
				dentro = true
		comprobar(dentro, modo + ": botiquín %d está en un edificio" % i)
	for i in 6:
		var nodo := current_scene.find_child("Municion%d" % i, true, false) as Node3D
		comprobar(nodo != null, modo + ": munición %d presente" % i)
		var dentro := false
		for c in 4:
			var casa := current_scene.get_node("Casa%d" % c) as Node3D
			if nodo.global_position.distance_to(casa.global_position) < 18.0:
				dentro = true
		comprobar(dentro, modo + ": munición %d está en un edificio" % i)
	var etiquetas := 0
	for hijo in current_scene.get_children():
		if hijo is Label3D and str((hijo as Label3D).text).begins_with("F · "):
			etiquetas += 1
	comprobar(etiquetas >= 10, modo + ": los avisos de recogida usan el texto de F")


func probar_usos(modo: String) -> void:
	var jugador := current_scene.get_node("Jugador") as Jugador
	jugador.invencible = true
	var bot := current_scene.find_child("Botiquin0", true, false) as Node3D
	jugador.health = 50.0
	jugador._danio_t = jugador.reloj
	await recoger(bot, jugador)
	comprobar(is_equal_approx(jugador.health, 90.0), modo + ": el botiquín cura 40")
	comprobar(aviso() == "+40 vida", modo + ": aviso +40 vida")
	comprobar(current_scene.find_child("Botiquin0", true, false) == null, modo + ": el botiquín usado desaparece")
	comprobar(recogibles().contar("botiquin") == 3, modo + ": quedan 3 botiquines")

	var bot_lleno := current_scene.find_child("Botiquin1", true, false) as Node3D
	jugador.health = jugador.max_health
	await recoger(bot_lleno, jugador)
	comprobar(is_equal_approx(jugador.health, jugador.max_health), modo + ": con vida al máximo no cura de más")
	comprobar(aviso() == "Vida al máximo", modo + ": aviso de vida al máximo")
	comprobar(current_scene.find_child("Botiquin1", true, false) != null, modo + ": el botiquín no se gasta con vida al máximo")

	jugador.health = 95.0
	jugador._danio_t = jugador.reloj
	await recoger(bot_lleno, jugador)
	comprobar(is_equal_approx(jugador.health, jugador.max_health), modo + ": la cura no pasa de la vida máxima")
	comprobar(aviso() == "+5 vida", modo + ": el aviso refleja la cura efectiva")
	comprobar(current_scene.find_child("Botiquin1", true, false) == null, modo + ": el botiquín se gasta si faltaba vida")

	var caja := current_scene.find_child("Municion0", true, false) as Node3D
	poner_reservas(jugador, false, 80)
	var antes := reservas(jugador)
	await recoger(caja, jugador)
	var despues := reservas(jugador)
	var subio := false
	for nombre in antes:
		var arma: Dictionary = Armas.WEAPONS[nombre]
		var esperado: int = mini(int(arma.MaxReserve), int(antes[nombre]) + int(arma.Mag))
		comprobar(int(despues[nombre]) == esperado, modo + ": %s recibe un cargador sin pasar MaxReserve" % nombre)
		if int(despues[nombre]) > int(antes[nombre]):
			subio = true
	comprobar(subio, modo + ": la caja da munición de reserva")
	comprobar(aviso() == "+munición", modo + ": aviso +munición")
	comprobar(current_scene.find_child("Municion0", true, false) == null, modo + ": la caja usada desaparece")

	var caja_tope := current_scene.find_child("Municion1", true, false) as Node3D
	poner_reservas(jugador, true, 0)
	var tope := reservas(jugador)
	await recoger(caja_tope, jugador)
	comprobar(reservas(jugador) == tope, modo + ": con reserva al máximo no añade munición")
	comprobar(aviso() == "Munición al máximo", modo + ": aviso de munición al máximo")
	comprobar(current_scene.find_child("Municion1", true, false) != null, modo + ": la caja no se gasta con reserva al máximo")

	quitar_armas_fuego(jugador)
	await recoger(caja_tope, jugador)
	comprobar(aviso() == "No llevas armas de fuego", modo + ": aviso sin armas de fuego")
	comprobar(current_scene.find_child("Municion1", true, false) != null, modo + ": la caja no se gasta sin armas de fuego")


func probar_prioridad(jugador: Jugador, modo: SobrevivirBarrio) -> void:
	var a := jugador.arsenal
	var bot := current_scene.get_node("Botiquin0") as Node3D
	jugador.teletransportar(bot.global_position + Vector3(0, 0, 0.4), 0.0)
	await esperar(30)
	comprobar(a.solicitar_mochila(), "se deja la mochila junto al botiquín")
	await esperar(115)
	jugador.health = 70.0
	jugador._danio_t = jugador.reloj
	var etiqueta := recogibles()._items[0].etiqueta as Label3D
	comprobar(a.mochila_al_alcance() and etiqueta.visible, "se anuncia el botiquín más cercano")
	await tecla_f()
	comprobar(jugador.health == jugador.max_health and aviso() == "+30 vida", "F usa el botiquín anunciado")
	comprobar(a.cambio_mochila.is_empty() and not a.mochila_puesta, "no se inicia otra recogida con la misma F")
	comprobar((a._objeto_mochila.etiqueta as Label3D).visible, "se anuncia la mochila al quedar más cerca")
	await tecla_f()
	await esperar(115)
	comprobar(a.mochila_puesta, "F vuelve a poner la mochila")
	var arma_suelo := current_scene.get_node("Suelo_Francotirador") as Node3D
	await ir_a(arma_suelo, jugador)
	comprobar(a._recogible().get("nodo") == arma_suelo, "el arma gana frente a la munición")
	await tecla_f()
	await esperar(100)
	comprobar(a.arma_en_hueco("Larga") == "Rifle" and a.arma_en_hueco("BlancaLarga") == "Francotirador", "F recoge el arma anunciada")
	var suministro := current_scene.get_node("Suministro2") as Node3D
	await ir_a(suministro, jugador)
	comprobar((modo._items[2].etiqueta as Label3D).visible, "el suministro gana frente a la caja de munición")
	var cajas := recogibles().contar("municion")
	await tecla_f()
	comprobar(modo.recogidos == 2 and recogibles().contar("municion") == cajas, "F solo recoge el suministro anunciado")


func probar() -> void:
	Zombi.ciegos = true
	Zombi.sordos = true
	ModoBarrio.sobrevivir = false
	await cargar_barrio()
	comprobar_mapa("libre")
	await probar_usos("libre")

	reload_current_scene()
	await scene_changed
	await esperar(12)
	comprobar(recogibles() != null and recogibles().contar("botiquin") == 4 \
		and recogibles().contar("municion") == 6, "libre: al reiniciar vuelven botiquines y munición")
	comprobar(current_scene.find_child("Botiquin0", true, false) != null, "libre: el botiquín reaparece")
	comprobar(current_scene.find_child("Municion0", true, false) != null, "libre: la munición reaparece")

	ModoBarrio.sobrevivir = true
	await cargar_barrio()
	comprobar_mapa("sobrevivir")
	var modo := current_scene.get_node_or_null("Sobrevivir") as SobrevivirBarrio
	comprobar(modo != null, "sobrevivir: la partida sigue activa")
	comprobar(modo.texto_contador() == "Suministros 0/3", "sobrevivir: el contador empieza en 0/3")
	var jugador := current_scene.get_node("Jugador") as Jugador
	jugador.invencible = true
	jugador.health = 55.0
	jugador._danio_t = jugador.reloj
	var bot := current_scene.find_child("Botiquin2", true, false) as Node3D
	await recoger(bot, jugador)
	comprobar(is_equal_approx(jugador.health, 95.0), "sobrevivir: el botiquín cura")
	comprobar(modo.recogidos == 0, "sobrevivir: el botiquín no cuenta como suministro")
	comprobar(modo.texto_contador() == "Suministros 0/3", "sobrevivir: el contador ignora el botiquín")

	poner_reservas(jugador, false, 50)
	var caja := current_scene.find_child("Municion2", true, false) as Node3D
	var antes := reservas(jugador)
	await recoger(caja, jugador)
	var despues := reservas(jugador)
	var subio := false
	for nombre in antes:
		if int(despues[nombre]) > int(antes[nombre]):
			subio = true
	comprobar(subio, "sobrevivir: la munición se puede recoger")
	comprobar(modo.recogidos == 0, "sobrevivir: la munición no cuenta como suministro")

	var caja0 := current_scene.find_child("Suministro0", true, false) as Node3D
	await recoger(caja0, jugador)
	comprobar(modo.recogidos == 1, "sobrevivir: F sigue recogiendo el suministro")
	comprobar(modo.texto_contador() == "Suministros 1/3", "sobrevivir: el contador pasa a 1/3")

	await probar_prioridad(jugador, modo)
	modo._reintentar()
	var limite := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < limite:
		if current_scene != null and current_scene.get_node_or_null("Recogibles") != null \
				and (current_scene.get_node("Recogibles") as RecogiblesCanal).contar("botiquin") == 4 \
				and current_scene.get_node_or_null("Sobrevivir") != null \
				and (current_scene.get_node("Sobrevivir") as SobrevivirBarrio).recogidos == 0:
			break
		await process_frame
		OS.delay_msec(2)
	comprobar(recogibles() != null and recogibles().contar("botiquin") == 4 \
		and recogibles().contar("municion") == 6, "sobrevivir: Reintentar repone botiquines y munición")
	comprobar(current_scene.find_child("Suministro0", true, false) != null, "sobrevivir: Reintentar repone los suministros")

	ModoBarrio.sobrevivir = false
	print("RECOGIBLES comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(1 if fallos else 0)
