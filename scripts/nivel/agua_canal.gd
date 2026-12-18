extends Area3D
## El plano y los efectos físicos muestrean las mismas ondas en studs.
const SUPERFICIE := preload("res://scripts/nivel/agua_canal.gdshader")
const GRAVEDAD: float = preload("res://scripts/config/zconfig.gd").WORLD.Gravity
const ANCHO := 34.0
const LARGO := 320.0
const CORRIENTE := Vector2(0.07, -0.98)
const RASTROS := 12
const DURACION_RASTRO := 2.0
const TRAMOS := 8
const CORRIENTE_3D := Vector3(CORRIENTE.x, 0.0, CORRIENTE.y)
# Dirección (radianes), amplitud, longitud de onda y velocidad angular.
const ONDAS := [
	Vector4(1.29, 0.055, 7.8, 0.0), Vector4(2.07, 0.030, 4.15, 0.0),
	Vector4(-1.21, 0.018, 2.36, 0.0), Vector4(0.70, 0.011, 1.36, 0.0)
]

var _t := 0.0
var _ondas := PackedVector4Array()
var _rastros := PackedVector4Array()
var _indice := 0
var _contactos := {}
var _cuerpos: Array[PhysicsBody3D] = []
var _proxima_limpieza := 0.0
var _actualizar_rastros := true
var _calidad := -1
var _proxima_salpicadura := 0.0
var _material: ShaderMaterial


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 4 | Ragdoll.CAPA
	monitorable = false
	body_entered.connect(_entrar)
	body_exited.connect(_salir)
	var volumen := BoxShape3D.new()
	volumen.size = Vector3(ANCHO, 3.5, LARGO)
	var col := CollisionShape3D.new()
	col.shape = volumen
	col.position.y = -0.7
	add_child(col)
	_material = ShaderMaterial.new()
	_material.shader = SUPERFICIE
	for onda: Vector4 in ONDAS:
		var direccion := Vector2.from_angle(onda.x)
		var k := TAU / onda.z
		var velocidad := sqrt(GRAVEDAD * k) + direccion.dot(CORRIENTE) * k
		_ondas.append(Vector4(direccion.x * k, direccion.y * k, onda.y, velocidad))
	_rastros.resize(RASTROS)
	for i in RASTROS:
		_rastros[i] = Vector4(0, 0, -20, 0)
	_material.set_shader_parameter("ondas", _ondas)
	_material.set_shader_parameter("rastros", _rastros)
	_material.set_shader_parameter("canal", Vector4(global_position.x, global_position.z, ANCHO * 0.5, LARGO * 0.5))
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	# Bordes compartidos y coordenadas mundiales aseguran continuidad entre tramos.
	var longitud := LARGO / TRAMOS
	var plano := PlaneMesh.new()
	plano.size = Vector2(ANCHO, longitud)
	plano.subdivide_width = 47
	plano.subdivide_depth = 31
	for i in TRAMOS:
		var visual := MeshInstance3D.new()
		visual.mesh = plano
		visual.position.z = -LARGO * 0.5 + longitud * (i + 0.5)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.extra_cull_margin = 0.25
		visual.material_override = _material
		add_child(visual)


func altura_en(posicion_mundo: Vector3) -> float:
	var p := Vector2(posicion_mundo.x, posicion_mundo.z)
	var altura := global_position.y
	for onda in _ondas:
		altura += onda.z * sin(p.dot(Vector2(onda.x, onda.y)) - _t * onda.w)
	return altura


func _entrar(cuerpo: Node3D) -> void:
	if cuerpo is Jugador or cuerpo is Zombi or cuerpo is Moto or cuerpo is RigidBody3D:
		_cuerpos.append(cuerpo as PhysicsBody3D)


func _salir(cuerpo: Node3D) -> void:
	if not _cuerpos.has(cuerpo):
		return
	_cuerpos.erase(cuerpo)
	_contactos.erase(cuerpo.get_instance_id())
	if cuerpo is Jugador or cuerpo is Zombi or cuerpo is Moto:
		cuerpo.profundidad_agua = 0.0


