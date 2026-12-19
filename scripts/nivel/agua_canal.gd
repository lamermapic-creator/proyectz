extends Area3D
## El plano y los efectos físicos muestrean las mismas ondas en studs.
const SUPERFICIE := preload("res://scripts/nivel/agua_canal.gdshader")
const GRAVEDAD: float = preload("res://scripts/config/zconfig.gd").WORLD.Gravity
const VISTA_SUMERGIDA := preload("res://scripts/nivel/vista_sumergida.gdshader")
const GRUPO := &"volumen_agua"
const MAX_TINTES := 8
const VIDA_TINTE := 13.0
const ANCHO := 34.0
const LARGO := 320.0
const CORRIENTE := Vector2(0.024, -0.34)
const RASTROS := 12
const DURACION_RASTRO := 2.0
const TRAMOS := 8
const CORRIENTE_3D := Vector3(CORRIENTE.x, 0.0, CORRIENTE.y)
# Dirección (radianes), amplitud, longitud de onda y velocidad angular.
const ONDAS := [
	Vector4(1.29, 0.030, 9.4, 0.0), Vector4(2.07, 0.018, 5.45, 0.0),
	Vector4(-1.21, 0.008, 3.46, 0.0), Vector4(0.70, 0.004, 1.96, 0.0)
]

var _t := 0.0
var _ondas := PackedVector4Array()
var _rastros := PackedVector4Array()
var _indice := 0
var _contactos := {}
var _sumergidos := {}
var _cuerpos: Array[PhysicsBody3D] = []
var _proxima_limpieza := 0.0
var _actualizar_rastros := true
var _calidad := -1
var _proxima_salpicadura := 0.0
var _material: ShaderMaterial
var _material_sumergido: ShaderMaterial
var _pantalla_sumergida: MeshInstance3D
var _mezcla_sumergida := 0.0
var _tintes: Array[Vector4] = []
var _masas_tinte := PackedFloat32Array()
var _subida_tintes := false


func _ready() -> void:
	add_to_group(GRUPO)
	collision_layer = 0
	collision_mask = 1 | 4 | Ragdoll.CAPA | Efectos.CAPA_CASQUILLOS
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
	_material_sumergido = ShaderMaterial.new()
	_material_sumergido.shader = VISTA_SUMERGIDA
	_material_sumergido.render_priority = 25
	var pantalla := QuadMesh.new()
	pantalla.size = Vector2(2.0, 2.0)
	_pantalla_sumergida = MeshInstance3D.new()
	_pantalla_sumergida.mesh = pantalla
	_pantalla_sumergida.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pantalla_sumergida.material_override = _material_sumergido
	_pantalla_sumergida.extra_cull_margin = 1000.0
	_pantalla_sumergida.hide()
	add_child(_pantalla_sumergida)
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


func contiene_xz(punto: Vector3) -> bool:
	var centro := global_position
	return absf(punto.x - centro.x) <= ANCHO * 0.5 and absf(punto.z - centro.z) <= LARGO * 0.5


func contiene(punto: Vector3) -> bool:
	return contiene_xz(punto) and punto.y >= global_position.y - 1.8 and punto.y <= altura_en(punto)


## Primer cruce con la superficie o la ribera, incluso si el tramo termina fuera del cauce.
func entrada_gota(desde: Vector3, hasta: Vector3) -> float:
	if contiene(desde):
		return 0.0
	var delta := hasta - desde
	var centro := global_position
	var margen := Vector3(ANCHO * 0.5, 0.0, LARGO * 0.5)
	var minimo := centro - margen + Vector3.DOWN * 1.8
	var maximo := centro + margen + Vector3.UP * 0.061
	var entrada := 0.0
	var salida := 1.0
	for eje in 3:
		if absf(delta[eje]) < 0.000001:
			if desde[eje] < minimo[eje] or desde[eje] > maximo[eje]:
				return -1.0
			continue
		var a := (minimo[eje] - desde[eje]) / delta[eje]
		var b := (maximo[eje] - desde[eje]) / delta[eje]
		entrada = maxf(entrada, minf(a, b))
		salida = minf(salida, maxf(a, b))
		if entrada > salida:
			return -1.0
	var inicio := desde.lerp(hasta, entrada)
	if inicio.y <= altura_en(inicio):
		return entrada
	var fin := desde.lerp(hasta, salida)
	if fin.y > altura_en(fin):
		return -1.0
	for paso in 8:
		var mitad := (entrada + salida) * 0.5
		var punto := desde.lerp(hasta, mitad)
		if punto.y > altura_en(punto):
			entrada = mitad
		else:
			salida = mitad
	return salida


