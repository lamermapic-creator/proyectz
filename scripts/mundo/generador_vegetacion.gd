@tool
extends Node3D
const Datos := preload("res://scripts/mundo/distribucion.gd")
const RUTA := "res://recursos/vegetacion_isla.res"
const MASCARA := preload("res://texturas/mundo/mapa_mascaras.png")
const MODELOS := [
	preload("res://modelos/mundo/vegetacion/pino_alto.glb"),
	preload("res://modelos/mundo/vegetacion/pino_medio.glb"),
	preload("res://modelos/mundo/vegetacion/arbol_muerto.glb"),
	preload("res://modelos/mundo/vegetacion/arbusto_maleza.glb"),
	preload("res://modelos/mundo/vegetacion/roca_costa.glb"),
	preload("res://modelos/mundo/vegetacion/roca_montana.glb")]
const DISTANCIA := [450.,420.,390.,140.,350.,350.]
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
	for modelo in MODELOS:
		var raiz: Node = modelo.instantiate()
		var pieza: MeshInstance3D = raiz.find_children("*","MeshInstance3D",true,false)[0]
		mallas.append(pieza.mesh)
		raiz.free()
	var sectores := []
	for i in 64:
		sectores.append([[],[],[],[],[],[]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	for i in datos.puntos.size():
		var p := datos.puntos[i]
		var tipo := datos.tipos[i]
		var sector := int(p.x+1024)/256 + 8*(int(p.z+1024)/256)
		var escala := rng.randf_range(0.74,1.23)
		var giro := Basis(Vector3.UP,rng.randf()*TAU)
		giro *= Basis(Vector3.RIGHT,rng.randf_range(-1,1)*(0.052 if tipo<3 else 0.26))
		p.y -= 0.16 if tipo<3 else 0.05
		sectores[sector][tipo].append(Transform3D(giro.scaled(Vector3.ONE*escala),p))
	var copa := CylinderMesh.new()
	copa.radial_segments = 5
	copa.rings = 0
	copa.top_radius = 0
	copa.bottom_radius = 2.1
	copa.height = 13
	var verde := StandardMaterial3D.new()
	verde.albedo_color = Color("293d33")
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
		for tipo in 6:
			var lote: Array = sectores[i][tipo]
			if lote.is_empty():
				continue
			instanciar(sector,lote,mallas[tipo],0.,DISTANCIA[tipo])
			if tipo<2:
				var lejanas := []
				for t: Transform3D in lote:
					if tipo==0:
						var forma := CollisionShape3D.new()
						forma.shape = cilindro
						forma.transform = Transform3D(t.basis.orthonormalized(),t.origin+t.basis.y.normalized()*3.25)
						troncos.add_child(forma)
					var b := t.basis.scaled(Vector3.ONE*(1.14 if tipo==0 else 0.8))
					lejanas.append(Transform3D(b,t.origin+b.y*6.5))
				instanciar(sector,lejanas,copa,DISTANCIA[tipo],3400.)
		# Registrar las formas del cuerpo ya montado en una sola entrada al árbol.
		add_child(sector)

func instanciar(sector: Node3D, lote: Array, malla: Mesh, inicio: float, fin: float) -> void:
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
	sector.add_child(nodo)
