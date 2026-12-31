extends SceneTree
## Cobertura de Blender y destrucción persistente por regiones del mismo zombi.
const Bloques := preload("res://scripts/zombis/rotura_bloques.gd")


func _initialize() -> void:
	probar.call_deferred()


func probar() -> void:
	seed(56)
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var completos := 0
	for variante in Zombi.VARIANTES_VISUALES:
		for nombre in RigPersonaje.PIEZAS:
			if nombre == "HumanoidRootPart":
				continue
			var perfil := Bloques.new()
			if perfil.preparar("zombi_" + variante, nombre) and perfil.bloques_restantes() >= 8:
				completos += 1

	var perfiles: Dictionary = Bloques.DATOS.get_meta("variantes")
	var anatomia := true
	for variante in perfiles.values():
		for dato in [["UpperTorso", [2, 4, 5, 6]], ["LowerTorso", [2, 7]], ["Head", [2, 3]], ["LeftUpperLeg", [2, 9]]]:
			var celdas: PackedInt32Array = variante[dato[0]]
			var tejidos := {}
			for i in range(4, celdas.size(), 4):
				tejidos[celdas[i] >> 24] = true
			for tejido in dato[1]:
				anatomia = anatomia and tejidos.has(tejido)

	var z := Zombi.new()
	z.variante_visual = "policia"
	z.deambula = false
	z.position = Vector3(0, 5, 0)
	mundo.add_child(z)
	z.set_process(false)
	z.set_physics_process(false)
	var pecho: Node3D = z.rig.P.UpperTorso
	var base := Bloques.new()
	base.preparar(z.rig.modelo, "UpperTorso")
	var entrada := pecho.to_global(Vector3(-0.32, 0, -0.47))
	var direccion := pecho.global_basis.z
	var roza := not z.romper_bloques("UpperTorso", entrada, direccion, 24.0) and not pecho.has_node("BloquesRestantes")
	var rompe := z.romper_bloques("UpperTorso", entrada, direccion, 176.0)
	var bloqueado := z._piezas_rotas.get("UpperTorso") as Bloques
	var restante := bloqueado.bloques_restantes() if bloqueado != null else 0
	var hueco := z.distancia_impacto_pieza("UpperTorso", entrada - direccion * 2.0, direccion) < 0.0
	var intacto := z.distancia_impacto_pieza("UpperTorso", pecho.to_global(Vector3(0.55, 0, -3)), direccion) > 0.0
	var rayos := bloqueado != null and comparar_rayos(bloqueado, pecho)
	var lado_opuesto := pecho.to_global(Vector3(0.35, 0, -0.47))
	z.romper_bloques("UpperTorso", lado_opuesto, direccion, 76.0)
	var amplia := bloqueado != null and bloqueado.bloques_restantes() < restante
	var mano: Node3D = z.rig.P.RightHand
	var localizada := z.romper_bloques("RightHand", mano.to_global(Vector3(0, 0, -0.23)), mano.global_basis.z, 120.0)
	var piezas := get_nodes_in_group(Bloques.GRUPO)
	var fisica := piezas.size() >= 8 and piezas.size() <= Bloques.MAX_ESCOMBROS and piezas.all(func(n): return n is RigidBody3D)
	await process_frame
	var visual := pecho.get_node_or_null("BloquesRestantes") as MeshInstance3D
	var recorte := visual != null and visual.mesh != null and restante > 0 and restante < base.bloques_restantes()
	var otros := not (z.rig.P.LeftHand as Node3D).has_node("BloquesRestantes")
	var disparo := await probar_arma(mundo, "Francotirador", 12.0)
	var rifle := await probar_arma(mundo, "Rifle", 24.0)
	var machete := await probar_arma(mundo, "Machete", 36.0)
	var bate := await probar_arma(mundo, "Bate", 48.0)
	var puno := await probar_arma(mundo, "puno", 60.0)
	var patada := await probar_arma(mundo, "patada", 72.0)
	var pisoton := await probar_arma(mundo, "pisoton", 84.0)
	disparo = disparo and rifle and machete and bate and puno and patada and pisoton
	var ok := rayos and anatomia and disparo and completos == 180 and roza and rompe and recorte and hueco and intacto and amplia and localizada and otros and fisica
	print("ROTURA_ZOMBIS perfiles=", completos, " rayos=", rayos, " anatomía=", anatomia, " roce=", roza, " rompe=", rompe, " hueco=", hueco,
		" disparo=", disparo, " lado_intacto=", intacto, " repetido=", amplia, " mano=", localizada, " piezas=", piezas.size(),
		" antes=", base.bloques_restantes(), " después=", restante, " fallos=", int(not ok))
	mundo.queue_free()
	await process_frame
	quit(int(not ok))


