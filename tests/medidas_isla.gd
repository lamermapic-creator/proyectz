extends SceneTree
## Medir sobre el plano del prólogo en reposo y con el piloto ya sentado.
func _initialize():
	medir.call_deferred()

func limites(nodo: Node3D, referencia: Transform3D) -> AABB:
	var caja := AABB()
	var inicio := true
	for m in nodo.find_children("*","MeshInstance3D",true,false):
		if not m.is_visible_in_tree() or not m.mesh:
			continue
		var matriz: Transform3D = referencia * m.global_transform
		for v in m.mesh.get_faces():
			var p: Vector3 = matriz * v
			if inicio:
				caja = AABB(p,Vector3.ZERO)
				inicio = false
			caja = caja.expand(p)
	return caja

func medir():
	change_scene_to_file("res://escenas/mundo/isla_principal.tscn")
	await scene_changed
	for i in 60:
		await physics_frame
	var j := current_scene.get_node("Jugador") as Jugador
	var moto := get_first_node_in_group(Moto.GRUPO) as Moto
	var pie := moto.global_position + moto.derecha()*2.5
	pie.y = 6
	j.teletransportar(pie,moto.rumbo)
	for i in 50:
		await physics_frame
	print("A pie ",limites(j.rig,Transform3D(Basis.IDENTITY,-pie)), " altura cámara ",j.camara.global_position.y-pie.y," cabeza ",j.rig.P.Head.global_position.y-pie.y)
	for col in j.get_children():
		if col is CollisionShape3D and not col.disabled:
			print(col.name, " ",col.shape.get_debug_mesh().get_aabb(), " centro ",col.global_position.y-pie.y)
	print("Radio ",j.forma_cuerpo.shape.radius)
	j.subir_moto(moto)
	for i in 125:
		await physics_frame
	if j.moto != moto:
		push_error("No se completó la montura")
		quit(1)
		return
	var inv := moto.global_transform.affine_inverse()
	print("Moto ",limites(moto,inv)," sentado ",limites(j.rig,inv))
	quit()
