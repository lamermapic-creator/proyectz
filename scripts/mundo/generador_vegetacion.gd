@tool
extends Node3D
const CC0 = preload("res://scripts/mundo/modulos_cc0.gd")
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
	preload("res://modelos/mundo/vegetacion/ribera_alto.glb"),
	preload("res://modelos/mundo/vegetacion/ribera_medio.glb"),
	preload("res://modelos/mundo/vegetacion/ribera_inclinado.glb"),
	preload("res://modelos/mundo/vegetacion/ribera_quebrado.glb"),
	preload("res://modelos/mundo/vegetacion/arbol_muerto_ribera.glb"),
	preload("res://modelos/mundo/vegetacion/canto_rio.glb"),
	preload("res://modelos/mundo/vegetacion/roca_lavada.glb"),
	preload("res://modelos/mundo/vegetacion/pasto_ribera.glb"),
	preload("res://modelos/mundo/vegetacion/maleza_ribera.glb"),
]
# Los primeros seis índices son también los códigos de la distribución horneada.
const GRANDES := [0,1,9,11,13]
const VIVOS := [0,1,6,9,10,11,12]
const SECOS := [2,7,13]
const DISTANCIA := [270.,270.,255.,90.,350.,350.,270.,255.,90.,270.,270.,270.,270.,255.,350.,350.,90.,90.,240.,240.,240.,145.]
const TEX := "res://texturas/mundo/vegetacion/"
var hierba: Mesh
var maleza: Mesh
var pastos_ribera: Array[Mesh] = []
var helechos := {}
var celdas := {}
var mascaras: Image
var pendientes: Array[Vector2i] = []
var centro := Vector2i.MAX
var copas_lejanas: Array[MultiMeshInstance3D] = []
var arboles_vivos: Array[MultiMeshInstance3D] = []
var cenital := false

