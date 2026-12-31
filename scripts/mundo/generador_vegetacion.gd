@tool
extends Node3D
const Datos := preload("res://scripts/mundo/distribucion.gd")
const RUTA := "res://recursos/vegetacion_isla.res"
const MASCARA := preload("res://texturas/mundo/mapa_mascaras.png")
const MODELOS := [
	preload("res://modelos/mundo/vegetacion/pino_alto_a.glb"),
	preload("res://modelos/mundo/vegetacion/pino_alto_b.glb"),
	preload("res://modelos/mundo/vegetacion/arbol_muerto_a.glb"),
	preload("res://modelos/mundo/vegetacion/maleza_densa.glb"),
	preload("res://modelos/mundo/vegetacion/roca_costa.glb"),
	preload("res://modelos/mundo/vegetacion/roca_montana.glb"),
	preload("res://modelos/mundo/vegetacion/pino_torcido.glb"),
	preload("res://modelos/mundo/vegetacion/arbol_muerto_b.glb"),
	preload("res://modelos/mundo/vegetacion/mata_pasto.glb"),
]
const DISTANCIA := [270.,270.,255.,90.,350.,350.,270.,255.]
const TEX := "res://texturas/mundo/vegetacion/"
var hierba: Mesh
var maleza: Mesh
var helechos := {}
var celdas := {}
var mascaras: Image
var pendientes: Array[Vector2i] = []
var centro := Vector2i.MAX

