extends SceneTree
## Comprueba marcas ancladas, emisión por zona y separación de ramas del ragdoll.

func _initialize() -> void:
	probar.call_deferred()


func esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


func probar() -> void:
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
	var ok := perfiles and emite and rama and anclada and fragmentos
	print("HERIDAS_ZOMBI perfiles=", perfiles, " emite=", emite, " rama=", rama,
		" anclada=", anclada, " fragmentos=", fragmentos, " fallos=", int(not ok))
	mundo.queue_free()
	await process_frame
	quit(int(not ok))
