extends SceneTree
## Comprueba marcas ancladas, emisión por zona y separación de ramas del ragdoll.

func _initialize() -> void:
	probar.call_deferred()


func esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


func probar() -> void:
	var simulacion := Node3D.new()
	root.add_child(simulacion)
	current_scene = simulacion
	var carga := probar_rafaga(simulacion)
	var variedad := await probar_chorros(simulacion)
	carga = carga and variedad
	simulacion.queue_free()
	await process_frame
	seed(15)
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.deambula = false
	z.position.y = 12.0
	mundo.add_child(z)
	var pecho: Node3D = z.rig.P.UpperTorso
	var cabeza: Node3D = z.rig.P.Head
	Efectos.perforar(pecho, pecho.to_global(Vector3(0, 0, -0.51)), Vector3.BACK, 1.3, "UpperTorso")
	Efectos.perforar(cabeza, cabeza.to_global(Vector3(0, 0, -0.46)), Vector3.BACK, 1.3, "Head")
	var marca := pecho.get_node("Heridas/Perforacion") as Node3D
	var local := marca.position
	var torrente := pecho.get_node("ChorroSangre") as Efectos.ChorroSangre
	var breve := cabeza.get_node("ChorroSangre") as Efectos.ChorroSangre
	var perfiles := torrente.vida > breve.vida and torrente.intervalo > breve.intervalo
	var iniciales := Efectos.GotaSangre.activas
	await esperar(11)
	var emite := Efectos.GotaSangre.activas > iniciales
	z.recibir_disparo(1000.0, "LeftUpperArm", Vector3.RIGHT, z.rig.P.LeftUpperArm.global_position)
	z.separar_extremidad("LeftUpperArm", Vector3.LEFT)
	z.separar_extremidad("LeftUpperArm", Vector3.LEFT)
	await esperar(7)
	var rd := z._ragdoll
	var rama: bool = rd.get_node_or_null("J_LeftShoulder") == null and rd.has_node("J_LeftElbow")
	var anclada := marca.position.is_equal_approx(local) and marca.get_parent() == pecho.get_node("Heridas")
	var piezas := get_nodes_in_group("fragmentos_gore")
	var fragmentos := piezas.size() == 4 and piezas.all(func(n): return n is RigidBody3D and n.linear_velocity.length() > 0.1)
	var cuello := await probar_cuello(mundo)
	var suelo := await probar_flujo(mundo)
	var sin_placas := await probar_sin_placas(mundo)
	var ok := carga and perfiles and emite and rama and anclada and fragmentos and cuello and suelo and sin_placas
	print("HERIDAS_ZOMBI perfiles=", perfiles, " emite=", emite, " rama=", rama,
		" anclada=", anclada, " fragmentos=", fragmentos, " cuello=", cuello,
		" reguero=", suelo, " sin_placas=", sin_placas, " fallos=", int(not ok))
	mundo.queue_free()
	await process_frame
	quit(int(not ok))


