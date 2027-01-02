extends SceneTree
## Godot --headless --fixed-fps 60 -s tests/densidad_isla.gd
var fallos := 0
var distrito
var terreno: Terrain3D
var mundo: PhysicsDirectSpaceState3D
var accesos := 0
var tramos := 0

func _initialize():
	probar.call_deferred()

func exigir(ok: bool, descripcion: String):
	if not ok:
		fallos += 1
		push_error(descripcion)

func barrido(desde: Vector3, hasta: Vector3, tam: Vector3, id: String) -> bool:
	var forma := BoxShape3D.new()
	forma.size = tam
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma
	q.collision_mask = 1
	q.transform.origin = desde
	q.motion = hasta-desde
	var paso := mundo.cast_motion(q)
	var libre := paso[0]>.998 and mundo.intersect_shape(q,1).is_empty()
	exigir(libre,"Obstáculo "+id+" "+str(desde)+" "+str(paso))
	return libre

func comprobar_muebles(ed: Dictionary):
	var plano: Dictionary = distrito.MAPA.data
	for planta in ed.grupo.get_children():
		var ocupados: Array[AABB] = []
		for obj in planta.get_children():
			if not obj is CollisionShape3D or obj.position.y-obj.shape.size.y*.5<.01:
				continue
			var tam: Vector3 = obj.shape.size
			var caja := AABB(obj.position-tam*.5,tam)
			var mitad: float = plano.paso*.5
			exigir(caja.position.x>=mitad or caja.end.x<=-mitad,"Pasillo "+ed.id)
			exigir(absf(caja.position.y-.026)<.026,"Apoyo de mueble "+ed.id)
			exigir(absf(obj.position.x)+tam.x*.5<ed.medidas.w*.5-plano.muro+.01,"Muro X "+ed.id)
			exigir(absf(obj.position.z)+tam.z*.5<ed.medidas.d*.5-plano.muro+.01,"Muro Z "+ed.id)
			for otra in ocupados:
				exigir(not otra.intersects(caja),"Muebles cruzados "+ed.id+" "+str(caja)+" "+str(otra))
			ocupados.append(caja)

func comprobar_vehiculos(props):
	for x in [-717,-707,-697]:
		exigir(props.autos.has(Vector2(x,25)),"Aparcamiento "+str(x))
	var modelos := {}
	for auto in props.get_children():
		if not auto.name.begins_with("Resto_"):
			continue
		modelos[auto.scene_file_path] = true
		var cuerpos: Array = auto.find_children("*","StaticBody3D",true,false)
		exigir(cuerpos.size()==1 and cuerpos[0].collision_layer==1,"Colisión "+auto.name)
		var texturas := 0
		for nodo in auto.find_children("*","MeshInstance3D",true,false):
			for i in nodo.mesh.get_surface_count():
				var mat: StandardMaterial3D = nodo.get_active_material(i)
				if mat.albedo_texture:
					texturas += 1
					exigir(mat.albedo_texture.get_width()<=1024,"Resolución de "+auto.name)
		exigir(texturas>0,"Texturas de "+auto.name)
	exigir(modelos.size()==4,"Modelos de carro")

func comprobar(d: Dictionary):
	var m: Dictionary = d.medidas
	var p: Vector3 = d.base
	var datos: Dictionary = distrito.MAPA.data
	var puerta: Vector3 = p+Vector3.BACK*m.d*.5
	var suelo := terreno.data.get_height(puerta)
	exigir(absf(p.y-suelo)<.65,"Desnivel "+d.id+" "+str(p.y-suelo))
	var pie := p+Vector3.UP*3.34
	var ancho := 2.54 if m.luz>8. else 1.70
	var libre := barrido(pie+Vector3.BACK*(m.d*.5+3.),pie+Vector3.FORWARD*(m.d*.5-2.),Vector3(ancho,5.56,1.),d.id)
	var fin: float = datos.recorrido*.5
	var tramo: float = datos.tramo
	for k in int(m.plantas)-1+int(m.get("azotea",false)):
		var x: float = -m.w*.5+datos.muro+tramo*.5
		var a := p+Vector3(x,3.32+k*m.alto,fin)
		var b := a+Vector3(0,m.alto*.5,-2*fin)
		var c := b+Vector3(tramo,0,0)
		var e := c+Vector3(0,m.alto*.5,2*fin)
		for par in [[a,b],[b+Vector3.FORWARD*2,c+Vector3.FORWARD*2],[c,e]]:
			libre = barrido(par[0],par[1],Vector3(1.7,5.55,.84),d.id) and libre
		for segmento in [[a,b],[c,e]]:
			tramos += 1
			for j in range(1,10):
				var centro: Vector3 = segmento[0].lerp(segmento[1],j*.1)-Vector3.UP*3.32
				var ray := PhysicsRayQueryParameters3D.create(centro+Vector3.UP*.43,centro-Vector3.UP*.43,1)
				var hit := mundo.intersect_ray(ray)
				var ok := not hit.is_empty() and absf(hit.position.y-centro.y)<.05
				exigir(ok,"Rampa "+d.id+" "+str(centro))
				libre = libre and ok
	if libre:
		accesos += 1

