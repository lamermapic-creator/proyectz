@tool
extends RefCounted
## Los rasgos están en las mallas originales. Las deformaciones se calculan una vez por modelo.
const CANALES := [&"CerrarOjos", &"Fruncir", &"AbrirBoca"]
static var _mallas := {}
var _piezas: Array[MeshInstance3D] = []
var _expresion := Vector3.ZERO
var _reloj := 0.0
var _parpadeo := 0.0
var _siguiente := 2.4
var _semilla := 0.0
var _anterior := Vector3(-1.0, -1.0, -1.0)


func preparar(cabeza: Node3D, zombi: bool) -> void:
	_piezas.clear()
	_anterior = Vector3(-1.0, -1.0, -1.0)
	_semilla = fposmod(float(cabeza.get_instance_id()) * 0.618034, 1.0)
	_siguiente = _reloj + lerpf(1.5, 4.5, _semilla)
	for nodo in cabeza.get_children():
		var mi := nodo as MeshInstance3D
		if mi == null or not mi.mesh is ArrayMesh:
			continue
		var original := mi.mesh as ArrayMesh
		var id := original.resource_path if not original.resource_path.is_empty() else str(original.get_instance_id())
		if not _mallas.has(id):
			_mallas[id] = _malla_animada(original, zombi)
		var animada := _mallas[id] as ArrayMesh
		if animada != null:
			mi.mesh = animada
			_piezas.append(mi)


static func _malla_animada(original: ArrayMesh, zombi: bool) -> ArrayMesh:
	if original.get_blend_shape_count() != 0:
		return null
	var variaciones := []
	var tiene_rostro := false
	for i in original.get_surface_count():
		var arrays := original.surface_get_arrays(i)
		var material := original.surface_get_material(i)
		var nombre := material.resource_name if material != null else ""
		var ojos := nombre.begins_with("Eye_")
		var boca := nombre == ("Skin_6f4034" if zombi else "Skin_703e38")
		var cejas := not zombi and nombre == "Hair_281e18"
		tiene_rostro = tiene_rostro or ojos or boca or cejas
		var formas := []
		var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var labio_superior := -INF
		if boca:
			for punto in base:
				labio_superior = maxf(labio_superior, punto.y)
		for canal in CANALES.size():
			var delta := PackedVector3Array()
			delta.resize(base.size())
			for vertice in base.size():
				var p := base[vertice]
				if ojos and canal == 0:
					var centro := 0.07 if zombi else 0.055
					delta[vertice].y = (centro - p.y) * 0.94
				elif cejas and canal == 1 and p.z < -0.37 and p.y > 0.10:
					delta[vertice].y = -0.014 + (absf(p.x) - 0.15) * 0.33
				elif ojos and canal == 1:
					delta[vertice].y = (0.052 - p.y) * 0.45 + (absf(p.x) - 0.15) * 0.20
				elif boca and canal == 2:
					delta[vertice] = Vector3(-p.x * 0.14, (p.y - labio_superior) * (1.1 if zombi else 2.1), -0.012)
			var forma := []
			forma.resize(Mesh.ARRAY_MAX)
			forma[Mesh.ARRAY_VERTEX] = delta
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var normales := PackedVector3Array()
				normales.resize(base.size())
				forma[Mesh.ARRAY_NORMAL] = normales
			if arrays[Mesh.ARRAY_TANGENT] != null:
				var tangentes := PackedFloat32Array()
				tangentes.resize(base.size() * 4)
				forma[Mesh.ARRAY_TANGENT] = tangentes
			formas.append(forma)
		variaciones.append(formas)
	if not tiene_rostro:
		return null
	var animada := ArrayMesh.new()
	animada.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for nombre in CANALES:
		animada.add_blend_shape(nombre)
	for i in original.get_surface_count():
		animada.add_surface_from_arrays(original.surface_get_primitive_type(i), original.surface_get_arrays(i), variaciones[i])
		animada.surface_set_material(i, original.surface_get_material(i))
	return animada


func actualizar(dt: float, tension: float, boca: float, cerrar := 0.0, vivo := true) -> void:
	if _piezas.is_empty():
		return
	_reloj += minf(dt, 0.1)
	if vivo and _reloj >= _siguiente:
		_parpadeo = 0.17
		_siguiente = _reloj + 2.15 + 2.55 * (0.5 + 0.5 * sin(_reloj * 1.31 + _semilla * TAU))
	_parpadeo = maxf(0.0, _parpadeo - dt)
	var parpadeo := sin(PI * (_parpadeo / 0.17)) if vivo else 0.0
	var objetivo := Vector3(cerrar, clampf(tension, 0.0, 1.0), clampf(boca, 0.0, 1.0))
	_expresion = _expresion.lerp(objetivo, 1.0 - exp(-13.0 * dt))
	var ojos := maxf(_expresion.x, parpadeo)
	var muestra := Vector3(ojos, _expresion.y * (1.0 - ojos), _expresion.z)
	if muestra.distance_squared_to(_anterior) < 0.000025:
		return
	_anterior = muestra
	for mi in _piezas:
		for i in CANALES.size():
			mi.set_blend_shape_value(i, muestra[i])