func follaje(textura: Texture2D, pino := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/follaje_viento.gdshader")
	m.set_shader_parameter("hojas",textura)
	m.set_shader_parameter("altura",14.0 if pino else 1.3)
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

# El verde ya incluye 4 m de margen. Reservar además el radio de copa
# contra muros y arcenes. Los vehículos se comprueban fuera del mapa vial.
func libre(mapa: Image, u: int, v: int, radio: int, autos: Array) -> bool:
	if u<radio or v<radio or u+radio>=2048 or v+radio>=2048:
		return false
	var centro := Vector2(u-1024,v-1024)
	for auto_pos: Vector2 in autos:
		if centro.distance_squared_to(auto_pos)<pow(7.0+radio,2):
			return false
	for i in range(-radio,radio+1):
		for j in range(-radio,radio+1):
			if i*i+j*j>radio*radio:
				continue
			var m := mapa.get_pixel(u+i,v+j)
			if m.r>.2 or m.g>.2:
				return false
	return true

func distribuir(suelo: Terrain3D) -> Datos:
	var datos := Datos.new()
	var mascara := MASCARA.get_image()
	var props := get_node_or_null("../PobladorProps")
	var autos: Array = props.autos if props else []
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
				if not is_finite(ny) or ny<.72:
					continue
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
				if not libre(mascara,u,v,8 if tipo<3 else (2 if tipo>=4 else 1),autos):
					continue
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
			var original := malla.surface_get_material(i) as StandardMaterial3D
			match original.resource_name.get_slice(".",0):
				"MaderaHumeda","canto_rio","roca_lavada":
					var opaco := original.duplicate() as StandardMaterial3D
					opaco.albedo_color = Color(.72,.75,.75) if original.resource_name.begins_with("Madera") else Color(.56,.6,.65)
					malla.surface_set_material(i,opaco)
				"HojaRibera","pasto_ribera","maleza_ribera":
					var alto := malla.get_aabb().size.y
					var hojas := follaje(original.albedo_texture)
					hojas.set_shader_parameter("altura",alto)
					hojas.set_shader_parameter("tinte",Vector3(.53,.49,.42))
					hojas.set_shader_parameter("fuerza",.105 if alto>3 else .06)
					malla.surface_set_material(i,hojas)
				"Corteza","Ramas": malla.surface_set_material(i,corteza)
				"Agujas": malla.surface_set_material(i,ramas)
				"Brotes": malla.surface_set_material(i,pasto if modelo==MODELOS[8] else brotes)
		mallas.append(malla)
		raiz.free()
	for extra in ["piedra_a","piedra_b","piedra_c","tronco"]:
		mallas.append(CC0.malla(extra))
	var roca := StandardMaterial3D.new()
	roca.albedo_texture = preload("res://texturas/mundo/pbr/roca_acantilado_albedo_height.png")
	roca.normal_enabled = true
	roca.normal_texture = preload("res://texturas/mundo/pbr/roca_acantilado_normal_roughness.png")
	roca.roughness_texture = roca.normal_texture
	roca.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	roca.uv1_triplanar = true
	roca.uv1_world_triplanar = true
	roca.uv1_scale = Vector3.ONE*.22
	for id in [4,5,14,15,18,19,20]:
		for superficie in mallas[id].get_surface_count():
			mallas[id].surface_set_material(superficie,roca)
	hierba = mallas[8]
	pastos_ribera = [mallas[16],mallas[17]]
	maleza = mallas[3]
	copas_lejanas.clear()
	arboles_vivos.clear()
	cenital = false
	helechos.clear()
	celdas.clear()
	centro = Vector2i.MAX
	mascaras = MASCARA.get_image()
	var anterior := -1
	var sectores := []
	for i in 64:
		var lotes := []
		for tipo in mallas.size():
			lotes.append([])
		sectores.append(lotes)
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	for i in datos.puntos.size():
		var p := datos.puntos[i]
		var tipo := datos.tipos[i]
		var sector := int(p.x+1024)/256 + 8*(int(p.z+1024)/256)
		if tipo < 3:
			var variantes := SECOS.duplicate() if tipo==2 else VIVOS.duplicate()
			if tipo!=2 and p.z < -170 and p.x < 180:
				variantes = [9,10,11,12]
			variantes.erase(anterior)
			tipo = variantes[rng.randi()%variantes.size()]
			anterior = tipo
		elif tipo in [4,5] and i%5<2:
			tipo = 18+i%3
		elif tipo==3 and i%23==0:
			tipo = 21
		elif tipo in [4,5] and i%3==0:
			tipo += 10
		var escala := rng.randf_range(0.74,1.23)
		var giro := Basis(Vector3.UP,rng.randf()*TAU)
		giro *= Basis(Vector3.RIGHT,rng.randf_range(-1,1)*(0.052 if (tipo in VIVOS or tipo in SECOS) else 0.26))
		p.y -= 0.16 if (tipo in VIVOS or tipo in SECOS) else 0.05
		var desigual := Vector3(rng.randf_range(.86,1.14),1,rng.randf_range(.82,1.19))
		if tipo in [18,19,20]:
			desigual *= Vector3(2.7,1.5,2.4)

		elif tipo==21:
			desigual *= Vector3(4.3,.94,1.1)
			p.y -= .09
		if tipo in [4,5,14,15,18,19,20]:
			p.y = datos.puntos[i].y - .4*mallas[tipo].get_aabb().size.y*escala*desigual.y
		var pose := Transform3D(giro.scaled_local(desigual*escala),p)
		if tipo==3:
			var clave := Vector2i(floori(p.x/32),floori(p.z/32))
			if not helechos.has(clave):
				helechos[clave] = []
			helechos[clave].append(pose)
		else:
			sectores[sector][tipo].append(pose)
	var copa := QuadMesh.new()
	copa.size = Vector2(12,13)
	var verde := StandardMaterial3D.new()
	verde.albedo_texture = preload(TEX+"silueta_frondosa.png")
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
		for tipo in mallas.size():
			var lote: Array = sectores[i][tipo]
			if lote.is_empty():
				continue
			var grupo := instanciar(sector,lote,mallas[tipo],0.,DISTANCIA[tipo])
			if tipo in VIVOS:
				arboles_vivos.append(grupo)
			if tipo in VIVOS or tipo==13:
				var lejanas := []
				for t: Transform3D in lote:
					if tipo in GRANDES:
						var forma := CollisionShape3D.new()
						forma.shape = cilindro
						forma.transform = Transform3D(t.basis.orthonormalized(),t.origin+t.basis.y.normalized()*3.25)
						troncos.add_child(forma)
					if tipo==13:
						continue
					var b := t.basis.scaled_local(Vector3.ONE*mallas[tipo].get_aabb().size.y/13.)
					lejanas.append(Transform3D(b,t.origin+b.y*6.5))
				if not lejanas.is_empty():
					copas_lejanas.append(instanciar(sector,lejanas,copa,DISTANCIA[tipo],3400.))
		# Registrar las formas del cuerpo ya montado en una sola entrada al árbol.
		add_child(sector)

func instanciar(sector: Node3D, lote: Array, malla: Mesh, inicio: float, fin: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = lote.size()
	var buffer := PackedFloat32Array()
	buffer.resize(lote.size()*12)
	for i in lote.size():
		var pose: Transform3D = lote[i]
		var base := i*12
		for fila in 3:
			var indice := base + fila*4
			buffer[indice] = pose.basis.x[fila]
			buffer[indice+1] = pose.basis.y[fila]
			buffer[indice+2] = pose.basis.z[fila]
			buffer[indice+3] = pose.origin[fila]
	mm.buffer = buffer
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
	# De canto, los impostores verticales se convierten en rayas. En F7
	# usar la geometría con LOD de la isla próxima y omitir esas tarjetas.
	var desde_arriba := cam.global_position.y>185. and cam.global_basis.z.y>(.74 if cenital else .8)
	if desde_arriba!=cenital:
		cenital = desde_arriba
		for copa in copas_lejanas:
			copa.visible = not cenital
		for grupo in arboles_vivos:
			grupo.visibility_range_end = 490. if cenital else 270.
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
	var ribera := []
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
		if i%3==0 or (p.y<5. and i%2==0):
			ribera.append(Transform3D(b,p))
		else:
			lote.append(Transform3D(b,p))
	var sector := (celda.x+32)/8+8*((celda.y+32)/8)
	var local := Node3D.new()
	local.name = "Sotobosque_%d_%d" % [celda.x,celda.y]
	if not lote.is_empty():
		instanciar(local,lote,hierba,0.,90.)
	if not ribera.is_empty():
		instanciar(local,ribera,pastos_ribera[abs(celda.x+celda.y)%2],0.,90.)
	if helechos.has(celda):
		instanciar(local,helechos[celda],maleza,0.,90.)
	get_child(sector).add_child(local)
	celdas[celda] = local
