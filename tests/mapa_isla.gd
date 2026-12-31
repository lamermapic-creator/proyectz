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
	var props := isla.get_node("PobladorProps")
	comprobar(props.autos.size()>0,"Se conservan vehículos")
	for i in props.reservas.size():
		for j in i:
			comprobar(not props.reservas[i].intersects(props.reservas[j]),"Objetos urbanos superpuestos")
	var datos = load("res://recursos/vegetacion_isla.res")
	for i in datos.puntos.size():
		if datos.tipos[i]<3:
			var p: Vector3 = datos.puntos[i]
			comprobar(vegetacion.libre(mascara,int(p.x)+1024,int(p.z)+1024,5,props.autos),"Margen de árbol "+str(p))
	for nombre in ["pasto_musgo","barro_costa","roca_acantilado","tierra_asfalto_roto"]:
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
