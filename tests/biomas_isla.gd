extends SceneTree

func _initialize():
	verificar.call_deferred()

func verificar():
	var isla: Node3D = load("res://escenas/mundo/isla_principal.tscn").instantiate()
	root.add_child(isla)
	current_scene = isla
	await physics_frame
	var t: Terrain3D = isla.get_node("Terrain3D")
	var v := isla.get_node("VegetacionMundo")
	var datos = load("res://recursos/vegetacion_isla.res")
	var mask: Image = v.MASCARA.get_image()
	var altura := Image.new()
	altura.load_exr_from_buffer(FileAccess.get_file_as_bytes("res://texturas/mundo/isla_heightmap.exr"))
	var errores := 0
	var mapa := t.data
	var diferentes := 0
	for r in mapa.get_regions_active():
		var h: Image = r.get_height_map()
		var esperado := altura.get_region(Rect2i(r.location*256+Vector2i(1024,1024),Vector2i(256,256)))
		esperado.convert(Image.FORMAT_RF)
		if h.get_data()!=esperado.get_data():
			diferentes += 1
	errores += diferentes
	print("Regiones con diferencias de altura ",diferentes)
	for i in datos.puntos.size():
		var p: Vector3 = datos.puntos[i]
		var m := mask.get_pixel(int(p.x)+1024,int(p.z)+1024)
		if mapa.get_normal(p).y < .72 or m.r>0.2 or m.g>0.2 or p.y<1.2 or absf(mapa.get_height(p)-p.y)>0.0001:
			errores += 1
	var vistos := {}
	for i in range(9, v.MODELOS.size()):
		var modelo: Node = v.MODELOS[i].instantiate()
		var piezas := modelo.find_children("*","MeshInstance3D",true,false)
		if piezas.size()!=1:
			errores += 1
			modelo.free()
			continue
		var mesh: Mesh = piezas[0].mesh
		if absf(mesh.get_aabb().position.y)>.001 or mesh.get_faces().size()>45000:
			errores += 1
		for j in mesh.get_surface_count():
			var material := mesh.surface_get_material(j) as StandardMaterial3D
			if not material or not material.albedo_texture:
				errores += 1
				continue
			var hoja := j==1 or i in [16,17]
			if hoja:
				if material.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or material.cull_mode!=BaseMaterial3D.CULL_DISABLED:
					errores += 1
			elif material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
				errores += 1
		modelo.free()
	var altos := 0
	var col := 0
	for s in v.get_children():
		for hijo in s.get_children():
			if hijo is StaticBody3D:
				if hijo.collision_layer!=1:
					errores+=1
				col += hijo.get_child_count()
				for forma in hijo.get_children():
					if not forma is CollisionShape3D or not forma.shape is CylinderShape3D:
						errores += 1
			elif hijo is MultiMeshInstance3D:
				var malla: Mesh = hijo.multimesh.mesh
				var nombre := malla.resource_name
				vistos[nombre] = true
				if nombre.begins_with("ribera_"):
					if malla.get_surface_count()!=2 or not malla.surface_get_material(1) is ShaderMaterial or malla.surface_get_material(0) is ShaderMaterial:
						errores += 1
				if hijo.visibility_range_end<=0:
					errores += 1
				if nombre in ["pino_alto_a","pino_alto_b","ribera_alto","ribera_inclinado","arbol_muerto_ribera"]:
					altos += hijo.multimesh.instance_count
	for nombre in ["ribera_alto","ribera_medio","ribera_inclinado","ribera_quebrado","arbol_muerto_ribera","canto_rio","roca_lavada"]:
		if not vistos.has(nombre):
			push_error("Falta especie "+nombre)
			errores += 1
	if col != altos or col == 0 or v.get_child_count()!=64:
		errores += 1
	for asset in t.assets.texture_list:
		for tex in [asset.albedo_texture,asset.normal_texture]:
			if tex.get_size()!=Vector2(1024,1024) or not tex.get_image().has_mipmaps():
				errores += 1
	if t.assets.texture_list.size()!=5 or not t.material.auto_shader_enabled:
		errores += 1
	if mapa.get_control_base_id(Vector3(-637,6,576))!=3 or mapa.get_control_base_id(Vector3(-371,-10,-323))!=2 or not mapa.get_control_auto(Vector3(-500,0,-500)):
		errores += 1
	for pieza in isla.get_node("BlockoutMundo").find_children("*","MeshInstance3D",true,false):
		for i in pieza.mesh.get_surface_count():
			if not pieza.get_surface_override_material(i) is ShaderMaterial:
				errores += 1
	var repetida = v.distribuir(t)
	if datos.puntos != repetida.puntos or datos.tipos != repetida.tipos:
		errores += 1
	print("Instancias ",datos.puntos.size()," cilindros ",col," fallos ",errores)
	quit(int(errores>0))
