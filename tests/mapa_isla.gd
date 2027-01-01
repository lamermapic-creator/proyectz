extends SceneTree
## Validación de los recursos horneados. Ejecutar con Godot --headless -s tests/mapa_isla.gd.
var errores := 0

func _initialize():
	probar.call_deferred()

func comprobar(ok: bool, caso: String):
	if not ok:
		errores += 1
		push_error(caso)

func probar():
	var isla: Node3D = load("res://escenas/mundo/isla_principal.tscn").instantiate()
	root.add_child(isla)
	current_scene = isla
	await physics_frame
	var terreno: Terrain3D = isla.get_node("Terrain3D")
	var material := terreno.material
	comprobar(material.projection_enabled and material.dual_scaling_enabled and material.macro_variation_enabled, "Proyección y variación de Terrain3D")
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://recursos/terrain_data/isla_meta.json"))
	var vegetacion := isla.get_node("VegetacionMundo")
	var mascara: Image = vegetacion.MASCARA.get_image()
	var fisica := isla.get_world_3d().direct_space_state
	for torre in meta.torres:
		var pie := Vector3(torre[0],torre[1],torre[2])
		var libre := true
		for x in range(-6,7):
			for z in range(-6,7):
				var p := pie+Vector3(x,0,z)
				if mascara.get_pixel(int(p.x)+1024,int(p.z)+1024).r>.2 or terreno.data.get_height(p)>pie.y+.01:
					libre = false
		comprobar(libre,"Base fuera de vías en "+str(pie))
		var q := PhysicsRayQueryParameters3D.create(pie+Vector3.UP*2,pie-Vector3.UP*2,1)
		var hit := fisica.intersect_ray(q)
		comprobar(not hit.is_empty() and absf(hit.position.y-pie.y)<.05,"Apoyo de torre "+str(pie))
	var arquitectura := isla.get_node("Arquitectura")
	comprobar(arquitectura.get_child_count()==arquitectura.PLANO.data.size(),"Plano de módulos")
	for clave in arquitectura.FUENTES:
		var malla: Mesh = arquitectura.malla(clave)
		var caja := malla.get_aabb()
		comprobar(caja.size.is_equal_approx(Vector3.ONE) and absf(caja.position.y)<.001,"Anclaje "+clave)
		comprobar(malla.surface_get_format(0)&Mesh.ARRAY_FORMAT_COLOR != 0,"Color de vértice "+clave)
	for modulo in arquitectura.get_children():
		if modulo.get_child_count()<2:
			continue
		var visual: MeshInstance3D = modulo.get_child(0)
		var cuerpo: StaticBody3D = modulo.get_child(1)
		var forma: ConcavePolygonShape3D = cuerpo.get_child(0).shape
		var caras: PackedVector3Array = visual.transform*visual.mesh.get_faces()
		comprobar(cuerpo.collision_layer==1 and cuerpo.transform==Transform3D.IDENTITY and caras==forma.get_faces(),"Colisión del módulo "+str(modulo.name))
		var pie: Vector3 = modulo.global_position
		var consulta := PhysicsRayQueryParameters3D.create(pie+Vector3.UP*.4,pie-Vector3.UP*.26,1,[cuerpo.get_rid()])
		var apoyo := fisica.intersect_ray(consulta)
		# Terrain3D limita la colisión al entorno del jugador. Consultar su altura fuera de esa zona.
		var base := terreno.data.get_height(pie)
		comprobar(not apoyo.is_empty() or base>=pie.y-.22,"Falta apoyo en "+str(modulo.name)+" "+str(pie)+" suelo "+str(base))

	for nombre in ["viento","oleaje","bombeo"]:
		var audio: AudioStreamOggVorbis = load("res://sonidos/mundo/"+nombre+".ogg")
		comprobar(audio.loop and audio.get_length()>3., "Bucle "+nombre)
	var props := isla.get_node("PobladorProps")
	comprobar(props.autos.size()>0,"Se conservan vehículos")
	for i in props.reservas.size():
		for j in i:
			comprobar(not props.reservas[i].intersects(props.reservas[j]),"Objetos urbanos superpuestos")
	var datos = load("res://recursos/vegetacion_isla.res")
	for i in datos.puntos.size():
		if datos.tipos[i]<3:
			var p: Vector3 = datos.puntos[i]
			comprobar(vegetacion.libre(mascara,int(p.x)+1024,int(p.z)+1024,8,props.autos),"Margen de árbol "+str(p))
	for nombre in ["teja_pizarra","chapa_oxidada","lodo_pantano","hormigon_humedo","ladrillo_viejo","pasto_musgo","barro_costa","roca_acantilado","tierra_asfalto_roto"]:
		for sufijo in ["albedo_height","normal_roughness"]:
			var ruta := "res://texturas/mundo/pbr/%s_%s.png" % [nombre,sufijo]
			var imagen := Image.new()
			comprobar(imagen.load_png_from_buffer(FileAccess.get_file_as_bytes(ruta))==OK,ruta)
			var continua := true
			for i in 1024:
				if imagen.get_pixel(i,0)!=imagen.get_pixel(i,1023) or imagen.get_pixel(0,i)!=imagen.get_pixel(1023,i):
					continua = false
			comprobar(continua,"Bordes "+ruta)
	print("MAPA_ISLA torres=",meta.torres.size()," autos=",props.autos.size()," errores=",errores)
	quit(int(errores>0))
