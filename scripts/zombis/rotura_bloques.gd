extends RefCounted
## Un volumen destruible por segmento. Los intactos conservan su malla original.
const DATOS := preload("res://modelos/efectos/bloques_zombis.tres")
const CARAS := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]
const MAX_ESCOMBROS := 64
const GRUPO := &"bloques_zombi_sueltos"
static var _material: StandardMaterial3D
static var _cubo: BoxMesh

var _vivos := {}
var _extraidos := {}
var _visual: MeshInstance3D
var _paso := 0.2


func preparar(modelo: String, nombre: String) -> bool:
	var variantes: Dictionary = DATOS.get_meta("variantes")
	var celdas: PackedInt32Array = variantes.get(modelo, {}).get(nombre, PackedInt32Array())
	if celdas.is_empty():
		return false
	_paso = celdas[0] * 0.001
	for i in range(1, celdas.size(), 4):
		_vivos[Vector3i(celdas[i], celdas[i + 1], celdas[i + 2])] = celdas[i + 3]
	return not _vivos.is_empty()


func impacto(parte: Node3D, punto: Vector3, direccion: Vector3, energia: float) -> bool:
	var local := parte.to_local(punto)
	var adelante := (parte.global_basis.inverse() * direccion).normalized()
	var seleccion: Array[Vector3i] = []
	var profundidad := lerpf(0.135, 0.46, smoothstep(52.0, 180.0, energia)) * maxf(0.95, sqrt(_paso / 0.20))
	var radio := lerpf(0.25, 0.55, smoothstep(48.0, 165.0, energia)) * maxf(0.95, sqrt(_paso / 0.20))
	var centro := local + adelante * profundidad
	for celda: Vector3i in _vivos:
		var delta := Vector3(celda) * _paso - centro
		var eje := delta.dot(adelante)
		var lateral := delta - adelante * eje
		if lateral.length_squared() + eje * eje * 0.83 < radio * radio:
			seleccion.append(celda)
	if seleccion.is_empty():
		return false
	seleccion.sort_custom(func(a: Vector3i, b: Vector3i):
		return (Vector3(a) * _paso).distance_squared_to(local) < (Vector3(b) * _paso).distance_squared_to(local))
	var arbol := parte.get_tree()
	var presupuesto := maxi(0, MAX_ESCOMBROS - arbol.get_node_count_in_group(GRUPO))
	var limite := mini(presupuesto, 15)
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
		for hijo in parte.get_children():
			if hijo is MeshInstance3D:
				hijo.hide()
		var marcas := parte.get_node_or_null("Heridas")
		if marcas != null:
			# Las marcas del volumen viejo quedarían suspendidas al desaparecer esa superficie.
			parte.remove_child(marcas)
			marcas.queue_free()
		_visual = MeshInstance3D.new()
		_visual.name = "BloquesRestantes"
		parte.add_child(_visual)
	_reconstruir()
	return true


func distancia_rayo(parte: Node3D, origen: Vector3, direccion: Vector3) -> float:
	var mejor := INF
	var a := parte.to_local(origen)
	var dir := parte.global_basis.inverse() * direccion
	var lado := Vector3.ONE * _paso
	for celda: Vector3i in _vivos:
		var caja := AABB(Vector3(celda) * _paso - lado * 0.5, lado)
		if caja.has_point(a):
			return 0.0
		var cruce = caja.intersects_ray(a, dir)
		if cruce != null:
			mejor = minf(mejor, (Vector3(cruce) - a).dot(dir) / dir.length_squared())
	return -1.0 if mejor == INF else mejor


func bloques_restantes() -> int:
	return _vivos.size()


func _reconstruir() -> void:
	if _vivos.is_empty():
		_visual.hide()
		return
	_preparar_material()
	var superficie := SurfaceTool.new()
	superficie.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mitad := _paso * 0.5
	var paleta: PackedInt32Array = DATOS.get_meta("tejidos")
	for celda: Vector3i in _vivos:
		var centro := Vector3(celda) * _paso
		var datos: int = _vivos[celda]
		var exterior := _color(datos)
		var tinte := float(posmod(celda.x * 3 + celda.y * 7 + celda.z, 11)) / 10.0
		var tejido := _color(paleta[datos >> 24]).darkened(tinte * 0.2)
		for cara: Vector3i in CARAS:
			var vecina := celda + cara
			if _vivos.has(vecina):
				continue
			var normal := Vector3(cara)
			var x := (Vector3.UP if cara.y == 0 else Vector3.RIGHT).cross(normal) * mitad
			var y := normal.cross(x)
			var p := centro + normal * mitad
			var color := tejido if _extraidos.has(vecina) else exterior
			for v in [p - x - y, p + x + y, p + x - y, p - x - y, p - x + y, p + x + y]:
				superficie.set_normal(normal)
				superficie.set_color(color)
				superficie.add_vertex(v)
	_visual.mesh = superficie.commit()
	_visual.material_override = _material


func _suelta(parte: Node3D, punto: Vector3, direccion: Vector3, rgb: int, energia: float) -> void:
	_preparar_material()
	var cuerpo := RigidBody3D.new()
	cuerpo.add_to_group(GRUPO)
	cuerpo.collision_layer = Efectos.CAPA_CASQUILLOS
	cuerpo.collision_mask = 1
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
