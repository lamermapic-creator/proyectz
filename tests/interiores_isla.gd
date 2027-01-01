extends SceneTree
var errores := 0

func _initialize():
	probar.call_deferred()

func validar(ok: bool, nombre: String):
	if not ok:
		errores += 1
		push_error(nombre)

func probar():
	var isla: Node3D = load("res://escenas/mundo/isla_principal.tscn").instantiate()
	root.add_child(isla)
	current_scene = isla
	for i in 15:
		await physics_frame
	var mundo := isla.get_world_3d().direct_space_state
	var edificios := isla.get_node("Interiores")
	validar(edificios.get_child_count()==8,"Siete casas y taller")
	for edificio in edificios.get_children():
		var taller: bool = edificio.name=="TallerElena"
		# Medir los vanos reales de los GLB importados, incluidas sus colisiones -col.
		var escala: Dictionary = preload("res://recursos/escala_isla.json").data
		var luz: Array = escala.porton if taller else escala.puerta
		var base: Vector3 = edificio.position+Vector3(0,.60 if taller else .12,12.2 if taller else 9.18)
		for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP]:
			var inicio := base+Vector3.UP*2
			var rayo := PhysicsRayQueryParameters3D.create(inicio,inicio+dir*12.,1)
			var marco := mundo.intersect_ray(rayo)
			var esperado: float = luz[1]-2 if dir==Vector3.UP else luz[0]*.5
			validar(not marco.is_empty() and absf(inicio.distance_to(marco.position)-esperado)<.025,"Luz "+edificio.name+str(dir))
		var cristales := 0
		for pieza in edificio.find_children("*","MeshInstance3D",true,false):
			for i in pieza.mesh.get_surface_count():
				if pieza.mesh.surface_get_material(i).resource_name!="VidrioOscuro":
					continue
				var vidrio: ShaderMaterial = pieza.get_surface_override_material(i)
				validar(vidrio.get_shader_parameter("tipo")==4,"Acabado de vidrio")
				var vertices: PackedVector3Array = pieza.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				var limites := AABB(vertices[0],Vector3.ZERO)
				for vertice in vertices:
					limites = limites.expand(vertice)
				var local: AABB = edificio.global_transform.affine_inverse()*pieza.global_transform*limites
				validar(absf(local.end.y+edificio.position.y-base.y-luz[1])<.01,"Dintel de "+edificio.name)
				validar(absf(local.position.y+edificio.position.y-base.y-escala.antepecho)<.01,"Antepecho de "+edificio.name)
				cristales += 1
		validar(cristales>0,"Ventanas en "+edificio.name)
		var q := PhysicsShapeQueryParameters3D.new()
		var caja := BoxShape3D.new()
		caja.size = Vector3(2.5 if taller else 1.65,5.6,1.2)
		q.shape = caja
		q.collision_mask = 1
		q.transform.origin = edificio.position+Vector3(0,3.65 if taller else 3.18,20 if taller else 16)
		q.motion = Vector3.FORWARD*(26 if taller else 21)
		var paso := mundo.cast_motion(q)
		validar(paso[0]>=.999,"Paso hasta el fondo de "+edificio.name+" "+str(paso))
		var suelo: Vector3 = edificio.position+Vector3.UP*2
		var impacto := mundo.intersect_ray(PhysicsRayQueryParameters3D.create(suelo,suelo-Vector3.UP*3,1))
		validar(not impacto.is_empty() and edificio.is_ancestor_of(impacto.collider),"Suelo interior "+edificio.name)
		var pared := mundo.intersect_ray(PhysicsRayQueryParameters3D.create(suelo+Vector3.UP*3, suelo+Vector3.UP*3+Vector3.RIGHT*(24 if taller else 13),1))
		validar(not pared.is_empty() and edificio.is_ancestor_of(pared.collider),"Pared "+edificio.name)
	# Mantener W desde el punto de aparición y atravesar ambas puertas.
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_W
	tecla.physical_keycode = KEY_W
	tecla.pressed = true
	Input.parse_input_event(tecla)
	var jugador := isla.get_node("Jugador") as CharacterBody3D
	for i in 480:
		await physics_frame
		if jugador.position.z < 604:
			break
	tecla.pressed = false
	Input.parse_input_event(tecla)
	print("Entrada a pie ",jugador.position)
	validar(jugador.position.z<604 and jugador.position.y>9,"Caminar por la casa del prólogo")
	var vegetacion := isla.get_node("VegetacionMundo")
	var matas := 0
	for obj in vegetacion.find_children("*","MultiMeshInstance3D",true,false):
		if obj.multimesh.mesh.resource_name=="mata_pasto":
			matas += obj.multimesh.instance_count
			validar(obj.visibility_range_end==90 and obj.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF,"Desvanecimiento de pasto")
	validar(matas>0,"Pasto generado en el barrio")
	var moto := Moto.new()
	moto.position=Vector3(-564,6.02,31)
	isla.add_child(moto)
	moto.piloto=isla.get_node("Jugador")
	moto.aparcada=false
	moto.motor_on=true
	moto.vel_h=moto.adelante()*8.
	for i in 190:
		await physics_frame
		moto.paso(1./60.,{"gas":.33})
		if moto.position.z<=9.:
			break
	print("Portón ",moto.position)
	validar(moto.position.z<=9. and not moto.caida,"Entrada en moto")
	var evento := InputEventKey.new()
	evento.keycode=KEY_F7
	evento.pressed=true
	isla._input(evento)
	var cam: Camera3D = isla.get_node("Inspeccion")
	var original := cam.environment
	var efecto := isla.get_node("VisionSubacuatica")
	cam.position=Vector3(210,-1,45)
	await process_frame
	await process_frame
	validar(efecto.visible and cam.environment!=original,"Inmersión")
	cam.position.y=1.
	await process_frame
	await process_frame
	validar(not efecto.visible and cam.environment==original,"Restaurar cámara")
	print("INTERIORES_ISLA errores=",errores)
	quit(int(errores>0))
