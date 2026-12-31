extends MeshInstance3D
## Lámina sobre un plano de apoyo. Cada celda guarda volumen proporcional a
## diámetro³. La textura solo representa ese volumen, nunca alimenta la física.
const GRUPO := &"peliculas_sangre"
const MAXIMAS := 24
const POR_PASO := 36
const LADO := 25
const MEDIO := 12
const PASO := 0.122
# Un texel de margen por lado copia el espesor de la parcela contigua.
const INTERIOR := LADO - 2
const ANCHO := PASO * INTERIOR
const INTERVALO := 1.0 / 15.0
const UMBRAL := 0.00016
const VECINOS := [-1, 1, -LADO, LADO]
const SHADER := preload("res://scripts/fisica/pelicula_sangre.gdshader")
var masa := PackedFloat32Array()
var _delta := PackedFloat32Array()
var _apoyo := PackedByteArray()
var _activas: Dictionary[int, bool] = {}
var _cambios: Dictionary[int, bool] = {}
var _imagen := Image.create_empty(LADO, LADO, false, Image.FORMAT_R8)
var _mapa: ImageTexture
var _material := ShaderMaterial.new()
var _rayo := PhysicsRayQueryParameters3D.new()
var _reloj := 0.0
var edad := 0.0
var _vencimiento: Tween
var _normal: Vector3
var _agua: Node
static var _cuadro := -1
static var _consultas := 0


static func verter(suelo: StaticBody3D, punto: Vector3, normal: Vector3, volumen: float, agua: Node, velocidad := Vector3.ZERO) -> bool:
	var capa := _parcela(suelo, punto, normal, agua)
	if capa == null:
		return false
	capa._depositar(punto, volumen, velocidad)
	return true


static func _parcela(suelo: StaticBody3D, punto: Vector3, normal: Vector3, agua: Node, crear := true) -> MeshInstance3D:
	var capas := suelo.get_tree().get_nodes_in_group(GRUPO)
	var centro := punto
	var antigua: Node
	var mayor := 4.0
	for capa in capas:
		if crear and capas.size() >= MAXIMAS and not capa.is_physics_processing():
			var vida: float = capa._vencimiento.get_total_elapsed_time()
			if vida > mayor:
				antigua = capa
				mayor = vida
		if capa.get_parent() != suelo or normal.dot(capa._normal) < 0.999:
			continue
		var local: Vector3 = capa.to_local(punto)
		if absf(local.y + 0.006) > 0.018:
			continue
		# Un único origen para todo el plano, incluso con impactos muy separados.
		var x := floori(local.x / ANCHO + 0.5)
		var z := floori(local.z / ANCHO + 0.5)
		if x == 0 and z == 0:
			return capa
		centro = capa.to_global(Vector3(x * ANCHO, -0.006, z * ANCHO))
		normal = capa._normal
	if not crear:
		return null
	if capas.size() >= MAXIMAS:
		if antigua == null:
			return null
		antigua.remove_from_group(GRUPO)
		antigua.queue_free()
	var nueva := new()
	suelo.add_child(nueva)
	nueva._preparar(centro, normal, agua)
	return nueva


func _preparar(punto: Vector3, normal: Vector3, agua: Node) -> void:
	add_to_group(GRUPO)
	_normal = normal
	_agua = agua
	var x := normal.cross(Vector3.BACK).normalized()
	global_transform = Transform3D(Basis(x, normal, x.cross(normal)), punto + normal * 0.006)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	masa.resize(LADO * LADO)
	_delta.resize(masa.size())
	_apoyo.resize(masa.size())
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE * ANCHO
	mesh = plano
	_mapa = ImageTexture.create_from_image(_imagen)
	_material.shader = SHADER
	_material.set_shader_parameter("espesor", _mapa)
	_material.set_shader_parameter("origen", Vector2(punto.dot(x), punto.dot(x.cross(normal))) / PASO)
	material_override = _material
	_rayo.collision_mask = 1
	# Desfasar para no actualizar todas las texturas al mismo tiempo.
	_reloj = (get_index() % 4) * INTERVALO * 0.25


func _indice(local: Vector3) -> int:
	return clampi(MEDIO + floori(local.x / PASO + 0.5), 1, INTERIOR) + clampi(MEDIO + floori(local.z / PASO + 0.5), 1, INTERIOR) * LADO