func medir(nombre: String):
	var niveles := [0,0,0]
	var interiores := 0
	for ed in distrito.edificios:
		niveles[ed.nivel] += 1
		if ed.grupo:
			interiores += ed.grupo.find_children("*","MeshInstance3D",true,false).size()
	print(nombre," niveles 0/1/2 ",niveles," mallas interiores ",interiores," nodos ",get_node_count()," objetos ",Performance.get_monitor(Performance.OBJECT_COUNT)," MiB ",OS.get_static_memory_usage()/1048576.)

func probar():
	var isla: Node3D = load("res://escenas/mundo/isla_principal.tscn").instantiate()
	root.add_child(isla)
	current_scene = isla
	terreno = isla.get_node("Terrain3D")
	distrito = isla.get_node("Distrito")
	distrito.set_process(false)
	mundo = isla.get_world_3d().direct_space_state
	await physics_frame
	print("Terrain3D ",terreno.vertex_spacing," ",terreno.region_size," ",terreno.data.get_region_count()," límite ",terreno.data.REGION_MAP_SIZE)
	var claves := {}
	var temas := {}
	var estados := {}
	var formas := {}
	var plantas := 0
	var copia = distrito.Generador.new()
	for ed in distrito.edificios:
		var barrio := "fabrica" if ed.tipo=="tienda" and ed.base.x<-400 else "otro"
		var duplicado: Dictionary = copia.asignar(ed.tipo,ed.base,barrio,ed.medidas)
		exigir(duplicado.clave==ed.clave,"Inestable "+ed.id)
		var clave := str([ed.plano,ed.tema,ed.estado,ed.paleta])
		exigir(not claves.has(clave),"Clon "+ed.id)
		claves[clave] = true
		temas[ed.tema] = true
		estados[ed.estado] = true
		formas[ed.tipo] = true
		plantas += int(ed.medidas.plantas)
		for otro in distrito.edificios:
			if otro.id==ed.id:
				break
			var delta: Vector3 = (otro.base-ed.base).abs()
			var x := maxf(0.,delta.x-(otro.medidas.w+ed.medidas.w)*.5)
			var z := maxf(0.,delta.z-(otro.medidas.d+ed.medidas.d)*.5)
			exigir(Vector2(x,z).length()>=2/.31,ed.id+" cerca de "+otro.id)
	exigir(temas.size()>=14 and estados.size()==6 and formas.size()>=20,"Cobertura de catálogo")
	print("Únicos ",claves.size()," plantas ",plantas," temas ",temas.size()," estados ",estados.size())
	var vistos := {}
	for foco in [Vector3(-607,6,606),Vector3(505,6,171),Vector3(-564,6,6),Vector3(-97,5,310),Vector3(550,9,-420),Vector3(-150,180,-630),Vector3(3000,0,3000)]:
		distrito.actualizar(foco,500)
		await physics_frame
		await physics_frame
		medir(str(foco))
		for ed in distrito.edificios:
			exigir((ed.nivel==0)==(ed.grupo==null),"Descarga "+ed.id)
			if ed.nivel!=2 or vistos.has(ed.id):
				continue
			comprobar(ed)
			comprobar_muebles(ed)
			vistos[ed.id] = true
	exigir(vistos.size()==claves.size(),"Faltan parcelas "+str(vistos.size()))
	comprobar_vehiculos(isla.get_node("PobladorProps"))
	await subir()
	print("DENSIDAD accesos ",accesos," tramos ",tramos," errores ",fallos)
	quit(int(fallos>0))

# Maniobra real con Jolt por los dos tramos y giros del banco, hasta la azotea.
func subir():
	var m: Dictionary = distrito.MAPA.data
	var banco: Dictionary
	for ed in distrito.edificios:
		if ed.tipo=="banco":
			banco = ed
			break
	distrito.actualizar(banco.base,500)
	var actor := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = .85
	capsula.height = 5.55
	col.shape = capsula
	col.position.y = capsula.height*.5
	actor.add_child(col)
	actor.floor_snap_length = .45
	current_scene.add_child(actor)
	var frente: float = m.recorrido*.5+2.
	var ancho: float = m.tramo
	var pie: Vector3 = banco.base+Vector3(-banco.medidas.w*.5+m.muro+ancho*.5,.05,frente)
	actor.position = pie
	await physics_frame
	for k in int(banco.medidas.plantas):
		for destino in [Vector3(0,0,-frente*2),Vector3(ancho,0,-frente*2),Vector3(ancho,0,0),Vector3.ZERO]:
			for j in 180:
				var dif: Vector3 = pie+destino-actor.position
				dif.y = 0.
				if dif.length()<.12:
					break
				actor.velocity = dif.limit_length(.18)*60.-Vector3.UP*.62
				actor.move_and_slide()
				await physics_frame
		var meta: float = pie.y+(k+1)*banco.medidas.alto
		exigir(absf(actor.position.y-meta)<.16,"Subida "+str(actor.position)+" meta "+str(meta))
		print("Descanso ",k+1," ",actor.position)
	actor.free()