## Los disparos del juego se resuelven con un rayo corto y una pérdida de energía en el agua.
func alcance_sumergido(perdigones: bool) -> float:
	return 0.55 if perdigones else 1.35


func impacto_agua(punto: Vector3, velocidad: Vector3, intensidad: float) -> void:
	if not is_processing() or intensidad < 0.045:
		return
	punto.y = altura_en(punto)
	_agregar_rastro(punto, -intensidad)
	if intensidad >= 0.06 and _t >= _proxima_salpicadura:
		var camara := get_viewport().get_camera_3d()
		if camara != null and camara.global_position.distance_squared_to(punto) < 3025.0:
			_proxima_salpicadura = _t + 0.065
			Efectos.sonido.call_deferred(self, "Splash", punto, intensidad * 0.68, lerpf(1.55, 0.82, intensidad))
			if intensidad < 0.25:
				return
			var direccion := (Vector3.UP + Rbx.flat(velocidad).limit_length(6.0) * 0.095).normalized()
			Efectos.burst.call_deferred(self, punto + Vector3.UP * 0.045, direccion, Color("a8baba"),
				4 + roundi(intensidad * 12.0), lerpf(2.8, 8.5, intensidad), lerpf(0.12, 0.35, intensidad),
				lerpf(0.25, 0.54, intensidad), GRAVEDAD, true)


func _agregar_rastro(punto: Vector3, intensidad: float) -> void:
	_rastros[_indice] = Vector4(punto.x, punto.z, _t, intensidad)
	_indice = (_indice + 1) % RASTROS
	_actualizar_rastros = true


func disolver_sangre(punto: Vector3, cantidad: float) -> void:
	if cantidad <= 0.0 or not contiene_xz(punto):
		return
	punto.y = clampf(punto.y, global_position.y - 1.44, altura_en(punto) - 0.10)
	for i in range(_tintes.size() - 1, -1, -1):
		var previa := _tintes[i]
		if _t - previa.w > 0.32:
			break
		var centro := Vector3(previa.x, previa.y, previa.z)
		if centro.distance_squared_to(punto) < 1.35 * 1.35:
			var total := _masas_tinte[i] + cantidad
			centro = centro.lerp(punto, cantidad / total)
			_tintes[i] = Vector4(centro.x, centro.y, centro.z, previa.w)
			_masas_tinte[i] = total
			return
	if _tintes.size() == MAX_TINTES:
		_tintes.remove_at(0)
		_masas_tinte.remove_at(0)
	_tintes.append(Vector4(punto.x, punto.y, punto.z, _t))
	_masas_tinte.append(cantidad)


func _actualizar_vista_sumergida(dt: float) -> void:
	var camara := get_viewport().get_camera_3d()
	var nivel := global_position.y
	var objetivo := 0.0
	if camara != null:
		var ojo := camara.global_position
		nivel = altura_en(ojo)
		if contiene_xz(ojo) and ojo.y > nivel - 1.95:
			objetivo = smoothstep(-0.015, 0.12, nivel - ojo.y)
	_mezcla_sumergida = move_toward(_mezcla_sumergida, objetivo, dt * 11.0)
	_material.set_shader_parameter("vista_sumergida", _mezcla_sumergida)
	_pantalla_sumergida.visible = _mezcla_sumergida > 0.002
	if _pantalla_sumergida.visible:
		_material_sumergido.set_shader_parameter("nivel", nivel)
		_material_sumergido.set_shader_parameter("inmersion", _mezcla_sumergida)


func _publicar_tintes(reloj_visual: float) -> void:
	var centros := PackedVector4Array()
	var parametros := PackedVector4Array()
	for i in _tintes.size():
		var pluma := _tintes[i]
		var edad := maxf(0.0, reloj_visual - pluma.w)
		var radio := 0.26 + 0.29 * sqrt(edad) + 0.055 * edad
		var dilucion := 1.0 - smoothstep(3.0, VIDA_TINTE, edad)
		var densidad := _masas_tinte[i] * dilucion / (0.50 + 1.35 * radio * radio)
		var centro := Vector3(pluma.x, pluma.y, pluma.z) + CORRIENTE_3D * edad * 0.86
		centro.x = clampf(centro.x, global_position.x - ANCHO * 0.5 + 0.2, global_position.x + ANCHO * 0.5 - 0.2)
		centro.z = clampf(centro.z, global_position.z - LARGO * 0.5 + 0.2, global_position.z + LARGO * 0.5 - 0.2)
		centro.y = maxf(global_position.y - 1.34, centro.y - minf(0.26, edad * 0.052))
		centros.append(Vector4(centro.x, centro.y, centro.z, 0.0))
		parametros.append(Vector4(radio, densidad, edad * 0.88 + pluma.w, 1.0 + minf(0.80, edad * 0.11)))
	var cuenta := centros.size()
	centros.resize(MAX_TINTES)
	parametros.resize(MAX_TINTES)
	for material in [_material, _material_sumergido]:
		material.set_shader_parameter("tintes_activos", cuenta)
		material.set_shader_parameter("tintes", centros)
		material.set_shader_parameter("dispersion", parametros)
	_subida_tintes = cuenta > 0