func _depositar(punto: Vector3, volumen: float, velocidad: Vector3) -> void:
	var local := to_local(punto)
	var i := _indice(local)
	_activas[i] = true
	_cambios[i] = true
	_apoyo[i] = 1
	# El momento tangencial reparte la misma masa a lo largo de la trayectoria.
	var tangente := global_basis.inverse() * velocidad.slide(_normal)
	var pasos := mini(4, floori(tangente.length() / 2.5))
	if pasos > 0:
		var avance := tangente.normalized() * PASO
		for k in range(1, pasos + 1):
			var destino := local + avance * k
			var receptor: MeshInstance3D = self
			if maxf(absf(destino.x), absf(destino.z)) >= ANCHO * 0.5:
				var mundo := to_global(destino)
				receptor = _parcela(get_parent(), mundo, _normal, _agua)
				if receptor == null:
					break
				destino = receptor.to_local(mundo)
				if receptor._vencimiento == null or not receptor.is_physics_processing():
					receptor._reactivar()
			var j: int = receptor._indice(destino)
			if not receptor._permite(j):
				break
			var parte := volumen * 0.23
			receptor.masa[j] += parte
			volumen -= parte
			receptor._activas[j] = true
			receptor._cambios[j] = true
	masa[i] += volumen
	_reactivar()


func _reactivar() -> void:
	edad = 0.0
	set_physics_process(true)
	if _vencimiento != null:
		_vencimiento.kill()
	_vencimiento = create_tween()
	_material.set_shader_parameter("secado", 0.0)
	_vencimiento.tween_interval(2.0)
	_vencimiento.tween_method(_secar, 0.0, 1.0, 31.0)
	_vencimiento.tween_interval(16.0)
	_vencimiento.tween_callback(queue_free)


func _secar(t: float) -> void:
	_material.set_shader_parameter("secado", t)


func _permite(i: int) -> bool:
	if _apoyo[i] != 0:
		return _apoyo[i] == 1
	@warning_ignore("integer_division")
	var z := i / LADO
	var x := i % LADO
	if x == 0 or x == LADO - 1 or z == 0 or z == LADO - 1:
		_apoyo[i] = 2
		return false
	var cuadro := Engine.get_physics_frames()
	if cuadro != _cuadro:
		_cuadro = cuadro
		_consultas = 0
	if _consultas >= 36:
		return false
	_consultas += 1
	var punto := to_global(Vector3(x - MEDIO, 0, z - MEDIO) * PASO)
	_rayo.from = punto + _normal * 0.085
	_rayo.to = punto - _normal * 0.036
	_rayo.hit_from_inside = true
	var r := get_world_3d().direct_space_state.intersect_ray(_rayo)
	var valido: bool = r.get("collider") == get_parent() and _normal.dot(r.normal) > 0.998 and absf(_normal.dot(punto - r.position)) < 0.018
	_apoyo[i] = 1 if valido else 2
	return valido


func _borde(i: int) -> bool:
	return i < LADO or i >= LADO * (LADO - 1) or i % LADO == 0 or i % LADO == LADO - 1


@warning_ignore("integer_division")
func _pos(i: int) -> Vector3:
	return to_global(Vector3(i % LADO - MEDIO, 0, i / LADO - MEDIO) * PASO) - _normal * 0.006


# Intercambio entre parcelas sin duplicar volumen en los texeles de margen.
func _cruzar(i: int, j: int, disponible: float, fluidez: float) -> void:
	var punto := _pos(j)
	var otra := _parcela(get_parent(), punto, _normal, _agua, disponible > UMBRAL * 2.0)
	if otra == null or otra == self:
		return
	var k: int = otra._indice(otra.to_local(punto))
	if otra._vencimiento == null:
		otra._reactivar()
	var flujo: float = (disponible - otra.masa[k]) * fluidez
	if flujo < 0.000002:
		return
	if not otra._permite(k):
		if otra._apoyo[k] == 0:
			_activas[i] = true
		return
	if not otra.is_physics_processing():
		otra._reactivar()
	_delta[i] -= flujo
	_cambios[i] = true
	_activas[i] = true
	otra.masa[k] += flujo
	otra._activas[k] = true
	otra._cambios[k] = true


