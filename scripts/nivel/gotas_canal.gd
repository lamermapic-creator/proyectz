extends MultiMeshInstance3D
## Gotas emitidas por el agua. El primer contacto, el vuelo y el retorno se calculan en el mundo.
const LIMITE := 192
const MATERIAL := preload("res://scripts/nivel/gotas_canal.gdshader")
var _gotas: Array[Gota] = []
var _rayo := PhysicsRayQueryParameters3D.new()


class Gota:
	var posicion: Vector3
	var anterior: Vector3
	var velocidad: Vector3
	var radio: float
	var vida := 0.0
	var alargamiento := 1.0
	var tinte := 0.0
	var ropa := false
	var origen_rid := RID()
	var nivel := 0.0
	var sobre_agua := false


func _ready() -> void:
	# Al volver al agua cambia el índice de las demás gotas. Interpolar por
	# identidad evita unir dos trayectorias que ocuparon el mismo hueco.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var malla := SphereMesh.new()
	malla.radius = 0.5
	malla.height = 1.0
	malla.radial_segments = 7
	malla.rings = 3
	var mat := ShaderMaterial.new()
	mat.shader = MATERIAL
	mat.render_priority = 8
	malla.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = malla
	multimesh.instance_count = LIMITE
	multimesh.visible_instance_count = 0


func emitir(punto: Vector3, entrada: Vector3, intensidad: float, ancho: float, tinte := 0.0, periferia := Vector4.ZERO) -> void:
	var cantidad := mini(roundi(10 + 62.0 * intensidad), LIMITE - _gotas.size())
	if cantidad <= 0:
		return
	var lateral := Vector3(entrada.x, 0.0, entrada.z).limit_length(10.0)
	var subida := clampf(entrada.length() * 0.52 + 2.0, 2.1, 11.6)
	var corona := randf() * TAU
	for i in cantidad:
		var franja := float(i) / cantidad
		var angulo := corona + franja * TAU + randf_range(-0.13, 0.13)
		var radial := Vector3(cos(angulo), 0.0, sin(angulo))
		var chorro := i % 5 == 0 and intensidad > 0.4
		if chorro:
			radial = Vector3(cos(angulo + 0.12), 0.0, sin(angulo + 0.12))
		var gota := Gota.new()
		var distancia := randf_range(0.18, 0.89)
		gota.posicion = punto + radial * ancho * distancia + Vector3.UP * randf_range(0.035, 0.105)
		gota.anterior = gota.posicion
		var borde_x := periferia.x if radial.x > 0.0 else periferia.y
		var borde_z := periferia.z if radial.z > 0.0 else periferia.w
		var borde := lerpf(borde_z, borde_x, radial.x * radial.x)
		gota.tinte = lerpf(tinte, borde, distancia)
		gota.nivel = punto.y
		gota.sobre_agua = true
		gota.velocidad = lateral * randf_range(0.10, 0.36)
		gota.velocidad += radial * randf_range(1.7, 5.3) * (0.53 + intensidad * 0.87)
		gota.velocidad.y = subida * (randf_range(1.12, 1.57) if chorro else randf_range(0.27, 0.88))
		gota.radio = randf_range(0.049, 0.109) * (0.45 + intensidad * 0.82)
		if chorro:
			gota.radio *= 1.68
			gota.alargamiento = 2.1
		_gotas.append(gota)


func gotear(punto: Vector3, impulso: Vector3, humedad: float, origen: RID) -> void:
	if _gotas.size() >= LIMITE:
		return
	var gota := Gota.new()
	gota.posicion = punto
	gota.anterior = punto
	gota.velocidad = impulso.limit_length(10.0) * 0.28 + Vector3(randf_range(-0.23, 0.23), -0.52, randf_range(-0.23, 0.23))
	gota.radio = lerpf(0.034, 0.069, humedad) * randf_range(0.76, 1.12)
	gota.alargamiento = 1.50
	gota.ropa = true
	gota.origen_rid = origen
	_gotas.append(gota)


func avanzar(dt: float, agua: Node) -> void:
	var g: Vector3 = Vector3.DOWN * agua.GRAVEDAD
	for i in range(_gotas.size() - 1, -1, -1):
		var gota := _gotas[i]
		gota.vida += dt
		gota.anterior = gota.posicion
		gota.posicion += (gota.velocidad + 0.5 * g * dt) * dt
		gota.velocidad = (gota.velocidad + g * dt) * exp(-dt * 0.94)
		var dentro: bool = agua.contiene_xz(gota.posicion)
		if gota.vida > 1.3 or (not dentro and not gota.ropa):
			_gotas.remove_at(i)
			continue
		# Las salpicaduras grandes y el goteo de la ropa chocan con cuerpos sólidos.
		if gota.ropa or gota.radio >= 0.10:
			_rayo.from = gota.anterior
			_rayo.to = gota.posicion
			_rayo.collision_mask = 1 | ObjetoDinamico.CAPA | Ragdoll.CAPA
			_rayo.exclude = [gota.origen_rid] if gota.ropa else []
			if not get_world_3d().direct_space_state.intersect_ray(_rayo).is_empty():
				_gotas.remove_at(i)
				continue
		gota.sobre_agua = dentro
		if dentro:
			gota.nivel = agua.altura_en(gota.posicion)
		if dentro and gota.velocidad.y < 0.0 and gota.posicion.y <= gota.nivel:
			if not gota.ropa:
				agua.retorno_gota(gota.posicion, gota.velocidad.y, gota.radio)
			_gotas.remove_at(i)


func dibujar(inmersion := 0.0) -> void:
	visible = inmersion < 0.43 and not _gotas.is_empty()
	if not visible:
		multimesh.visible_instance_count = 0
		return
	if multimesh.visible_instance_count != _gotas.size():
		multimesh.visible_instance_count = _gotas.size()
	var fraccion := Engine.get_physics_interpolation_fraction() if get_tree().physics_interpolation else 1.0
	for i in _gotas.size():
		var gota := _gotas[i]
		var direccion := gota.velocidad.normalized() if not gota.velocidad.is_zero_approx() else Vector3.DOWN
		var eje := Basis.looking_at(direccion, Vector3.RIGHT if absf(direccion.y) > 0.95 else Vector3.UP)
		var estiramiento := clampf(gota.velocidad.length() * 0.23, 1.0, 3.1)
		estiramiento *= lerpf(gota.alargamiento, 1.0, smoothstep(0.09, 0.42, gota.vida))
		var ancho := gota.radio * (0.66 if gota.alargamiento > 1.6 else 0.86)
		var escala := Vector3(ancho, ancho, minf(0.39, estiramiento * ancho))
		var posicion := gota.anterior.lerp(gota.posicion, fraccion)
		multimesh.set_instance_transform(i, Transform3D(eje.scaled_local(escala), posicion))
		multimesh.set_instance_custom_data(i, Color(gota.nivel, float(gota.sobre_agua), gota.tinte, 0.0))
