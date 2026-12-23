extends SceneTree
## Memoria de jauría, oclusión, anti-cascada, flancos y búsqueda compartida.
## godot --headless --fixed-fps 60 -s tests/jauria_memoria.gd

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
		printerr("MAL jauria_memoria: ", texto)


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


func mirando_al_jugador(dir: Vector3, lejos: float, de_espaldas := false) -> Zombi:
	var d := dir.normalized()
	var giro := rad_to_deg(atan2(-d.x, -d.z) if de_espaldas else atan2(d.x, d.z))
	return dz.crear_zombi(pies() + d * lejos, giro, false)


func pared(centro: Vector3, tam: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	sb.add_child(cs)
	nivel.add_child(sb)
	sb.global_position = centro
	return sb


func esperar_visto(z: Zombi, max_s: float) -> bool:
	var t := 0.0
	while t < max_s and not z._visto:
		await process_frame
		t += 1.0 / 60.0
	return z._visto


func probar() -> void:
	await _propagacion()
	await _radio_y_pared()
	await _sin_telepatia()
	await _anti_cascada()
	await _fila_densa()
	await _reaviso_tras_calma()
	await _sordos_y_ciegos()
	await _flancos()
	await _busqueda_compartida()
	print("JAURIA_MEMORIA comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(0 if fallos == 0 else 1)


func _propagacion() -> void:
	await cargar()
	var a := mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	# B detrás de A, de espaldas al jugador y fuera de su vista.
	var b := dz.crear_zombi(pies() + Vector3(-28, 0, 0), -90.0, false) # de espaldas al jugador
	await esperar(0.2)
	comprobar(await esperar_visto(a, 4.0), "A confirma al jugador con la vista")
	await esperar(0.25)
	comprobar(dz.confianza_jauria() > 0.3, "la memoria de jauría guarda confianza (%.2f)" % dz.confianza_jauria())
	comprobar(dz.confianza_jauria() <= float(ZConfig.ZOMBI.JauriaConfianza) + 0.001,
		"la confianza compartida no supera JauriaConfianza (%.2f)" % dz.confianza_jauria())
	comprobar(dz.posicion_jauria().distance_to(J.global_position) < 3.0,
		"la memoria guarda la última posición observada")
	comprobar(not b._visto, "B no ve al jugador por sí mismo (sospecha %.2f)" % b.sospecha)
	comprobar(b.pista != null and b.pista.del_jugador, "B recibe el aviso con rastro del jugador")
	if b.pista:
		comprobar(b.pista.pos.distance_to(a._ultima_vista_pos) < 4.0, "B recibe la posición observada, no otra")
	comprobar(b.estado != Zombi.Estado.DEAMBULAR, "B deja de deambular al oír a la jauría (%s)" % b.nombre_estado())
	var rumbo := dz.velocidad_jauria()
	comprobar(rumbo.length() < 2.0, "con el jugador quieto el rumbo compartido es casi nulo (%.2f)" % rumbo.length())
	# El jugador echa a andar: el siguiente aviso lleva rumbo.
	J.yaw = PI / 2
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_W
	tecla.keycode = KEY_W
	tecla.pressed = true
	Input.parse_input_event(tecla)
	await esperar(1.0)
	a._jauria_emit_t = -99.0
	await esperar(0.4)
	comprobar(Rbx.flat(J.vel_real).length() >= 0.4 and dz.velocidad_jauria().length() > 1.0,
		"si el jugador se mueve, la memoria guarda el rumbo (%.2f, jugador %.2f)" % [
			dz.velocidad_jauria().length(), Rbx.flat(J.vel_real).length()])
	tecla.pressed = false
	Input.parse_input_event(tecla)


func _radio_y_pared() -> void:
	await cargar()
	var a := mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	var lejos := dz.crear_zombi(pies() + Vector3(-16, 0, 70), 180.0, false)
	comprobar(await esperar_visto(a, 4.0), "A ve al jugador para la prueba de radio")
	await esperar(0.3)
	comprobar(lejos.pista == null and lejos.estado == Zombi.Estado.DEAMBULAR,
		"un zombi a 70 studs no recibe telepatía (%s)" % lejos.nombre_estado())

	await cargar()
	a = mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	var b := dz.crear_zombi(pies() + Vector3(-16, 0, 26), 180.0, false)
	pared(pies() + Vector3(-16, 6, 13), Vector3(18, 12, 1.2))
	await esperar(0.2)
	comprobar(await esperar_visto(a, 4.0), "A ve al jugador con pared hacia B")
	await esperar(0.35)
	var dist_ab := a.global_position.distance_to(b.global_position)
	comprobar(dist_ab < float(ZConfig.ZOMBI.JauriaRadio), "B está dentro del radio abierto (%.1f)" % dist_ab)
	comprobar(b.pista == null or not b.pista.del_jugador,
		"con pared en medio el aviso no llega (estado %s)" % b.nombre_estado())


func _sin_telepatia() -> void:
	await cargar()
	var a := mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	var b := dz.crear_zombi(pies() + Vector3(-28, 0, 0), -90.0, false)
	comprobar(await esperar_visto(a, 4.0), "A ve al jugador antes de perderlo")
	await esperar(0.25)
	var visto := a._ultima_vista_pos
	Zombi.ciegos = true
	J.teletransportar(pies() + Vector3(36, 0, 28), 0)
	await esperar(1.0)
	comprobar(dz.posicion_jauria().distance_to(visto) < 4.0,
		"al perder la vista la memoria se queda en la última observación")
	comprobar(dz.posicion_jauria().distance_to(J.global_position) > 20.0,
		"nadie transmite la posición en vivo del jugador")
	if b.pista:
		comprobar(b.pista.pos.distance_to(J.global_position) > 16.0,
			"B no sigue la posición actual si nadie ve (pista a %.1f)" % b.pista.pos.distance_to(J.global_position))
	comprobar(not b._visto, "B no marca visto sin contacto visual")


func _anti_cascada() -> void:
	await cargar()
	var fila: Array[Zombi] = []
	# A ve al jugador; el resto, en fila hacia -X, de espaldas, cada 20 studs.
	fila.append(mirando_al_jugador(Vector3(-1, 0, 0), 16.0))
	for i in 5:
		var z := dz.crear_zombi(pies() + Vector3(-36.0 - 20.0 * i, 0, 0), -90.0, false)
		fila.append(z)
	comprobar(await esperar_visto(fila[0], 4.0), "el origen de la fila ve al jugador")
	await esperar(1.2)
	var enterados := 0
	for z in fila:
		if z.pista != null and z.pista.del_jugador:
			enterados += 1
	comprobar(enterados < fila.size(), "la alerta de jauría no reparte el rastro a toda la fila (%d de %d)" % [enterados, fila.size()])
	comprobar(fila[fila.size() - 1].pista == null or not fila[fila.size() - 1].pista.del_jugador,
		"el último de la fila no recibe la posición del jugador")
	var gen1 := dz.jauria_gen
	await esperar(3.0)
	var enterados2 := 0
	for z in fila:
		if z.pista != null and z.pista.del_jugador:
			enterados2 += 1
	comprobar(enterados2 <= enterados + 1, "la cadena no sigue creciendo sola (%d -> %d)" % [enterados, enterados2])
	comprobar(dz.jauria_gen <= gen1 + 3, "no hay bucle eterno de generaciones (%d -> %d)" % [gen1, dz.jauria_gen])


func _fila_densa() -> void:
	await cargar()
	var fila: Array[Zombi] = []
	# Nueve zombis cada 12 studs: el aviso no debe recorrer la fila en cadena.
	fila.append(mirando_al_jugador(Vector3(-1, 0, 0), 16.0))
	for i in 8:
		fila.append(dz.crear_zombi(pies() + Vector3(-28.0 - 12.0 * i, 0, 0), -90.0, false))
	comprobar(await esperar_visto(fila[0], 4.0), "el origen de la fila densa ve al jugador")
	await esperar(1.0)
	var enterados_1 := 0
	for z in fila:
		if z.pista != null and z.pista.del_jugador:
			enterados_1 += 1
	await esperar(9.0)
	var enterados_10 := 0
	var despiertos := 0
	for z in fila:
		if z.pista != null and z.pista.del_jugador:
			enterados_10 += 1
		if z.estado != Zombi.Estado.DEAMBULAR:
			despiertos += 1
	comprobar(enterados_10 < fila.size(),
		"a 12 studs la alerta no reparte el rastro a toda la fila (%d de %d)" % [enterados_10, fila.size()])
	comprobar(fila[fila.size() - 1].pista == null or not fila[fila.size() - 1].pista.del_jugador,
		"el último de la fila densa no recibe la posición del jugador")
	comprobar(enterados_10 <= enterados_1 + 1,
		"en 10 s la cadena densa no sigue creciendo (%d -> %d)" % [enterados_1, enterados_10])
	comprobar(despiertos < fila.size(),
		"la fila densa no despierta entera (%d de %d fuera de deambular)" % [despiertos, fila.size()])
	comprobar(fila[fila.size() - 1].estado == Zombi.Estado.DEAMBULAR,
		"el último de la fila densa sigue deambulando (%s)" % fila[fila.size() - 1].nombre_estado())


func _reaviso_tras_calma() -> void:
	await cargar()
	var a := mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	var x := dz.crear_zombi(pies() + Vector3(-28, 0, 0), -90.0, false)
	comprobar(await esperar_visto(a, 4.0), "A ve al jugador para avisar a X")
	await esperar(0.35)
	comprobar(x.pista != null and x.pista.del_jugador, "X recibe el aviso de A")
	comprobar(x._jauria_por_aviso, "X queda en silencio mientras dura ese aviso")
	# A y el jugador se alejan: la jauría se calma y X tiene que poder volver a deambular.
	a.global_position = x.global_position + Vector3(0, 0, 160)
	J.teletransportar(pies() + Vector3(140, 0, 140), 0)
	var t := 0.0
	while t < 30.0 and (x.estado != Zombi.Estado.DEAMBULAR or dz.confianza_jauria() > 0.02):
		await process_frame
		t += 1.0 / 60.0
	comprobar(x.estado == Zombi.Estado.DEAMBULAR, "X vuelve a deambular cuando la jauría se calma (%s, %.1f s)" % [x.nombre_estado(), t])
	comprobar(dz.confianza_jauria() <= 0.02, "la memoria compartida caduca (%.2f)" % dz.confianza_jauria())
	comprobar(not x._jauria_por_aviso, "al calmarse, X deja de estar silenciado por el aviso anterior")
	# X ve al jugador por su cuenta; Y, cerca y de espaldas, tiene que oír el aviso nuevo.
	var frente := -x.global_transform.basis.z
	frente.y = 0.0
	if frente.length() < 0.1:
		frente = Vector3(-1, 0, 0)
	frente = frente.normalized()
	var x_pies := x.global_position - Vector3(0, Zombi.CENTRO, 0)
	J.teletransportar(x_pies + frente * 16.0, rad_to_deg(atan2(frente.x, frente.z)))
	x.rotation.y = atan2(-frente.x, -frente.z)
	x.sospecha = 0.0
	x._visto = false
	var y_pies := x_pies - frente * 12.0
	var y := dz.crear_zombi(y_pies, rad_to_deg(atan2(frente.x, frente.z)), false)
	await esperar(0.2)
	comprobar(await esperar_visto(x, 4.0), "tras la calma, X ve al jugador por sí mismo")
	await esperar(0.35)
	comprobar(not y._visto, "Y no ve al jugador por sí mismo (sospecha %.2f)" % y.sospecha)
	comprobar(y.pista != null and y.pista.del_jugador, "Y recibe el aviso nuevo de X")
	comprobar(y.estado != Zombi.Estado.DEAMBULAR, "Y deja de deambular al oír a X (%s)" % y.nombre_estado())


func _sordos_y_ciegos() -> void:
	await cargar()
	Zombi.sordos = true
	var a := mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	var b := dz.crear_zombi(pies() + Vector3(-28, 0, 0), -90.0, false)
	comprobar(await esperar_visto(a, 4.0), "aunque estén sordos, A puede ver al jugador")
	await esperar(0.3)
	comprobar((b.pista == null or not b.pista.del_jugador) and not b._visto,
		"con Zombi.sordos B no oye el aviso de jauría (%s, sospecha %.2f)" % [b.nombre_estado(), b.sospecha])

	await cargar()
	Zombi.ciegos = true
	a = mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	b = dz.crear_zombi(pies() + Vector3(-28, 0, 0), 90.0, false)
	await esperar(3.0)
	comprobar(not a._visto and a.sospecha == 0.0, "con Zombi.ciegos A no confirma al jugador")
	comprobar(dz.confianza_jauria() <= 0.02, "sin vista no hay memoria visual compartida (%.2f)" % dz.confianza_jauria())
	comprobar(b.pista == null, "B no recibe un aviso visual que nadie ha podido emitir")

	await cargar()
	# B ciego no aplica por zombi: se cubre con A vidente y B de espaldas, ya hecho.
	# Aquí B oye el aviso aunque no esté mirando: la ceguera global se apaga.
	Zombi.ciegos = false
	a = mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	b = dz.crear_zombi(pies() + Vector3(-28, 0, 0), -90.0, false)
	comprobar(await esperar_visto(a, 4.0), "A vidente confirma")
	await esperar(0.3)
	comprobar(b.pista != null and b.pista.del_jugador, "B, sin ver, recibe el aviso si no está sordo")


func _flancos() -> void:
	await cargar()
	var a := mirando_al_jugador(Vector3(-1, 0, 0), 18.0)
	var b := mirando_al_jugador(Vector3(-0.7, 0, 0.7), 18.0)
	var c := mirando_al_jugador(Vector3(-0.7, 0, -0.7), 18.0)
	comprobar(await esperar_visto(a, 4.5), "el grupo confirma al jugador")
	await esperar_visto(b, 2.0)
	await esperar_visto(c, 2.0)
	await esperar(0.6)
	dz.asignar_roles_jauria()
	var roles := {a.flanco: true, b.flanco: true, c.flanco: true}
	comprobar(a.estado == Zombi.Estado.PERSEGUIR or b.estado == Zombi.Estado.PERSEGUIR or c.estado == Zombi.Estado.PERSEGUIR,
		"al menos uno persigue")
	comprobar(roles.size() >= 2, "el grupo no comparte un único flanco (%s, %s, %s)" % [a.flanco, b.flanco, c.flanco])
	var izq := mini(a.flanco, mini(b.flanco, c.flanco))
	var der := maxi(a.flanco, maxi(b.flanco, c.flanco))
	comprobar(izq <= 0 and der >= 0 and izq != der, "hay flanco izquierdo y derecho (%d .. %d)" % [izq, der])
	# Con cuatro, alguien puede cortar la huida.
	var d := mirando_al_jugador(Vector3(0, 0, 1), 18.0)
	await esperar_visto(d, 3.0)
	J.yaw = 0.0
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_W
	tecla.pressed = true
	Input.parse_input_event(tecla)
	await esperar(0.8)
	tecla.pressed = false
	Input.parse_input_event(tecla)
	dz.asignar_roles_jauria()
	var cortes := int(a.rol_corte) + int(b.rol_corte) + int(c.rol_corte) + int(d.rol_corte)
	comprobar(cortes <= 1, "como mucho un zombi corta la huida (%d)" % cortes)
	b.estado = Zombi.Estado.DEAMBULAR
	c.estado = Zombi.Estado.DEAMBULAR
	d.estado = Zombi.Estado.DEAMBULAR
	a.estado = Zombi.Estado.PERSEGUIR
	a.flanco = 1
	dz.asignar_roles_jauria()
	comprobar(a.flanco == 0 and not a.rol_corte, "si queda un solo perseguidor, vuelve al centro (%d)" % a.flanco)


func _busqueda_compartida() -> void:
	await cargar()
	Zombi.sordos = true # que no se persigan por ruido al perder de vista
	var a := mirando_al_jugador(Vector3(-1, 0, 0), 16.0)
	var b := mirando_al_jugador(Vector3(-1, 0, 0.15), 18.0)
	comprobar(await esperar_visto(a, 4.0), "A ve antes de buscar")
	await esperar_visto(b, 2.5)
	J.teletransportar(Vector3(24.2, 0, 0) / 0.31, -PI / 2)
	var t := 0.0
	while t < 12.0 and (a.estado != Zombi.Estado.BUSCAR or b.estado != Zombi.Estado.BUSCAR):
		await process_frame
		t += 1.0 / 60.0
	comprobar(a.estado == Zombi.Estado.BUSCAR and b.estado == Zombi.Estado.BUSCAR,
		"los dos pasan a buscar (%s, %s)" % [a.nombre_estado(), b.nombre_estado()])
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
	a.queue_free()
	await esperar(0.15)
	var claims_tras_baja := dz.puntos_reclamados()
	comprobar(claims_tras_baja.size() < claims.size(),
		"al liberar a un buscador se sueltan sus reclamaciones (%d -> %d)" % [claims.size(), claims_tras_baja.size()])
