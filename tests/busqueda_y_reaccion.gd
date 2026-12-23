extends SceneTree
## Búsqueda táctica, heridas lejanas y oclusión por cuerpos.
## godot --headless --fixed-fps 60 -s tests/busqueda_y_reaccion.gd

const M := 1.0 / 0.31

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
		printerr("MAL busqueda_y_reaccion: ", texto)


func esperar(segundos: float) -> void:
	for i in maxi(1, int(segundos * 60.0)):
		await process_frame


func pies() -> Vector3:
	return J.global_position - Vector3(0, J.center_cur, 0)


func tecla(k: Key, pulsada: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = pulsada
	Input.parse_input_event(e)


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


func mirando_al_jugador(dir: Vector3, lejos: float, de_espaldas := false) -> Zombi:
	var d := dir.normalized()
	var giro := rad_to_deg(atan2(-d.x, -d.z) if de_espaldas else atan2(d.x, d.z))
	return dz.crear_zombi(pies() + d * lejos, giro, false)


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


func esperar_estado(z: Zombi, estados: Array, max_s: float) -> float:
	var t := 0.0
	while t < max_s and not (z.estado in estados):
		await process_frame
		t += 1.0 / 60.0
	return t


func puntos_busqueda(z: Zombi) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for p in z._busqueda:
		pts.append(p)
	if z._destino != null:
		pts.append(z._destino as Vector3)
	if z.pista != null:
		pts.append(z.pista.pos)
	return pts


func hay_punto_mas_alla(pts: Array[Vector3], eje: Vector3, umbral: float) -> bool:
	for p in pts:
		if p.dot(eje) > umbral:
			return true
	return false


func probar() -> void:
	await _esquina_sin_telepatia()
	await _reparto_esquina()
	await _herida_lejana()
	await _companero_herido()
	await _occlusion_cuerpos()
	print("BUSQUEDA_Y_REACCION comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(0 if fallos == 0 else 1)


## 1. Pierde de vista al doblar la L de la cornisa: busca más allá, sin telepatía ni muro cerrado.
func _esquina_sin_telepatia() -> void:
	await cargar()
	Zombi.sordos = true
	# Cornisa en L del nivel, ya horneada: A en z≈-25 m, B en x≈-39 m.
	var sur := Vector3(-35.0, 0.0, -28.5) * M
	J.teletransportar(sur, 180.0)
	await esperar(0.25)
	var z := dz.crear_zombi(Vector3(-35.0, 0.0, -36.0) * M, 180.0, false)
	await esperar(0.2)
	comprobar(await esperar_visto(z, 4.5), "el zombi ve al jugador al sur de la cornisa")
	# Sale por el este, sube al norte y vuelve al oeste: queda detrás de la cornisa A.
	J.yaw = -PI / 2
	tecla(KEY_SHIFT, true)
	tecla(KEY_W, true)
	await esperar(1.45)
	J.yaw = PI
	await esperar(1.35)
	J.yaw = PI / 2
	await esperar(1.15)
	tecla(KEY_W, false)
	tecla(KEY_SHIFT, false)
	var t := 0.0
	while t < 4.0 and z._visto:
		await process_frame
		t += 1.0 / 60.0
	comprobar(not z._visto, "al doblar la esquina deja de verle (%.1f s)" % t)
	var visto := z._ultima_vista_pos
	var dest_perdida = z._destino
	# El jugador se aleja aún más: la búsqueda no puede seguir la posición en vivo.
	J.teletransportar(Vector3(24.2, 0, 0) / 0.31, -PI / 2)
	await esperar_estado(z, [Zombi.Estado.BUSCAR, Zombi.Estado.INVESTIGAR, Zombi.Estado.PERSEGUIR], 6.0)
	await esperar(0.4)
	var pts := puntos_busqueda(z)
	if dest_perdida != null:
		pts.append(dest_perdida as Vector3)
	if z.estado != Zombi.Estado.BUSCAR:
		await esperar_estado(z, [Zombi.Estado.BUSCAR], 8.0)
		pts.append_array(puntos_busqueda(z))
	comprobar(z.pista != null and z.pista.pos.distance_to(J.global_position) > 8.0,
		"no lee la posición actual del jugador (pista a %.1f)" % (z.pista.pos.distance_to(J.global_position) if z.pista else -1.0))
	comprobar(visto.distance_to(J.global_position) > 6.0, "la última vista queda atrás, no en el jugador oculto")
	# El norte de la cornisa A (z > -24 m) es el lado oculto al doblar el extremo este.
	var mas_alla := hay_punto_mas_alla(pts, Vector3(0, 0, 1), -24.0 * M + 1.5)
	comprobar(mas_alla, "elige un punto más allá de la esquina (n=%d, estado %s)" % [pts.size(), z.nombre_estado()])
	var muro_cerrado := false
	for p in pts:
		if not z.ruta_busqueda_ok(p):
			muro_cerrado = true
	comprobar(not muro_cerrado, "ningún punto de búsqueda queda tras un muro cerrado o con ruta absurda")
	if z.estado == Zombi.Estado.BUSCAR:
		var rumbos := {}
		var t_mira := 0.0
		while t_mira < float(ZConfig.ZOMBI.BuscarMirar) + 0.2 and z.estado == Zombi.Estado.BUSCAR:
			rumbos[snappedf(z.rotation.y, 0.2)] = true
			await esperar(0.1)
			t_mira += 0.1
		comprobar(rumbos.size() >= 2, "al registrar un punto barre varios rumbos (%d)" % rumbos.size())
	# Pared larga cerrada en campo abierto: el abanico no debe reclamar el otro lado.
	await cargar()
	Zombi.sordos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	pared(pies() + Vector3(-10, 6, 0), Vector3(1.2, 12, 36))
	dz.preparar(nivel.get_node("Geometria"))
	await esperar(0.4)
	var z2 := mirando_al_jugador(Vector3(-1, 0, 0), 18.0)
	z2.estado = Zombi.Estado.BUSCAR
	var base := pies() + Vector3(-4, 0, 0)
	var asignados := dz.asignar_busqueda(z2, base, Vector3(-1, 0, 0), 3)
	var cruzo := false
	for p in asignados:
		if p.x < pies().x - 10.5:
			cruzo = true
	comprobar(not cruzo, "con un muro cerrado no elige un punto al otro lado (%d puntos)" % asignados.size())
	for p in asignados:
		comprobar(z2.ruta_busqueda_ok(p), "el punto filtrado tiene ruta navegable razonable")


## 2. Varios zombis que buscan tras la esquina se reparte puntos sin solaparse.
func _reparto_esquina() -> void:
	await cargar()
	Zombi.sordos = true
	var sur := Vector3(-35.0, 0.0, -28.5) * M
	J.teletransportar(sur, 180.0)
	await esperar(0.25)
	var a := dz.crear_zombi(Vector3(-36.2, 0.0, -36.0) * M, 180.0, false)
	var b := dz.crear_zombi(Vector3(-33.6, 0.0, -36.6) * M, 180.0, false)
	comprobar(await esperar_visto(a, 4.5), "A ve antes de buscar en la esquina")
	await esperar_visto(b, 2.5)
	J.yaw = -PI / 2
	tecla(KEY_SHIFT, true)
	tecla(KEY_W, true)
	await esperar(1.45)
	J.yaw = PI
	await esperar(1.35)
	J.yaw = PI / 2
	await esperar(1.15)
	tecla(KEY_W, false)
	tecla(KEY_SHIFT, false)
	var t_oculto := 0.0
	while t_oculto < 4.0 and (a._visto or b._visto):
		await process_frame
		t_oculto += 1.0 / 60.0
	J.teletransportar(Vector3(24.2, 0, 0) / 0.31, -PI / 2)
	var t := 0.0
	while t < 14.0 and (a.estado != Zombi.Estado.BUSCAR or b.estado != Zombi.Estado.BUSCAR):
		await process_frame
		t += 1.0 / 60.0
	comprobar(a.estado == Zombi.Estado.BUSCAR and b.estado == Zombi.Estado.BUSCAR,
		"los dos pasan a buscar tras la esquina (%s, %s)" % [a.nombre_estado(), b.nombre_estado()])
	var pa: Vector3 = a._busqueda[0] if not a._busqueda.is_empty() else (a._destino if a._destino != null else a.global_position)
	var pb: Vector3 = b._busqueda[0] if not b._busqueda.is_empty() else (b._destino if b._destino != null else b.global_position)
	comprobar(pa.distance_to(pb) > 2.5, "no registran el mismo primer punto (%.1f studs)" % pa.distance_to(pb))
	var distintos := {}
	for p in a._busqueda:
		distintos[p.round()] = true
	for p in b._busqueda:
		distintos[p.round()] = true
	if a._destino != null:
		distintos[(a._destino as Vector3).round()] = true
	if b._destino != null:
		distintos[(b._destino as Vector3).round()] = true
	comprobar(distintos.size() >= 3, "entre los dos cubren varios sitios distintos (%d)" % distintos.size())
	var claims := dz.puntos_reclamados()
	comprobar(claims.size() >= 2, "el director marca zonas reclamadas (%d)" % claims.size())
	for i in claims.size():
		for j in range(i + 1, claims.size()):
			comprobar(claims[i].distance_to(claims[j]) >= float(ZConfig.ZOMBI.JauriaBusquedaSep) * 0.55,
				"las reclamaciones no se solapan (%.1f)" % claims[i].distance_to(claims[j]))


## 3. Herida lejana: avanza por la dirección aparente, busca el sector y un segundo impacto profundiza.
func _herida_lejana() -> void:
	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	var adelante := Vector3(-1, 0, 0)
	var z := dz.crear_zombi(pies() + adelante * 90.0, 90.0, false)
	await esperar(0.25)
	z.recibir_danio(10.0, "UpperTorso", adelante * 45.0)
	await esperar(0.2)
	comprobar(z.pista != null and not z.pista.del_jugador, "la herida lejana no revela al jugador")
	comprobar(z.pista.pos.distance_to(J.global_position) > 50.0,
		"la pista no es la posición exacta (queda a %.0f)" % z.pista.pos.distance_to(J.global_position))
	var hacia_j := Rbx.flat(J.global_position - z.global_position).normalized()
	var hacia_pista := Rbx.flat(z.pista.pos - z.global_position)
	comprobar(hacia_pista.length() > 18.0 and hacia_pista.normalized().dot(hacia_j) > 0.85,
		"avanza hacia el origen aparente (%.0f studs)" % hacia_pista.length())
	comprobar(z._busqueda_dir.dot(hacia_j) > 0.85, "guarda _busqueda_dir hacia el impacto")
	comprobar(z.estado == Zombi.Estado.INVESTIGAR, "investiga, no persigue (%s)" % z.nombre_estado())
	var avance1 := hacia_pista.length()
	# Llega a investigar y debe registrar el sector, no rendirse al momento.
	var t := 0.0
	while t < 16.0 and z.estado != Zombi.Estado.BUSCAR:
		await process_frame
		t += 1.0 / 60.0
	comprobar(z.estado == Zombi.Estado.BUSCAR, "al llegar hace búsqueda dirigida (%s, %.1f s)" % [z.nombre_estado(), t])
	comprobar(z._busqueda.size() >= 2, "prepara varios puntos en el sector (%d)" % z._busqueda.size())
	var en_sector := 0
	for p in z._busqueda:
		var d := Rbx.flat(p - z.global_position)
		if d.length() > 1.0 and d.normalized().dot(z._busqueda_dir) > 0.15:
			en_sector += 1
	comprobar(en_sector >= 1, "los puntos miran al sector de donde vino el golpe (%d)" % en_sector)
	var pos_antes := z.global_position
	var pista_antes := z.pista.pos
	z.recibir_danio(8.0, "UpperTorso", adelante * 45.0)
	await esperar(0.2)
	comprobar(z.pista != null and not z.pista.del_jugador, "el segundo impacto sigue sin revelar al jugador")
	comprobar(z.pista.pos.distance_to(J.global_position) > 8.0,
		"tampoco ahora conoce la posición exacta (%.0f)" % z.pista.pos.distance_to(J.global_position))
	var avance2 := Rbx.flat(z.pista.pos - pos_antes).length()
	comprobar(avance2 > 8.0 or z.pista.pos.distance_to(pista_antes) > 6.0,
		"el segundo impacto profundiza el avance (%.1f studs)" % avance2)
	comprobar(z._herida_golpes >= 2, "cuenta el impacto repetido (%d)" % z._herida_golpes)
	# Un muro cerrado en la línea de tiro no debe empujar la pista al otro lado.
	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	pared(pies() + Vector3(-18, 6, 0), Vector3(1.2, 12, 28))
	dz.preparar(nivel.get_node("Geometria"))
	await esperar(0.35)
	var z2 := dz.crear_zombi(pies() + Vector3(-28, 0, 0), 90.0, false)
	await esperar(0.2)
	z2.recibir_danio(10.0, "UpperTorso", Vector3(-1, 0, 0) * 45.0)
	await esperar(0.15)
	comprobar(z2.pista != null and not z2.pista.del_jugador, "tras el muro sigue sin conocer al jugador")
	comprobar(z2.pista.pos.x < pies().x - 16.0,
		"no empuja la pista a través del muro cerrado (x=%.1f, jugador x=%.1f)" % [z2.pista.pos.x, pies().x])
	# Muro a menos de 2 studs: el mínimo antiguo de 2 studs cruzaba la pared.
	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	pared(pies() + Vector3(-20.4, 6, 0), Vector3(1.2, 12, 20))
	dz.preparar(nivel.get_node("Geometria"))
	await esperar(0.35)
	var z3 := dz.crear_zombi(pies() + Vector3(-22.0, 0, 0), 90.0, false)
	await esperar(0.2)
	z3.recibir_danio(10.0, "UpperTorso", Vector3(-1, 0, 0) * 45.0)
	await esperar(0.15)
	var cara_muro := pies().x - 21.0
	comprobar(z3.pista != null and not z3.pista.del_jugador, "con el muro cerca sigue sin conocer al jugador")
	comprobar(z3.pista.pos.x < cara_muro,
		"un muro a menos de 2 studs no empuja la pista al otro lado (x=%.1f, cara %.1f)" % [z3.pista.pos.x, cara_muro])
	var detras := z3._punto_navegable(z3._pies() + Vector3(3.0, 0, 0))
	comprobar(not z3.ruta_busqueda_ok(detras) or detras.x < cara_muro,
		"un punto cercano tras el muro no pasa la ruta (x=%.1f)" % detras.x)


## 4. Un compañero muy cercano reacciona hacia la amenaza y respeta Zombi.sordos.
func _companero_herido() -> void:
	await cargar()
	Zombi.ciegos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	var a := dz.crear_zombi(pies() + Vector3(-50, 0, 0), 90.0, false)
	var b := dz.crear_zombi(pies() + Vector3(-56, 0, 3), -90.0, false)
	await esperar(0.25)
	a.recibir_danio(10.0, "UpperTorso", Vector3(-1, 0, 0) * 45.0)
	await esperar(0.25)
	comprobar(a.pista != null and not a.pista.del_jugador, "el herido no recibe la posición del jugador")
	comprobar(b.estado != Zombi.Estado.DEAMBULAR, "el compañero cercano deja de deambular (%s)" % b.nombre_estado())
	comprobar(b.pista != null and not b.pista.del_jugador, "el compañero no recibe telepatía de la posición")
	if b.pista:
		var hacia := Rbx.flat(b.pista.pos - b.global_position)
		comprobar(hacia.length() > 2.0 and hacia.normalized().dot(Vector3(1, 0, 0)) > 0.35,
			"investiga hacia la dirección de amenaza (dot %.2f)" % (hacia.normalized().dot(Vector3(1, 0, 0)) if hacia.length() > 0.1 else 0.0))
		comprobar(b.pista.pos.distance_to(J.global_position) > 20.0,
			"su pista no es el jugador (%.1f)" % b.pista.pos.distance_to(J.global_position))

	await cargar()
	Zombi.ciegos = true
	Zombi.sordos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.2)
	a = dz.crear_zombi(pies() + Vector3(-50, 0, 0), 90.0, false)
	b = dz.crear_zombi(pies() + Vector3(-56, 0, 3), -90.0, false)
	await esperar(0.25)
	a.recibir_danio(10.0, "UpperTorso", Vector3(-1, 0, 0) * 45.0)
	await esperar(0.3)
	comprobar(a.estado != Zombi.Estado.DEAMBULAR, "aunque estén sordos, el herido sí reacciona (%s)" % a.nombre_estado())
	comprobar(b.estado == Zombi.Estado.DEAMBULAR and b.pista == null,
		"con Zombi.sordos el compañero no oye la alerta (%s)" % b.nombre_estado())


## 5. Otros zombis vivos interpuestos reducen o tapan la vista; el caso despejado no cambia.
func _occlusion_cuerpos() -> void:
	await cargar()
	Zombi.sordos = true
	J.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(0.25)
	var obs := mirando_al_jugador(Vector3(-1, 0, 0), 22.0)
	await esperar(0.2)
	var ojos := obs.global_position + Vector3(0, 2.0, 0)
	var libre := obs._fraccion_visible(J, ojos, true)
	comprobar(libre >= 0.99, "sin nadie en medio la fracción visible sigue llena (%.2f)" % libre)
	var cuanto_libre := obs._cuanto_ve()
	comprobar(cuanto_libre > 0.0, "en el caso despejado sigue viendo al jugador (%.3f)" % cuanto_libre)
	# Un compañero vivo de pie, justo en la línea de visión.
	var tapa := dz.crear_zombi(pies() + Vector3(-11, 0, 0), -90.0, false)
	await esperar(0.2)
	var tapada := obs._fraccion_visible(J, ojos, true)
	comprobar(tapada < libre - 0.3, "un zombi vivo interpuesto reduce la fracción (%.2f -> %.2f)" % [libre, tapada])
	comprobar(tapada <= 0.34, "si cubre los rayos, la vista queda tapada o casi (%.2f)" % tapada)
	var cuanto_tapado := obs._cuanto_ve()
	comprobar(cuanto_tapado < cuanto_libre, "la sospecha por segundo baja con el cuerpo en medio (%.3f < %.3f)" % [cuanto_tapado, cuanto_libre])
	# El propio observador, el jugador y un caído no deben anular el caso despejado.
	tapa.queue_free()
	await esperar(0.2)
	var otra_vez := obs._fraccion_visible(J, ojos, true)
	comprobar(otra_vez >= 0.99, "al quitar al compañero vuelve el caso despejado (%.2f)" % otra_vez)
	var propio := obs._fraccion_visible(J, ojos, true)
	comprobar(propio >= 0.99, "el propio zombi no se tapa a sí mismo (%.2f)" % propio)
	# Contacto y ataque siguen mirando el escenario, no a otros cuerpos.
	comprobar(obs._fraccion_visible(J, ojos, false) >= 0.99, "sin cuerpos, la consulta de paredes sigue despejada")