func _entrar(cuerpo: Node3D) -> void:
	if cuerpo is Jugador or cuerpo is Zombi or cuerpo is Moto or cuerpo is RigidBody3D:
		_cuerpos.append(cuerpo as PhysicsBody3D)


func _salir(cuerpo: Node3D) -> void:
	if not _cuerpos.has(cuerpo):
		return
	_cuerpos.erase(cuerpo)
	_contactos.erase(cuerpo.get_instance_id())
	_sumergidos.erase(cuerpo.get_instance_id())
	if cuerpo is Jugador or cuerpo is Zombi or cuerpo is Moto:
		cuerpo.profundidad_agua = 0.0


func _physics_process(dt: float) -> void:
	_t += dt
	while not _tintes.is_empty() and _t - _tintes[0].w >= VIDA_TINTE:
		_tintes.remove_at(0)
		_masas_tinte.remove_at(0)
	for cuerpo in _cuerpos:
		if not is_instance_valid(cuerpo):
			continue
		if cuerpo is RigidBody3D:
			_paso_rigido(cuerpo as RigidBody3D, dt)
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


func _paso_rigido(cuerpo: RigidBody3D, dt: float) -> void:
	var punto := cuerpo.global_position
	var profundidad := altura_en(punto) - punto.y
	var es_moto := cuerpo.name == &"MotoFisica"
	if cuerpo.freeze or cuerpo.sleeping:
		return
	var radio := float(cuerpo.get_meta("radio_agua", 0.46 if es_moto else 0.25))
	var id := cuerpo.get_instance_id()
	if profundidad <= -radio or not contiene_xz(punto):
		_sumergidos.erase(id)
		return
	var inmersion := smoothstep(-radio, radio, profundidad)
	var empuje := float(cuerpo.get_meta("flotabilidad", 0.40 if es_moto else 1.18))
	var velocidad := cuerpo.linear_velocity
	var relativa := CORRIENTE_3D - velocidad
	var arrastre := float(cuerpo.get_meta("arrastre_agua", 4.0)) + relativa.length() * 0.65
	if not _sumergidos.has(id) and inmersion > 0.10:
		_sumergidos[id] = true
		if velocidad.y < -1.1:
			var intensidad := clampf(-velocidad.y * sqrt(cuerpo.mass) * 0.065, 0.06, 1.0)
			impacto_agua(punto, velocidad, intensidad)
			var freno := minf(0.52, intensidad * 0.58) * minf(1.0, inmersion * 2.0)
			cuerpo.apply_central_impulse(relativa * (cuerpo.mass * freno))
	# Integración exponencial para que el arrastre no invierta la velocidad al cruzar deprisa.
	var factor := (1.0 - exp(-arrastre * inmersion * dt)) / dt
	var fuerza := relativa * factor + Vector3.UP * GRAVEDAD * empuje * inmersion
	cuerpo.apply_central_force(fuerza * cuerpo.mass)
	cuerpo.apply_torque(-cuerpo.angular_velocity * (cuerpo.mass * radio * radio * 3.5 * inmersion))
	if radio > 0.10:
		_registrar_rastro(cuerpo, Rbx.flat(velocidad).length(), profundidad)


func _process(dt: float) -> void:
	var reloj_visual := _t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	_material.set_shader_parameter("reloj", reloj_visual)
	_actualizar_vista_sumergida(dt)
	if not _tintes.is_empty() or _subida_tintes:
		_publicar_tintes(reloj_visual)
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
	_agregar_rastro(punto, intensidad)
	if intensidad >= 0.28 and _t >= _proxima_salpicadura:
		var camara := get_viewport().get_camera_3d()
		if camara != null and camara.global_position.distance_squared_to(punto) < 55.0 * 55.0:
			punto.y = altura_en(punto) + 0.055
			_proxima_salpicadura = _t + 0.07
			Efectos.burst.call_deferred(self, punto, Vector3.UP, Color("9cb5b0"),
				3 + roundi(intensidad * 5.0), lerpf(2.5, 6.5, intensidad), 0.16, 0.32, GRAVEDAD)
