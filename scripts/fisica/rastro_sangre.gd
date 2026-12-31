extends RefCounted
## Un depósito independiente por suela y banda de rodadura.
const Pelicula := preload("res://scripts/fisica/pelicula_sangre.gd")
const SHADER := preload("res://scripts/fisica/huella_sangre.gdshader")
const GRUPO := &"huellas_sangre"
var carga := 0.0
var _ultimo := Vector3.INF
var _rueda: bool
var _forma: PlaneMesh


func _init(rueda := false) -> void:
	_rueda = rueda


func contacto(actor: PhysicsBody3D, punto: Vector3, frente: Vector3, mojado: bool) -> void:
	var arbol := actor.get_tree()
	if mojado:
		if carga > 0.0:
			var agua := arbol.get_first_node_in_group(&"volumen_agua")
			if agua != null:
				agua.disolver_sangre(punto, carga * 13.0)
			carga = 0.0
		return
	if carga <= 0 and not arbol.has_group(Pelicula.GRUPO):
		return
	if punto.distance_squared_to(_ultimo) < (0.09 if _rueda else 0.16):
		return
	_ultimo = punto
	var recogida := 0.0
	var eje := Vector3(frente.x, 0.0, frente.z).normalized() * 0.29
	for capa in arbol.get_nodes_in_group(Pelicula.GRUPO):
		if punto.distance_squared_to(capa.global_position) > 2.4 * 2.4:
			continue
		# Si el centro está seco, la puntera o el talón aún pueden pisar el borde.
		# Un solo contacto por capa evita cargar tres veces la misma suela.
		var parte: float = capa.recoger(punto)
		if not _rueda and parte <= 0.0:
			parte = capa.recoger(punto + eje)
			if parte <= 0.0:
				parte = capa.recoger(punto - eje)
		recogida += parte
	if recogida > 0:
		carga += recogida
		return
	if carga < 0.000008:
		carga = 0.0
		return
	var q := PhysicsRayQueryParameters3D.create(punto + Vector3.UP * 0.28, punto - Vector3.UP * 0.48, 1, [actor.get_rid()])
	var r := actor.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.get("collider") is StaticBody3D:
		return
	var normal: Vector3 = r.normal
	var rumbo := frente.slide(normal)
	if rumbo.length_squared() < 0.001:
		return
	var huellas := arbol.get_nodes_in_group(GRUPO)
	if huellas.size() >= 42:
		huellas[0].queue_free()
		huellas[0].remove_from_group(GRUPO)
	if _forma == null:
		_forma = PlaneMesh.new()
		_forma.size = Vector2(0.28, 0.47) if _rueda else Vector2(0.48, 0.88)
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("rueda", _rueda)
		_forma.material = material
	var marca := MeshInstance3D.new()
	marca.mesh = _forma
	marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.collider.add_child(marca)
	marca.add_to_group(GRUPO)
	marca.global_transform = Transform3D(Basis.looking_at(rumbo, normal), r.position + normal * 0.008)
	marca.set_instance_shader_parameter("intensidad", clampf(carga * 4500.0, 0.08, 1.0))
	carga *= 0.79 if _rueda else 0.51
	var vida := marca.create_tween()
	vida.tween_interval(19.0)
	vida.tween_callback(marca.queue_free)
