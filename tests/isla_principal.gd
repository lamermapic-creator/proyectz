extends SceneTree
const ISLA := preload("res://escenas/mundo/isla_principal.tscn")
var errores := 0

func _initialize():
	probar.call_deferred()

func comprobar(ok: bool, caso: String):
	if not ok:
		errores += 1
		push_error(caso)

func probar():
	var isla: Node3D = ISLA.instantiate()
	root.add_child(isla)
	current_scene = isla
	for i in 90:
		await physics_frame
	var terreno: Terrain3D = isla.get_node("Terrain3D")
	comprobar(terreno.data.get_region_count() == 64 and not isla.has_node("Respaldo"), "Regiones y respaldo")
	comprobar(terreno.collision_layer == 1, "Capa Terrain3D")
	var bloques := isla.get_node("BlockoutMundo")
	comprobar(bloques.get_child_count() == 9 and bloques.has_node("AsfaltoBarrio") and bloques.has_node("patios") and isla.has_node("Distrito"), "Conjuntos y distrito modular")
	for bloque in bloques.get_children():
		if bloque.name == "AsfaltoBarrio":
			continue
		var solidos := bloque.find_children("*","StaticBody3D",true,false)
		comprobar(bloque.position == Vector3.ZERO and not solidos.is_empty(), bloque.name)
		for cuerpo in solidos:
			comprobar(cuerpo.collision_layer == 1, "Capa de " + bloque.name)
	var espacio := isla.get_world_3d().direct_space_state
	for pie in [Vector3(-607,6.5,634),Vector3(-601,6.5,635)]:
		var q := PhysicsRayQueryParameters3D.create(pie,pie-Vector3.UP*3.5,1)
		var hit := espacio.intersect_ray(q)
		comprobar(not hit.is_empty() and absf(hit.position.y-6)<0.05,"Apoyo al inicio")
	for actor in [isla.get_node("Jugador"),isla.get_node("Moto")]:
		print(actor.name, actor.position)
		comprobar(actor.position.y>6 and actor.position.y<11, "Apoyo de "+actor.name)
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://recursos/terrain_data/isla_meta.json"))
	for puente in meta.puentes:
		await recorrer(isla, puente)
		for x in range(int(puente[0])-3,int(puente[1])+4):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x,7,puente[2]),Vector3(x,5,puente[2]),1)
			var hit := espacio.intersect_ray(q)
			comprobar(not hit.is_empty() and absf(hit.position.y-6)<0.04,"Tablero en %d" % x)
	for p in meta.ruta:
		comprobar(absf(terreno.data.get_height(Vector3(p[0],0,p[1]))-p[2])<0.6,"Cota de carretera")
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_F7
	tecla.pressed = true
	isla._input(tecla)
	comprobar(isla.get_node("Inspeccion").current,"Vista aérea")
	isla._input(tecla)
	comprobar(isla.get_node("Jugador/Camara").current,"Volver al jugador")
	print("ISLA fallos=",errores)
	quit(int(errores>0))

func recorrer(isla: Node3D, tramo: Array) -> void:
	var moto := Moto.new()
	moto.position = Vector3(tramo[0]-8,6.02,tramo[2])
	moto.rotation.y = -PI * 0.5
	isla.add_child(moto)
	moto.piloto = isla.get_node("Jugador")
	moto.aparcada = false
	moto.motor_on = true
	moto.vel_h = moto.adelante() * 28.0
	var desnivel := 0.0
	for i in 650:
		await physics_frame
		moto.paso(1.0 / 60.0, {"gas": 1.0})
		desnivel = maxf(desnivel, absf(moto.position.y - 6))
		if moto.caida or moto.position.x >= tramo[1]+4:
			break
	print("Cruce ",tramo[2]," final ",moto.position," desnivel ",desnivel)
	comprobar(not moto.caida and moto.position.x >= tramo[1]+4 and desnivel < 0.25, "Moto en puente")
	moto.queue_free()