func probar_cuello(mundo: Node3D) -> bool:
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.position = Vector3(18, 8, 0)
	mundo.add_child(z)
	z.set_physics_process(false)
	z.set_process(false)
	var j := preload("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = Vector3(18, 8, 6)
	mundo.add_child(j)
	j.set_physics_process(false)
	j.set_process(false)
	j.get_node("Animador").set_process(false)
	var cabeza: Node3D = z.rig.P.Head
	var arma := j.arsenal
	arma._equipar("Pistola")
	arma.modelo_mano.visible = true
	arma.draw_until = -100.0
	arma.last_shot = -100.0
	j.aiming = true
	j.en_suelo = true
	var blanco := cabeza.to_global(Vector3(0, 0.08, 0))
	j.camara.global_position = blanco + Vector3.BACK * 5.0
	j.camara.look_at(blanco)
	var boca := arma.modelo_mano.get_node("Muzzle") as Node3D
	boca.global_transform = j.camara.global_transform
	await esperar(3)
	arma.shoot()
	await esperar(4)
	var rd := z._ragdoll
	if z.vivo() or rd == null:
		return false
	var impacto_alto := cabeza.to_global(Vector3(0.0, 0.20, -0.40))
	z.trauma_cortante("Head", 160.0, Vector3.FORWARD, impacto_alto)
	for i in 4:
		z.trauma_cortante("Head", 9.5, Vector3.FORWARD, cabeza.to_global(Vector3(0, -0.40, -0.28)))
	await esperar(2)
	var conserva := rd.has_node("J_Neck")
	z.trauma_cortante("Head", 120.0, Vector3.FORWARD, cabeza.to_global(Vector3(0, -0.40, -0.28)))
	await esperar(4)
	var seccion: Node = cabeza.get_node_or_null("Heridas/Seccion")
	var separa := not rd.has_node("J_Neck") and seccion != null and seccion.get_child(0) is MeshInstance3D
	print("CUELLO disparo_comun=", conserva, " impacto_fuerte_local=", separa)
	return conserva and separa


func probar_flujo(mundo: Node3D) -> bool:
	var rampa := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(6, 0.3, 6)
	col.shape = caja
	rampa.add_child(col)
	rampa.position = Vector3(35, 2, 0)
	rampa.rotation.z = 0.35
	mundo.add_child(rampa)
	await esperar(2)
	var cima := rampa.to_global(Vector3(0, 0.15, 0))
	Efectos._crear_gota(mundo, cima + Vector3.UP * 0.60, Vector3.DOWN * 2.5, 0.14, null)
	var reguero: Efectos.RegueroSangre
	for i in 36:
		await esperar(1)
		for rastro in get_nodes_in_group(Efectos.RegueroSangre.GRUPO):
			if rastro.suelo == rampa:
				reguero = rastro
				break
		if reguero != null:
			break
	if reguero == null:
		return false
	await esperar(ceili(Engine.physics_ticks_per_second * 0.54))
	var final_local := rampa.to_local(reguero.punta)
	var avanza := final_local.x < -0.30 and absf(final_local.y - 0.15) < 0.015
	var cinta := reguero.puntos.size() >= 3 and reguero.mesh.get_surface_count() == 1
	await esperar(ceili(Engine.physics_ticks_per_second * 0.75))
	var termina := not reguero.is_physics_processing() and rampa.get_child_count() > 2
	print("SANGRE_SUELO avanza=", avanza, " cinta=", cinta, " charco=", termina, " distancia=", final_local.x)
	return avanza and cinta and termina


func probar_sin_placas(mundo: Node3D) -> bool:
	var parte := RigidBody3D.new()
	parte.collision_layer = Ragdoll.CAPA
	parte.collision_mask = 0
	parte.freeze = true
	var col := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(1, 0.5, 1)
	col.shape = caja
	parte.add_child(col)
	parte.position = Vector3(60, 1, 0)
	mundo.add_child(parte)
	var piso := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = caja
	piso.add_child(forma)
	piso.position = Vector3(60, 0, 0)
	mundo.add_child(piso)
	await esperar(2)
	var gota := Efectos.GotaSangre.new()
	gota.velocidad = Vector3.DOWN * 5.0
	gota.diametro = 0.13
	mundo.add_child(gota)
	gota.global_position = parte.global_position + Vector3.UP
	await esperar(28)
	return parte.get_child_count() == 1 and piso.get_child_count() == 2


func probar_rafaga(mundo: Node3D) -> bool:
	var origen := Vector3(0, 20, 0)
	var inicio := Efectos.GotaSangre.activas
	Efectos.blood_at(mundo, origen, Vector3.UP)
	var primer_lote := Efectos.GotaSangre.activas - inicio
	for i in 12:
		Efectos.blood_at(mundo, origen, Vector3.UP)
	var antes := Efectos.GotaSangre.activas
	var nuevo := origen + Vector3.RIGHT * 5.0
	Efectos.blood_at(mundo, nuevo, Vector3.UP)
	var abanicos := get_nodes_in_group(Efectos.Abanico.GRUPO)
	var visible := abanicos.size() == Efectos.Abanico.MAXIMOS and abanicos.any(func(n): return n.global_position == nuevo)
	var ultimo_lote := Efectos.GotaSangre.activas - antes
	var compartida := Efectos._mat_cache["salpicadura"] as ArrayMesh
	var grupos := 0
	for hijo in mundo.get_children():
		if hijo is Efectos.GotaSangre and hijo.mesh == compartida:
			grupos += 1
	print("RAFAGA primer_lote=", primer_lote, " ultimo_lote=", ultimo_lote, " grupos=", grupos)
	return visible and primer_lote > ultimo_lote and ultimo_lote > 0 and grupos > 1 and compartida.get_surface_count() == 1 \
		and Efectos.GotaSangre.activas <= Efectos.GotaSangre.MAXIMAS


func probar_chorros(mundo: Node3D) -> bool:
	var semillas := {}
	for nube in get_nodes_in_group(Efectos.Abanico.GRUPO):
		semillas[nube.semilla] = true
		if nube.multimesh.instance_count != 640:
			return false
	var parte := Node3D.new()
	mundo.add_child(parte)
	Efectos.chorro(parte, Vector3.ZERO, Vector3.UP, 1.0, 0.25, 0.1)
	var emisor := parte.get_node("ChorroSangre") as Efectos.ChorroSangre
	var perfil := Vector3(emisor.torsion, emisor.apertura, emisor.presion)
	await esperar(3)
	if emisor.fase <= 0.0:
		return false
	Efectos.chorro(parte, Vector3.ZERO, Vector3.UP, 1.0, 0.25, 0.1)
	var reinicio := parte.get_node("ChorroSangre") == emisor and emisor.fase == 0.0 \
		and perfil != Vector3(emisor.torsion, emisor.apertura, emisor.presion)
	var cam := Camera3D.new()
	mundo.add_child(cam)
	cam.make_current()
	for distancia in [30, 50, 70]:
		Efectos._abanico(mundo, Vector3.FORWARD * distancia, Vector3.UP, 1.0, 1.0, 1.0)
	var medianas := 0
	var lejanas := 0
	for nube in get_nodes_in_group(Efectos.Abanico.GRUPO):
		if nube.global_position.z == -70:
			return false
		medianas += int(nube.multimesh.instance_count == 320)
		lejanas += int(nube.multimesh.instance_count == 128)
	await create_timer(0.65).timeout
	var limpio := get_node_count_in_group(Efectos.Abanico.GRUPO) == 0 and not parte.has_node("ChorroSangre")
	print("CHORROS semillas=", semillas.size(), " reinicio=", reinicio, " niveles=", medianas, "/", lejanas, " limpio=", limpio)
	return semillas.size() == Efectos.Abanico.MAXIMOS and reinicio and medianas == 1 and lejanas == 1 and limpio
