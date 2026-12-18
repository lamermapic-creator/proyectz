extends Area3D
## El plano y los efectos físicos muestrean las mismas ondas en studs.
const SUPERFICIE := preload("res://scripts/nivel/agua_canal.gdshader")
const GRAVEDAD: float = preload("res://scripts/config/zconfig.gd").WORLD.Gravity
const ANCHO := 34.0
const LARGO := 320.0
const CORRIENTE := Vector2(0.07, -0.98)
const RASTROS := 12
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
var _material: ShaderMaterial


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 4 | Ragdoll.CAPA
	monitorable = false
	body_exited.connect(_salir)
	var volumen := BoxShape3D.new()
	volumen.size = Vector3(ANCHO, 3.5, LARGO)
	var col := CollisionShape3D.new()
	col.shape = volumen
	col.position.y = -0.7
	add_child(col)
	var plano := PlaneMesh.new()
	plano.size = Vector2(ANCHO, LARGO)
	plano.subdivide_width = 72
	plano.subdivide_depth = 380
	var visual := MeshInstance3D.new()
	visual.mesh = plano
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.extra_cull_margin = 0.3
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
	visual.material_override = _material
	add_child(visual)


func altura_en(posicion_mundo: Vector3) -> float:
	var p := Vector2(posicion_mundo.x, posicion_mundo.z)
	var altura := global_position.y
	for onda in _ondas:
		altura += onda.z * sin(p.dot(Vector2(onda.x, onda.y)) - _t * onda.w)
	return altura


func _salir(cuerpo: Node3D) -> void:
	_contactos.erase(cuerpo.get_instance_id())
	if "profundidad_agua" in cuerpo:
		cuerpo.profundidad_agua = 0.0


func _physics_process(dt: float) -> void:
	_t += dt
	for cuerpo in get_overlapping_bodies():
		if cuerpo is RigidBody3D:
			var rigido := cuerpo as RigidBody3D
			var profundidad := altura_en(rigido.global_position) - rigido.global_position.y
			if rigido.freeze or profundidad < -0.23:
				continue
			var inmersion := smoothstep(-0.23, 0.55, profundidad)
			var empuje := 0.40 if rigido.name == &"MotoFisica" else 1.18
			var corriente := Vector3(CORRIENTE.x, 0, CORRIENTE.y)
			var fuerza := (corriente - rigido.linear_velocity) * 3.2
			fuerza += Vector3.UP * GRAVEDAD * empuje
			rigido.apply_central_force(fuerza * (rigido.mass * inmersion))
			rigido.apply_torque(-rigido.angular_velocity * (rigido.mass * 0.8 * inmersion))
			_registrar_rastro(rigido, rigido.linear_velocity.length(), profundidad)
		elif "profundidad_agua" in cuerpo:
			var pies := cuerpo.global_position
			if cuerpo is Jugador:
				pies.y -= cuerpo.center_cur
			elif cuerpo is Zombi:
				pies.y -= Zombi.CENTRO
			var cubierto := maxf(0.0, altura_en(pies) - pies.y)
			cuerpo.profundidad_agua = cubierto
			if cubierto > 0.12:
				var velocidad: Vector3 = cuerpo.velocity
				if cuerpo is Jugador:
					velocidad = cuerpo.vel_real
				elif cuerpo is Moto:
					velocidad = cuerpo.vel_mundo()
				_registrar_rastro(cuerpo, velocidad.length(), cubierto)


func _process(_dt: float) -> void:
	_material.set_shader_parameter("reloj", _t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time())
	_material.set_shader_parameter("reflejos", Opciones.calidad > 0)


func _registrar_rastro(cuerpo: Node3D, velocidad: float, profundidad: float) -> void:
	if velocidad < 2.1:
		return
	var id := cuerpo.get_instance_id()
	if _t - float(_contactos.get(id, -1.0)) < 0.24:
		return
	_contactos[id] = _t
	var punto := cuerpo.global_position
	var intensidad := clampf(velocidad * 0.07, 0.17, 1.0) * smoothstep(-0.20, 0.33, profundidad)
	_rastros[_indice] = Vector4(punto.x, punto.z, _t, intensidad)
	_indice = (_indice + 1) % RASTROS
	_material.set_shader_parameter("rastros", _rastros)
	if intensidad >= 0.28 and DisplayServer.get_name() != "headless":
		var camara := get_viewport().get_camera_3d()
		if camara != null and camara.global_position.distance_squared_to(punto) < 55.0 * 55.0:
			punto.y = altura_en(punto) + 0.055
			Efectos.burst(self, punto, Vector3.UP, Color("9cb5b0"), 3 + roundi(intensidad * 5.0),
				lerpf(2.5, 6.5, intensidad), 0.16, 0.32, GRAVEDAD)
