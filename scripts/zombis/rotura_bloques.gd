extends RefCounted
## Un volumen destruible por segmento. Los intactos conservan su malla original.
const DATOS := preload("res://modelos/efectos/bloques_zombis.tres")
const CARAS := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]
const MAX_ESCOMBROS := 40
const GRUPO := &"bloques_zombi_sueltos"
static var _material: StandardMaterial3D
static var _cubo: BoxMesh

var _vivos := {}
var _extraidos := {}
var _visual: MeshInstance3D
var _paso := 0.2
var _limites := AABB()
var _reconstruccion_pendiente := false


func preparar(modelo: String, nombre: String) -> bool:
	var variantes: Dictionary = DATOS.get_meta("variantes")
	var celdas: PackedInt32Array = variantes.get(modelo, {}).get(nombre, PackedInt32Array())
	if celdas.is_empty():
		return false
	_paso = celdas[0] * 0.001
	var menor := Vector3i(celdas[1], celdas[2], celdas[3])
	var mayor := menor
	for i in range(1, celdas.size(), 4):
		var celda := Vector3i(celdas[i], celdas[i + 1], celdas[i + 2])
		_vivos[celda] = celdas[i + 3]
		menor = menor.min(celda)
		mayor = mayor.max(celda)
	_limites = AABB(Vector3(menor) * _paso - Vector3.ONE * _paso * 0.5, Vector3(mayor - menor + Vector3i.ONE) * _paso)
	return not _vivos.is_empty()


func impacto(parte: Node3D, punto: Vector3, direccion: Vector3, energia: float) -> bool:
	var local := parte.to_local(punto)
	var adelante := (parte.global_basis.inverse() * direccion).normalized()
	var seleccion: Array[Vector3i] = []
	var profundidad := lerpf(0.12, 0.43, smoothstep(26.0, 105.0, energia)) * maxf(0.95, sqrt(_paso / 0.20))
	var radio := lerpf(0.265, 0.72, smoothstep(20.0, 128.0, energia)) * maxf(0.95, sqrt(_paso / 0.20))
	var centro := local + adelante * profundidad
	var margen := Vector3.ONE * radio * 1.20
	var minimo := Vector3i(((centro - margen).max(_limites.position) / _paso).ceil())
	var maximo := Vector3i(((centro + margen).min(_limites.end) / _paso).floor())
	for x in range(minimo.x, maximo.x + 1):
		for y in range(minimo.y, maximo.y + 1):
			for z in range(minimo.z, maximo.z + 1):
				var celda := Vector3i(x, y, z)
				if not _vivos.has(celda):
					continue
				var delta := Vector3(celda) * _paso - centro
				var eje := delta.dot(adelante)
				# Mantener el contorno irregular en las mismas celdas al repetir el impacto.
				var fibra := float(posmod(x * 37 + y * 61 + z * 23 + x * z * 7, 17)) / 16.0
				if delta.length_squared() - eje * eje * 0.17 < radio * radio * (0.84 + 0.34 * fibra):
					seleccion.append(celda)
	if seleccion.is_empty():
		return false
	# Muestrear el volumen ya recorrido en vez de ordenar cada celda por
	# distancia para soltar solo unos pocos fragmentos.
	var arbol := parte.get_tree()
	var presupuesto := maxi(0, MAX_ESCOMBROS - arbol.get_node_count_in_group(GRUPO))
	var limite := mini(presupuesto, 3 if energia < 45.0 else 7)
	var intervalo := maxi(1, ceili(float(seleccion.size()) / maxi(1, limite)))
	for i in seleccion.size():
		var celda := seleccion[i]
		var rgb: int = _vivos[celda]
		_vivos.erase(celda)
		_extraidos[celda] = true
		if i % intervalo == 0 and limite > 0:
			limite -= 1
			_suelta(parte, parte.to_global(Vector3(celda) * _paso), direccion, rgb, energia)
	if _visual == null:
		var marcas := parte.get_node_or_null("Heridas")
		if marcas != null:
			for marca in marcas.get_children():
				if not marca.has_meta("seccion_abierta"):
					marca.queue_free()
		_visual = MeshInstance3D.new()
		_visual.name = "BloquesRestantes"
		parte.add_child(_visual)
	if not _reconstruccion_pendiente:
		_reconstruccion_pendiente = true
		_reconstruir.call_deferred()
	return true


func distancia_rayo(parte: Node3D, origen: Vector3, direccion: Vector3) -> float:
	if _vivos.is_empty():
		return -1.0
	var a := parte.to_local(origen)
	var dir := parte.global_basis.inverse() * direccion
	var cruce = a if _limites.has_point(a) else _limites.intersects_ray(a, dir)
	if cruce == null or dir.is_zero_approx():
		return -1.0
	var t := maxf(0.0, (Vector3(cruce) - a).dot(dir) / dir.length_squared())
	# Recorrer las celdas del rayo en orden, saltando directamente a la siguiente cara.
	var paso := Vector3i(int(signf(dir.x)), int(signf(dir.y)), int(signf(dir.z)))
	var p := a + dir * (t + 0.00001)
	var celda := Vector3i((p / _paso + Vector3.ONE * 0.5).floor())
	var siguiente := Vector3(INF, INF, INF)
	var intervalo := Vector3(INF, INF, INF)
	for eje in 3:
		if paso[eje] == 0:
			continue
		var cara := (float(celda[eje]) + 0.5 * paso[eje]) * _paso
		siguiente[eje] = (cara - a[eje]) / dir[eje]
		intervalo[eje] = _paso / absf(dir[eje])
	while _limites.has_point(Vector3(celda) * _paso):
		if _vivos.has(celda):
			return t
		t = minf(siguiente.x, minf(siguiente.y, siguiente.z))
		for eje in 3:
			if siguiente[eje] <= t + 0.00001:
				celda[eje] += paso[eje]
				siguiente[eje] += intervalo[eje]
	return -1.0