func follaje(textura: Texture2D, pino := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/follaje_viento.gdshader")
	m.set_shader_parameter("hojas",textura)
	m.set_shader_parameter("agujas",pino)
	m.set_shader_parameter("relieve",preload(TEX+"ramas_pino_normal.png"))
	return m

@export var regenerar := false:
	set(valor):
		if valor and is_node_ready() and Engine.is_editor_hint():
			construir(true)

func _ready() -> void:
	construir(false)

func construir(forzar: bool) -> void:
	var datos: Datos
	if not forzar and ResourceLoader.exists(RUTA):
		datos = ResourceLoader.load(RUTA,"",ResourceLoader.CACHE_MODE_IGNORE)
	else:
		var suelo := get_node_or_null("../Terrain3D") as Terrain3D
		if not suelo or suelo.data.get_region_count() != 64:
			return
		datos = distribuir(suelo)
		if forzar and ResourceSaver.save(datos,RUTA,ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("No se pudo guardar la distribución de la isla")
	for hijo in get_children():
		hijo.free()
	montar(datos)

func distribuir(suelo: Terrain3D) -> Datos:
	var datos := Datos.new()
	var mascara := MASCARA.get_image()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42176
	# Una muestra por celda estratificada. Los árboles comparten una retícula
	# para evitar troncos coincidentes incluso en las uniones entre sectores.
	for salto in [12,8,10]:
		for z in range(0,2048-salto,salto):
			for x in range(0,2048-salto,salto):
				var u := x+rng.randi_range(2,salto-2)
				var v := z+rng.randi_range(2,salto-2)
				var m := mascara.get_pixel(u,v)
				if m.r > 0.2 or m.g > 0.2:
					continue
				var p := Vector3(u-1024,0,v-1024)
				p.y = suelo.data.get_height(p)
				if not p.is_finite() or p.y < 1.2:
					continue
				var ny := suelo.data.get_normal(p).y
				var tipo: int
				if salto == 12:
					if ny < 0.79 or p.y>134 or rng.randf() > lerpf(0.28,0.91,m.b):
						continue
					tipo = 2 if m.b < 0.45 else (0 if rng.randf()<0.44 else 1)
				elif salto == 8:
					if ny < 0.73 or rng.randf() > 0.54:
						continue
					tipo = 3
				else:
					if p.y>4 and ny>0.87 and Vector2(p.x+371,p.z+323).length()>155:
						continue
					tipo = 4 if p.y<=4 else 5
				datos.puntos.append(p)
				datos.tipos.append(tipo)
	return datos

func montar(datos: Datos) -> void:
	var mallas: Array[Mesh] = []
	var corteza := StandardMaterial3D.new()
	corteza.albedo_texture = preload(TEX+"corteza_pino_albedo.png")
	corteza.normal_enabled = true
	corteza.normal_texture = preload(TEX+"corteza_pino_normal.png")
	corteza.roughness_texture = preload(TEX+"corteza_pino_roughness.png")
	var ramas := follaje(preload(TEX+"ramas_pino_rgba.png"),true)
	var brotes := follaje(preload(TEX+"follaje_hoja_seca_rgba.png"))
	var pasto := follaje(preload(TEX+"pasto_muerto_rgba.png"))
	for modelo in MODELOS:
		var raiz: Node = modelo.instantiate()
		var pieza: MeshInstance3D = raiz.find_children("*","MeshInstance3D",true,false)[0]
		var malla := pieza.mesh.duplicate() as Mesh
		malla.resource_name = modelo.resource_path.get_file().get_basename()
		for i in malla.get_surface_count():
			match malla.surface_get_material(i).resource_name:
				"Corteza","Ramas": malla.surface_set_material(i,corteza)
				"Agujas": malla.surface_set_material(i,ramas)
				"Brotes": malla.surface_set_material(i,pasto if modelo==MODELOS[8] else brotes)
		mallas.append(malla)
		raiz.free()
	hierba = mallas[8]
	maleza = mallas[3]
	helechos.clear()
	celdas.clear()
	centro = Vector2i.MAX
	mascaras = MASCARA.get_image()
	var anterior := -1
	var sectores := []
	for i in 64:
		sectores.append([[],[],[],[],[],[],[],[]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	for i in datos.puntos.size():
		var p := datos.puntos[i]
		var tipo := datos.tipos[i]
		var sector := int(p.x+1024)/256 + 8*(int(p.z+1024)/256)
		if tipo < 3:
			var variantes := [2,7] if tipo==2 else [0,1,6]
			variantes.erase(anterior)
			tipo = variantes[rng.randi()%variantes.size()]
			anterior = tipo
		var escala := rng.randf_range(0.74,1.23)
		var giro := Basis(Vector3.UP,rng.randf()*TAU)
		giro *= Basis(Vector3.RIGHT,rng.randf_range(-1,1)*(0.052 if tipo in [0,1,2,6,7] else 0.26))
		p.y -= 0.16 if tipo in [0,1,2,6,7] else 0.05
		var desigual := Vector3(rng.randf_range(.86,1.14),1,rng.randf_range(.82,1.19))
		var pose := Transform3D(giro.scaled_local(desigual*escala),p)
		if tipo==3:
			var clave := Vector2i(floori(p.x/32),floori(p.z/32))
			if not helechos.has(clave):
				helechos[clave] = []
			helechos[clave].append(pose)
		else:
			sectores[sector][tipo].append(pose)
	var copa := QuadMesh.new()
	copa.size = Vector2(9,13)
	var verde := StandardMaterial3D.new()
	verde.albedo_texture = preload(TEX+"silueta_pino_rgba.png")
	verde.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	verde.alpha_scissor_threshold = .25
	verde.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	verde.billboard_keep_scale = true
	copa.material = verde
	var cilindro := CylinderShape3D.new()
	cilindro.height = 6.5
	cilindro.radius = 0.31
	for i in 64:
		var sector := Node3D.new()
		sector.name = "Sector_%02d" % i
		var troncos := StaticBody3D.new()
		troncos.collision_layer = 1
		troncos.collision_mask = 0
		troncos.set_meta("superficie_audio","Madera")
		sector.add_child(troncos)
		for tipo in 8:
			var lote: Array = sectores[i][tipo]
			if lote.is_empty():
				continue
			instanciar(sector,lote,mallas[tipo],0.,DISTANCIA[tipo])
			if tipo in [0,1,6]:
				var lejanas := []
				for t: Transform3D in lote:
					if tipo in [0,1]:
						var forma := CollisionShape3D.new()
						forma.shape = cilindro
						forma.transform = Transform3D(t.basis.orthonormalized(),t.origin+t.basis.y.normalized()*3.25)
						troncos.add_child(forma)
					var b := t.basis.scaled_local(Vector3.ONE*[1.35,1.06,.92][0 if tipo==0 else (1 if tipo==1 else 2)])
					lejanas.append(Transform3D(b,t.origin+b.y*6.5))
				instanciar(sector,lejanas,copa,DISTANCIA[tipo],3400.)
		# Registrar las formas del cuerpo ya montado en una sola entrada al árbol.
		add_child(sector)

func instanciar(sector: Node3D, lote: Array, malla: Mesh, inicio: float, fin: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = lote.size()
	for i in lote.size():
		mm.set_instance_transform(i,lote[i])
	var nodo := MultiMeshInstance3D.new()
	nodo.multimesh = mm
	nodo.visibility_range_begin = inicio
	nodo.visibility_range_end = fin
	if inicio>0.0 or fin<200:
		nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if fin==90.0:
		nodo.visibility_range_end_margin = 18.0
		nodo.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	sector.add_child(nodo)
	return nodo

# La hierba usa subsectores locales de 32 m para no ocultar el suelo cercano
# cuando la cámara está lejos del centro del sector de árboles de 256 m.
func _process(_dt: float):
	var cam := get_viewport().get_camera_3d()
	var terreno := get_node_or_null("../Terrain3D") as Terrain3D
	if not cam or not terreno or not hierba:
		return
	var nuevo := Vector2i(floori(cam.global_position.x/32),floori(cam.global_position.z/32))
	if nuevo != centro:
		centro = nuevo
		pendientes.clear()
		for k: Vector2i in celdas.keys():
			if (k-centro).length_squared()>32:
				if is_instance_valid(celdas[k]):
					celdas[k].queue_free()
				celdas.erase(k)
		for z in range(-4,5):
			for x in range(-4,5):
				var k := centro+Vector2i(x,z)
				if not celdas.has(k) and k.x>=-32 and k.x<32 and k.y>=-32 and k.y<32:
					pendientes.append(k)
		pendientes.sort_custom(func(a,b): return a.distance_squared_to(centro)>b.distance_squared_to(centro))
	if pendientes.is_empty() or cam.global_position.y>275:
		return
	var celda: Vector2i = pendientes.pop_back()
	var rng := RandomNumberGenerator.new()
	rng.seed = 10817+celda.x+celda.y*64
	var lote := []
	for i in 470:
		var x := celda.x*32+rng.randf_range(.05,31.95)
		var z := celda.y*32+rng.randf_range(.05,31.95)
		var m := mascaras.get_pixel(clampi(roundi(x)+1024,0,2047),clampi(roundi(z)+1024,0,2047))
		if m.r>.2 or m.g>.2:
			continue
		var p := Vector3(x,0,z)
		p.y = terreno.data.get_height(p)
		if not p.is_finite() or p.y<1.2 or p.y>106:
			continue
		var b := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(1,rng.randf_range(.5,1.4),1))
		lote.append(Transform3D(b,p))
	var sector := (celda.x+32)/8+8*((celda.y+32)/8)
	var local := Node3D.new()
	local.name = "Sotobosque_%d_%d" % [celda.x,celda.y]
	if not lote.is_empty():
		instanciar(local,lote,hierba,0.,90.)
	if helechos.has(celda):
		instanciar(local,helechos[celda],maleza,0.,90.)
	get_child(sector).add_child(local)
	celdas[celda] = local
