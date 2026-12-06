extends SceneTree

func _initialize() -> void:
	probar.call_deferred()

func caja(mundo: Node3D, centro: Vector3, medida: Vector3) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var bloque := BoxShape3D.new()
	bloque.size = medida
	forma.shape = bloque
	cuerpo.add_child(forma)
	cuerpo.position = centro
	mundo.add_child(cuerpo)
	return cuerpo

func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	caja(mundo, Vector3(0, -0.25, 0), Vector3(80, 0.5, 80))
	caja(mundo, Vector3(0, 3.5, -3), Vector3(12, 7, 6))
	var j: Jugador = load("res://escenas/jugador.tscn").instantiate()
	mundo.add_child(j)
	for i in 4:
		await physics_frame
	var cornisa := {"edge": Vector3(0, 7, 0), "top": 7.0, "n": Vector3.BACK}
	j.global_position = Vector3(0, 4, 0.8)
	j.colgarse(cornisa)
	j.trepar_cornisa()
	var inicio := j.vaulting != null
	for i in 140:
		await physics_frame
	var arriba := j.global_position.z < -0.5 and j.global_position.y > 9.0 and j.colgado == null
	j.global_position = Vector3(0, 4, 0.8)
	j.colgarse(cornisa)
	j.trepar_cornisa()
	caja(mundo, Vector3(0, 6.4, 1.0), Vector3(3.0, 0.5, 1.0))
	var bloqueo := false
	var reagarrado := false
	for i in 68:
		await physics_frame
		if j._escalada_bloqueada_en_aire:
			bloqueo = true
		if bloqueo and j.colgado != null:
			reagarrado = true
	var fallos := int(not inicio) + int(not arriba) + int(not bloqueo) + int(reagarrado)
	print("CORNISA inicio=", inicio, " arriba=", arriba, " bloqueo=", bloqueo, " reenganche=", reagarrado, " fallos=", fallos)
	quit(fallos)