func comparar_rayos(bloques: Bloques, parte: Node3D) -> bool:
	var lado := Vector3.ONE * bloques._paso
	for z in [-3.0, 0.0, 3.0]:
		for x in [-0.54, -0.25, 0.13, 0.53, 0.81]:
			var origen := Vector3(x, 0.08, z)
			var dir := Vector3(0.13, 0.05, -1.0 if z > 0.0 else 1.0).normalized()
			var esperado := INF
			for celda in bloques._vivos:
				var caja := AABB(Vector3(celda) * bloques._paso - lado * 0.5, lado)
				var p = origen if caja.has_point(origen) else caja.intersects_ray(origen, dir)
				if p != null:
					esperado = minf(esperado, (Vector3(p) - origen).dot(dir))
			var actual := bloques.distancia_rayo(parte, parte.to_global(origen), parte.global_basis * dir)
			if not is_equal_approx(actual, -1.0 if esperado == INF else esperado):
				return false
	return true


func probar_arma(mundo: Node3D, arma: String, x: float) -> bool:
	var z := Zombi.new()
	z.variante_visual = "obrero"
	z.deambula = false
	z.position = Vector3(x, 5, 0)
	mundo.add_child(z)
	z.set_process(false)
	z.set_physics_process(false)
	var j := preload("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = Vector3(x, 5, 9)
	mundo.add_child(j)
	j.set_process(false)
	j.set_physics_process(false)
	j.get_node("Animador").set_process(false)
	j.arsenal.set_process(false)
	if arma in ["puno", "patada", "pisoton"]:
		j.global_position = z.global_position + Vector3.BACK * 2.8
		j.camara.global_position = j.global_position
		j.camara.make_current()
		var blanco := z.centro() + Vector3.BACK * 0.42
		var miembro: Node3D = j.rig.P.RightHand if arma == "puno" else j.rig.P.RightFoot
		miembro.global_position = blanco
		var danio: float = {"puno": 10.0, "patada": 15.0, "pisoton": 30.0}[arma]
		# El pisotón exige un objetivo caído. Comprobar ambas posturas con
		# el mismo contacto para aislar la emisión de sangre del movimiento.
		if arma == "pisoton":
			if j.arsenal._cc_impacto(arma, {"danio": danio, "alcance": 4.0}) or z.health != 100.0:
				return false
			z.derribar(Vector3.ZERO, 2.0)
		var contacto := j.arsenal._cc_impacto(arma, {"danio": danio, "alcance": 4.0})
		var visible := get_nodes_in_group(Efectos.Abanico.GRUPO).any(func(n): return n.patron == Efectos.Patron.GOLPE and n.global_position.distance_to(blanco) < 1.0)
		print("IMPACTO ", arma, " contacto=", contacto, " sangre=", visible, " salud=", z.health)
		return contacto and visible and is_equal_approx(z.health, 100.0 - danio)
	j.arsenal.dar_arma(arma, true)
	j.arsenal._equipar(arma)
	j.arsenal.switching = null
	j.arsenal.modelo_mano.visible = true
	j.arsenal.draw_until = -100.0
	j.arsenal.last_shot = -100.0
	j.aiming = true
	j.en_suelo = true
	var modelo := j.arsenal.modelo_mano as Node3D
	var pecho: Node3D = z.rig.P.UpperTorso
	var blanco := pecho.global_position
	j.camara.global_position = blanco + Vector3.BACK * 9.0
	j.camara.look_at(blanco)
	modelo.global_transform = j.camara.global_transform
	var datos: Dictionary = Armas.WEAPONS[arma]
	var perfil := Bloques.new()
	perfil.preparar(z.rig.modelo, "UpperTorso")
	for cuadro in 3:
		await physics_frame
	if datos.Kind == "Gun":
		var boca := modelo.get_node("Muzzle") as Node3D
		boca.global_transform = j.camara.global_transform
		j.arsenal.shoot()
	else:
		var entrada := pecho.to_global(Vector3(0, 0, 0.44))
		j.arsenal._aplicar_contacto_arma(z, "UpperTorso", entrada, datos)
	var rotura := z._piezas_rotas.get("UpperTorso") as Bloques
	var perdidos := perfil.bloques_restantes() - rotura.bloques_restantes() if rotura else 0
	var proporcion := float(perdidos) / perfil.bloques_restantes()
	var esperado := Efectos.Patron.BALA if datos.Kind == "Gun" else (Efectos.Patron.CORTE if arma == "Machete" else Efectos.Patron.GOLPE)
	var cercanas := get_nodes_in_group(Efectos.Abanico.GRUPO).filter(func(n): return n.global_position.distance_to(blanco) < 1.6)
	var salpica: bool = cercanas.size() == 1 and cercanas[0].patron == esperado
	var vida := is_equal_approx(z.health, maxf(0.0, 100.0 - float(datos.Damage)))
	print("IMPACTO ", arma, " rotura=", proporcion, " sangre=", salpica, " salud=", z.health)
	return vida and salpica and pecho.has_node("ChorroSangre") and proporcion > (0.20 if arma in ["Francotirador", "Machete"] else 0.01)