func bloques_restantes() -> int:
	return _vivos.size()


func _reconstruir() -> void:
	_reconstruccion_pendiente = false
	if not is_instance_valid(_visual):
		return
	if _visual.mesh == null:
		var parte := _visual.get_parent()
		for hijo in parte.get_children():
			if hijo is MeshInstance3D and hijo != _visual:
				hijo.hide()
	if _vivos.is_empty():
		_visual.hide()
		return
	_preparar_material()
	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	var indices := PackedInt32Array()
	var mitad := _paso * 0.5
	var paleta: PackedInt32Array = DATOS.get_meta("tejidos")
	var ejes := PackedVector3Array()
	for cara: Vector3i in CARAS:
		ejes.append((Vector3.UP if cara.y == 0 else Vector3.RIGHT).cross(Vector3(cara)) * mitad)
	# La misma consulta que descarta las caras internas marca el borde
	# ensangrentado. Se hace una sola vez por reconstrucción de la pieza.
	for celda: Vector3i in _vivos:
		var expuestas := 0
		var heridas := 0
		for lado in 6:
			var vecina: Vector3i = celda + CARAS[lado]
			if not _vivos.has(vecina):
				expuestas |= 1 << lado
				if _extraidos.has(vecina):
					heridas |= 1 << lado
		if expuestas == 0:
			continue
		var datos: int = _vivos[celda]
		var piel := _color(datos)
		var interior := piel
		if heridas != 0:
			var tinte := float(posmod(celda.x * 3 + celda.y * 7 + celda.z, 11)) / 10.0
			interior = _color(paleta[datos >> 24]).darkened(tinte * 0.2)
			piel = piel.lerp(Color("970b15"), 0.80)
		for lado in 6:
			if not (expuestas & (1 << lado)):
				continue
			var normal := Vector3(CARAS[lado])
			var x := ejes[lado]
			var y := normal.cross(x)
			var color := interior if heridas & (1 << lado) else piel
			var p := Vector3(celda) * _paso + normal * mitad
			var i := vertices.size()
			vertices.append(p - x - y)
			vertices.append(p + x - y)
			vertices.append(p + x + y)
			vertices.append(p - x + y)
			for vertice in 4:
				normales.append(normal)
				colores.append(color)
			indices.append(i)
			indices.append(i + 2)
			indices.append(i + 1)
			indices.append(i)
			indices.append(i + 3)
			indices.append(i + 2)
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = vertices
	datos[Mesh.ARRAY_NORMAL] = normales
	datos[Mesh.ARRAY_COLOR] = colores
	datos[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	_visual.mesh = malla
	_visual.material_override = _material


func _suelta(parte: Node3D, punto: Vector3, direccion: Vector3, rgb: int, energia: float) -> void:
	_preparar_material()
	var cuerpo := RigidBody3D.new()
	cuerpo.add_to_group(GRUPO)
	cuerpo.collision_layer = Efectos.CAPA_CASQUILLOS
	cuerpo.collision_mask = 1 | ObjetoDinamico.CAPA
	cuerpo.mass = 0.05
	cuerpo.continuous_cd = true
	cuerpo.set_meta("radio_agua", _paso * 0.55)
	cuerpo.set_meta("arrastre_agua", 10.0)
	cuerpo.set_meta("flotabilidad", 0.70)
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3.ONE * _paso * 0.92
	forma.shape = caja
	cuerpo.add_child(forma)
	var vista := MeshInstance3D.new()
	vista.mesh = _cubo
	vista.scale = Vector3.ONE * _paso
	var mat := StandardMaterial3D.new()
	var paleta: PackedInt32Array = DATOS.get_meta("tejidos")
	mat.albedo_color = _color(rgb).lerp(_color(paleta[rgb >> 24]), 0.65)
	mat.roughness = 0.55
	vista.material_override = mat
	vista.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cuerpo.add_child(vista)
	var escena := parte.get_tree().current_scene
	(escena if escena != null else parte.get_parent()).add_child(cuerpo)
	cuerpo.global_transform = Transform3D(parte.global_basis.orthonormalized(), punto)
	var lateral := Vector3(randf_range(-1.0, 1.0), randf_range(0.12, 0.85), randf_range(-1.0, 1.0))
	cuerpo.linear_velocity = direccion * clampf(energia * 0.045, 2.0, 9.0) + lateral * 3.8
	cuerpo.angular_velocity = lateral * 9.0
	cuerpo.reset_physics_interpolation()
	Efectos._borrar_en(cuerpo, 8.0)


static func _color(rgb: int) -> Color:
	return Color.hex(((rgb & 0xffffff) << 8) | 255)


static func _preparar_material() -> void:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.54
		_cubo = BoxMesh.new()
		_cubo.size = Vector3.ONE