func _physics_process(dt: float) -> void:
	_t += dt
	for cuerpo in _cuerpos:
		if not is_instance_valid(cuerpo):
			continue
		if cuerpo is RigidBody3D:
			_paso_rigido(cuerpo as RigidBody3D)
			continue
		var pies := cuerpo.global_position
		var velocidad: Vector3 = cuerpo.velocity
		if cuerpo is Jugador:
			pies.y -= cuerpo.center_cur
			velocidad = cuerpo.vel_real
		elif cuerpo is Zombi:
			pies.y -= Zombi.CENTRO
		elif cuerpo is Moto:
			velocidad = cuerpo.vel_mundo()
		var profundidad := clampf(altura_en(pies) - pies.y, 0.0, 1.8)
		cuerpo.profundidad_agua = lerpf(cuerpo.profundidad_agua, profundidad, 1.0 - exp(-dt * 16.0))
		if cuerpo.profundidad_agua > 0.12:
			_registrar_rastro(cuerpo, Rbx.flat(velocidad).length(), cuerpo.profundidad_agua)


func _paso_rigido(cuerpo: RigidBody3D) -> void:
	var profundidad := altura_en(cuerpo.global_position) - cuerpo.global_position.y
	var es_moto := cuerpo.name == &"MotoFisica"
	if cuerpo.freeze or profundidad < -0.23 or (es_moto and cuerpo.sleeping):
		return
	var inmersion := smoothstep(-0.23, 0.55, profundidad)
	var empuje := 0.40 if es_moto else 1.18
	var velocidad := cuerpo.linear_velocity
	var relativa := CORRIENTE_3D - velocidad
	var arrastre := 3.2 + minf(relativa.length() * 0.44, 7.5)
	var fuerza := relativa * arrastre + Vector3.UP * GRAVEDAD * empuje
	cuerpo.apply_central_force(fuerza * (cuerpo.mass * inmersion))
	cuerpo.apply_torque(-cuerpo.angular_velocity * (cuerpo.mass * 0.8 * inmersion))
	_registrar_rastro(cuerpo, maxf(Rbx.flat(velocidad).length(), -velocidad.y * 0.85), profundidad)


func _process(_dt: float) -> void:
	var reloj_visual := _t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	_material.set_shader_parameter("reloj", reloj_visual)
	if _calidad != Opciones.calidad:
		_calidad = clampi(Opciones.calidad, 0, 2)
		_material.set_shader_parameter("pasos_reflejo", [0, 5, 9][_calidad])
	if not _actualizar_rastros and reloj_visual < _proxima_limpieza:
		return
	var activos := PackedVector4Array()
	_proxima_limpieza = INF
	for rastro in _rastros:
		var caduca := rastro.z + DURACION_RASTRO
		if caduca > reloj_visual:
			activos.append(rastro)
			_proxima_limpieza = minf(_proxima_limpieza, caduca)
	_material.set_shader_parameter("rastros_activos", activos.size())
	activos.resize(RASTROS)
	_material.set_shader_parameter("rastros", activos)
	_actualizar_rastros = false


func _registrar_rastro(cuerpo: Node3D, velocidad: float, profundidad: float) -> void:
	if velocidad < 2.1 or not is_processing():
		return
	var id := cuerpo.get_instance_id()
	if _t - float(_contactos.get(id, -1.0)) < 0.24:
		return
	_contactos[id] = _t
	var punto := cuerpo.global_position
	var intensidad := clampf(velocidad * 0.07, 0.17, 1.0) * smoothstep(-0.20, 0.33, profundidad)
	_rastros[_indice] = Vector4(punto.x, punto.z, _t, intensidad)
	_indice = (_indice + 1) % RASTROS
	_actualizar_rastros = true
	if intensidad >= 0.28 and _t >= _proxima_salpicadura:
		var camara := get_viewport().get_camera_3d()
		if camara != null and camara.global_position.distance_squared_to(punto) < 55.0 * 55.0:
			punto.y = altura_en(punto) + 0.055
			_proxima_salpicadura = _t + 0.07
			Efectos.burst.call_deferred(self, punto, Vector3.UP, Color("9cb5b0"),
				3 + roundi(intensidad * 5.0), lerpf(2.5, 6.5, intensidad), 0.16, 0.32, GRAVEDAD)