var _actualizar_mapa := false


@warning_ignore("integer_division")
func _pintar(i: int) -> void:
	# Compresión suave para conservar el relieve de los depósitos gruesos.
	var color := Color(1.0 - exp(-masa[i] * 2450.0), 0, 0)
	var x := i % LADO
	var z := i / LADO
	_imagen.set_pixel(x, z, color)
	if x != 1 and x != INTERIOR and z != 1 and z != INTERIOR:
		return
	for dx in ([-1, 0] if x == 1 else ([0, 1] if x == INTERIOR else [0])):
		for dz in ([-1, 0] if z == 1 else ([0, 1] if z == INTERIOR else [0])):
			if dx == 0 and dz == 0:
				continue
			var otra := _parcela(get_parent(), _pos(i + dx + dz * LADO), _normal, _agua, false)
			if otra != null and otra != self:
				otra._imagen.set_pixel(x - dx * INTERIOR, z - dz * INTERIOR, color)
				otra._actualizar_mapa = true
				otra.set_physics_process(true)


func _physics_process(dt: float) -> void:
	edad += dt
	_reloj += dt
	if _reloj < INTERVALO:
		return
	_reloj -= INTERVALO
	# Flujo por diferencia de espesor, con tensión superficial y viscosidad.
	# Doble búfer para que el orden de visita no favorezca una dirección.
	var fluidez := 0.205 * (1.0 - smoothstep(0.45, 2.6, edad))
	# Cola rotativa. Una ráfaga no debe resolver cientos de celdas en un cuadro.
	var tanda := PackedInt32Array()
	for i in _activas:
		tanda.append(i)
		if tanda.size() >= POR_PASO:
			break
	for i in tanda:
		_activas.erase(i)
	for i in tanda:
		var disponible := masa[i] - UMBRAL
		if disponible <= 0.000005:
			continue
		for paso: int in VECINOS:
			var j := i + paso
			if _borde(j):
				_cruzar(i, j, disponible, fluidez)
				continue
			var exceso := disponible - masa[j]
			if exceso <= 0.000005 or _apoyo[j] == 2:
				continue
			if _apoyo[j] == 0 and not _permite(j):
				if _apoyo[j] == 0:
					_activas[i] = true # Reintentar cuando se renueve el presupuesto de rayos.
				continue
			var flujo := exceso * fluidez
			_delta[i] -= flujo
			_delta[j] += flujo
			_cambios[i] = true
			_cambios[j] = true
			_activas[i] = true
			_activas[j] = true
	if not _cambios.is_empty():
		for i in _cambios:
			masa[i] += _delta[i]
			_delta[i] = 0.0
			_pintar(i)
		_actualizar_mapa = true
		_cambios.clear()
	if _actualizar_mapa:
		_mapa.update(_imagen)
		_actualizar_mapa = false
	if is_instance_valid(_agua) and _agua.contiene(global_position):
		var total := 0.0
		for v in masa:
			total += v
		_agua.disolver_sangre(global_position, total * 13.0)
		remove_from_group(GRUPO)
		queue_free()
		return
	if edad >= 2.55 or _activas.is_empty():
		set_physics_process(false)


## Transferir una fracción a una suela o neumático sin crear otra fuente.
func recoger(punto: Vector3) -> float:
	var local := to_local(punto)
	if absf(local.y) > 0.15 or maxf(absf(local.x), absf(local.z)) >= ANCHO * 0.5 + PASO:
		return 0.0
	var i := MEDIO + roundi(local.x / PASO) + (MEDIO + roundi(local.z / PASO)) * LADO
	var recogida := 0.0
	var humedad := 1.0 - float(_material.get_shader_parameter("secado"))
	for paso in [0, -1, 1, -LADO, LADO, LADO + 1, LADO - 1, -LADO + 1, -LADO - 1]:
		var j: int = i + paso
		if _borde(j) or absi(j % LADO - i % LADO) > 1:
			continue
		var parte := minf(masa[j] * 0.31, 0.00010) * humedad
		masa[j] -= parte
		if parte > 0:
			_cambios[j] = true
			for vecino: int in VECINOS:
				if masa[j + vecino] > UMBRAL:
					_activas[j + vecino] = true
		recogida += parte
	if recogida > 0:
		set_physics_process(true)
	return recogida
