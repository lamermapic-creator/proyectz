extends Area3D
## El plano y los efectos físicos muestrean las mismas ondas en studs.
const SuperficieAgua := preload("res://scripts/nivel/superficie_agua.gd")
const RopaMojada := preload("res://scripts/nivel/ropa_mojada.gd")
const GotasCanal := preload("res://scripts/nivel/gotas_canal.gd")
const SUPERFICIE := preload("res://scripts/nivel/agua_canal.gdshader")
const GRAVEDAD: float = preload("res://scripts/config/zconfig.gd").WORLD.Gravity
const VISTA_SUMERGIDA := preload("res://scripts/nivel/vista_sumergida.gdshader")
const GRUPO := &"volumen_agua"
const MAX_TINTES := 8
const VIDA_TINTE := 13.0
@export var ancho_agua := 34.0
@export var largo_agua := 320.0
@export var corriente_agua := Vector2(0.024, -0.34)
@export var amplitud_agua := 1.0
const RASTROS := 8
const MAX_ESTELAS := 22
const VIDA_ESTELA := 2.45
const DURACION_RASTRO := 2.0
# Dirección (radianes), amplitud, longitud de onda y velocidad angular.
const ONDAS := [
	Vector4(1.29, 0.030, 9.4, 0.0), Vector4(2.07, 0.018, 5.45, 0.0),
	Vector4(-1.21, 0.008, 3.46, 0.0), Vector4(0.70, 0.004, 1.96, 0.0)
]

var _t := 0.0
var _superficie := SuperficieAgua.new()
var _revision_publicada := -1
var _pies_en_agua := {}
var _ropa_mojada := {}
var _corriente_mundo := Vector3.ZERO
var _ondas := PackedVector4Array()
var _rastros := PackedVector4Array()
var _indice := 0
var _contactos := {}
var _estelas: Array[Vector4] = []
var _perfiles_estela: Array[Vector4] = []
var _emisores := {}
var _estelas_publicadas := false
var _formas_contacto := {}
var _sumergidos := {}
var _cuerpos: Array[PhysicsBody3D] = []
var _proxima_limpieza := 0.0
var _actualizar_rastros := true
var _calidad := -1
var _proxima_salpicadura := 0.0
var _proximo_retorno := 0.0
var _proximo_rebote_sangre := 0.0
var _entradas := {}
var _gotas: GotasCanal
var _material: ShaderMaterial
var _material_sumergido: ShaderMaterial
var _pantalla_sumergida: MeshInstance3D
var _mezcla_sumergida := 0.0
var _tintes: Array[Vector4] = []
var _masas_tinte := PackedFloat32Array()
var _subida_tintes := false


func _ready() -> void:
	add_to_group(GRUPO)
	_corriente_mundo = Vector3(corriente_agua.x, 0.0, corriente_agua.y)
	_superficie.preparar(Vector2(global_position.x, global_position.z), Vector2(ancho_agua, largo_agua), corriente_agua)
	collision_layer = 0
	collision_mask = 1 | 4 | Ragdoll.CAPA | ObjetoDinamico.CAPA | ObjetoDinamico.RESTOS
	monitorable = false
	body_entered.connect(_entrar)
	body_exited.connect(_salir)
	var volumen := BoxShape3D.new()
	volumen.size = Vector3(ancho_agua, 3.5, largo_agua)
	var col := CollisionShape3D.new()
	col.shape = volumen
	col.position.y = -0.7
	add_child(col)
	_material = ShaderMaterial.new()
	_material.shader = SUPERFICIE
	for onda: Vector4 in ONDAS:
		var direccion := Vector2.from_angle(onda.x)
		var k := TAU / onda.z
		var velocidad := sqrt(GRAVEDAD * k) + direccion.dot(corriente_agua) * k
		_ondas.append(Vector4(direccion.x * k, direccion.y * k, onda.y * amplitud_agua, velocidad))
	_rastros.resize(RASTROS)
	for i in RASTROS:
		_rastros[i] = Vector4(0, 0, -20, 0)
	_material.set_shader_parameter("ondas", _ondas)
	_material.set_shader_parameter("corriente", corriente_agua)
	_material.set_shader_parameter("amplitud_ambiente", amplitud_agua)
	_material.set_shader_parameter("rastros", _rastros)
	_material.set_shader_parameter("canal", Vector4(global_position.x, global_position.z, ancho_agua * 0.5, largo_agua * 0.5))
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_gotas = GotasCanal.new()
	add_child(_gotas)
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
	var tramos := maxi(1, ceili(largo_agua / 40.0))
	var longitud := largo_agua / tramos
	var plano := PlaneMesh.new()
	plano.size = Vector2(ancho_agua, longitud)
	var espacio := 0.38 if tramos == 1 else 0.74
	plano.subdivide_width = ceili(ancho_agua / espacio) - 1
	plano.subdivide_depth = ceili(longitud / (espacio if tramos == 1 else 1.25)) - 1
	for i in tramos:
		var visual := MeshInstance3D.new()
		visual.mesh = plano
		visual.position.z = -largo_agua * 0.5 + longitud * (i + 0.5)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.extra_cull_margin = 0.25
		visual.material_override = _material
		add_child(visual)


func altura_en(posicion_mundo: Vector3) -> float:
	var p := Vector2(posicion_mundo.x, posicion_mundo.z)
	var altura := global_position.y
	for onda in _ondas:
		altura += onda.z * sin(p.dot(Vector2(onda.x, onda.y)) - _t * onda.w)
	return altura + clampf(_superficie.muestra(p), -0.18, 0.18)


func contiene_xz(punto: Vector3) -> bool:
	var centro := global_position
	return absf(punto.x - centro.x) <= ancho_agua * 0.5 and absf(punto.z - centro.z) <= largo_agua * 0.5


func contiene(punto: Vector3) -> bool:
	return contiene_xz(punto) and punto.y >= global_position.y - 1.8 and punto.y <= altura_en(punto)


## Primer cruce con la superficie o la ribera, incluso si el tramo termina fuera del cauce.
func entrada_gota(desde: Vector3, hasta: Vector3) -> float:
	if contiene(desde):
		return 0.0
	var delta := hasta - desde
	var centro := global_position
	var margen := Vector3(ancho_agua * 0.5, 0.0, largo_agua * 0.5)
	var minimo := centro - margen + Vector3.DOWN * 1.8
	# Incluir las crestas locales además de las cuatro ondas ambientales.
	var maximo := centro + margen + Vector3.UP * (0.061 * amplitud_agua + 0.18)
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


func impacto_agua(punto: Vector3, velocidad: Vector3, intensidad: float, ancho := 0.17, volumen_superficial := false) -> void:
	if intensidad < 0.045:
		return
	punto.y = altura_en(punto)
	if volumen_superficial:
		var centro := Vector2(punto.x, punto.z)
		if _superficie.abarca(centro):
			_superficie.empujar(centro, Vector2(velocidad.x, velocidad.z), ancho * 1.12, intensidad * 11.2)
			# Intensidad negativa conserva el registro sin dibujar un segundo anillo.
			_agregar_rastro(punto, -intensidad)
		else:
			_agregar_rastro(punto, intensidad)
	else:
		_agregar_rastro(punto, intensidad)
	if _gotas == null or _t < _proxima_salpicadura:
		return
	var camara := get_viewport().get_camera_3d()
	if camara == null or camara.global_position.distance_squared_to(punto) > 3025.0:
		return
	_proxima_salpicadura = _t + 0.04
	Efectos.sonido.call_deferred(self, "Splash", punto, intensidad * 0.68, lerpf(1.48, 0.86, intensidad))
	var volumen := minf(1.0, intensidad * (1.22 if volumen_superficial else 1.0))
	_salpicar(punto, velocidad, volumen, ancho)


func paso_en_agua(punto: Vector3, velocidad: Vector3, peso: float) -> bool:
	if not contiene_xz(punto):
		return false
	var nivel := altura_en(punto)
	var profundidad := nivel - punto.y
	if profundidad < 0.045 or profundidad > 1.82:
		return false
	var marcha := Rbx.flat(velocidad).length()
	if marcha < 0.45:
		return true
	# La presión bajo el pie se reparte en un radio mayor si el apoyo queda profundo.
	var apoyo := clampf(peso, 0.0, 1.0)
	var fuerza := apoyo * lerpf(0.54, 0.26, smoothstep(0.12, 1.75, profundidad))
	fuerza *= lerpf(1.08, 1.89, smoothstep(1.3, 6.9, marcha))
	var dir := Vector2(velocidad.x, velocidad.z) / marcha
	_superficie.empujar(Vector2(punto.x, punto.z), dir, 0.52 + profundidad * 0.15, fuerza * 9.2)
	if _gotas != null and _t >= _proxima_salpicadura:
		punto.y = nivel
		_proxima_salpicadura = _t + 0.045
		if profundidad < 1.61 and marcha > 1.7:
			var espuma := fuerza * lerpf(0.57, 0.22, smoothstep(0.34, 1.61, profundidad))
			_salpicar(punto, velocidad * 0.55, espuma, 0.18)
		Efectos.sonido.call_deferred(self, "Splash", punto, peso * 0.19, 1.22 - profundidad * 0.12)
	return true


func _salpicar(punto: Vector3, velocidad: Vector3, fuerza: float, ancho: float) -> void:
	var tinte := concentracion_en(punto)
	# Muestrear una vez en el centro y en los cuatro extremos. Las gotas
	# que nacen en agua limpia conservan su color incluso al lado de una herida.
	var periferia := Vector4.ZERO
	if not _tintes.is_empty():
		periferia = Vector4(concentracion_en(punto + Vector3.RIGHT * ancho),
			concentracion_en(punto + Vector3.LEFT * ancho), concentracion_en(punto + Vector3.BACK * ancho),
			concentracion_en(punto + Vector3.FORWARD * ancho))
	_gotas.emitir(punto, velocidad, fuerza, ancho, tinte, periferia)
	ParticulasLiquidas.salpicar(self, punto, velocidad, fuerza, ancho, tinte, periferia)


func recibir_gota_sangre(punto: Vector3, diametro: float, velocidad: Vector3, desde_aire: bool) -> void:
	# Cada gota transfiere su masa una sola vez. El rocío de retorno es visual
	# y no vuelve a alimentar la nube ni a generar impactos en cadena.
	disolver_sangre(punto, pow(diametro, 3.0) * 13.0)
	if not desde_aire or velocidad.y >= -2.0 or _t < _proximo_rebote_sangre:
		return
	var fuerza := clampf(-velocidad.y * diametro * 0.17, 0.0, 0.38)
	if fuerza < 0.08 or absf(punto.y - altura_en(punto)) > 0.08:
		return
	_proximo_rebote_sangre = _t + 0.07
	retorno_gota(punto, velocidad.y, diametro)
	ParticulasLiquidas.salpicar(self, punto, velocidad, fuerza, diametro, minf(0.88, 0.48 + fuerza))


func retorno_gota(punto: Vector3, velocidad: float, radio: float) -> void:
	if _t < _proximo_retorno or radio < 0.065 or velocidad > -3.8:
		return
	_proximo_retorno = _t + 0.14
	_agregar_rastro(punto, clampf(-velocidad * radio * 0.15, 0.04, 0.095))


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


## La publicación al shader y las salpicaduras consultan la misma nube.
func _centro_tinte(pluma: Vector4, edad: float) -> Vector3:
	var centro := Vector3(pluma.x, pluma.y, pluma.z) + _corriente_mundo * edad * 0.86
	centro.x = clampf(centro.x, global_position.x - ancho_agua * 0.5 + 0.2, global_position.x + ancho_agua * 0.5 - 0.2)
	centro.z = clampf(centro.z, global_position.z - largo_agua * 0.5 + 0.2, global_position.z + largo_agua * 0.5 - 0.2)
	centro.y = maxf(global_position.y - 1.34, centro.y - minf(0.26, edad * 0.052))
	return centro


func _forma_tinte(i: int, edad: float) -> Vector4:
	var radio := 0.26 + 0.29 * sqrt(edad) + 0.055 * edad
	var dilucion := 1.0 - smoothstep(3.0, VIDA_TINTE, edad)
	var densidad := _masas_tinte[i] * dilucion / (0.50 + 1.35 * radio * radio)
	return Vector4(radio, densidad, edad * 0.88 + _tintes[i].w, 1.0 + minf(0.80, edad * 0.11))


func concentracion_en(punto: Vector3) -> float:
	if not contiene_xz(punto):
		return 0.0
	var masa := 0.0
	for i in _tintes.size():
		var pluma := _tintes[i]
		var edad := maxf(0.0, _t - pluma.w)
		var forma := _forma_tinte(i, edad)
		var local := (punto - _centro_tinte(pluma, edad)) / (Vector3(1.0, 0.59, forma.w) * forma.x)
		masa += forma.y * exp(-local.length_squared() * 1.55)
	return 1.0 - exp(-masa * 2.4)


func _publicar_tintes(reloj_visual: float) -> void:
	var centros := PackedVector4Array()
	var parametros := PackedVector4Array()
	for i in _tintes.size():
		var pluma := _tintes[i]
		var edad := maxf(0.0, reloj_visual - pluma.w)
		var centro := _centro_tinte(pluma, edad)
		centros.append(Vector4(centro.x, centro.y, centro.z, 0.0))
		parametros.append(_forma_tinte(i, edad))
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
		if cuerpo is RigidBody3D:
			for hijo in cuerpo.get_children():
				var forma := hijo as CollisionShape3D
				if forma != null and not forma.disabled and forma.shape != null:
					_formas_contacto[cuerpo.get_instance_id()] = forma
					break


func _salir(cuerpo: Node3D) -> void:
	if not _cuerpos.has(cuerpo):
		return
	_cuerpos.erase(cuerpo)
	_contactos.erase(cuerpo.get_instance_id())
	_pies_en_agua.erase(cuerpo.get_instance_id())
	_entradas.erase(cuerpo.get_instance_id())
	_cerrar_estela(cuerpo.get_instance_id())
	_sumergidos.erase(cuerpo.get_instance_id())
	_formas_contacto.erase(cuerpo.get_instance_id())
	if cuerpo is Jugador or cuerpo is Zombi or cuerpo is Moto:
		cuerpo.profundidad_agua = 0.0


func _physics_process(dt: float) -> void:
	_t += dt
	var camara := get_viewport().get_camera_3d()
	if camara != null:
		var posicion := camara.global_position
		_superficie.enfocar(Vector2(posicion.x, posicion.z))
	while not _estelas.is_empty() and _t - _estelas[0].z >= VIDA_ESTELA:
		_estelas.pop_front()
		_perfiles_estela.pop_front()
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
		var desnivel := altura_en(pies) - pies.y
		_contacto_pies(cuerpo, pies, velocidad, desnivel, dt)
		if cuerpo is Jugador and cuerpo.moto == null and not cuerpo.en_suelo and cuerpo.velocity.y < 0.0:
			var inmerso := smoothstep(0.0, 0.87, desnivel)
			cuerpo.velocity.y *= exp(-dt * 9.0 * inmerso)
		var profundidad := clampf(desnivel, 0.0, 1.8)
		cuerpo.profundidad_agua = lerpf(cuerpo.profundidad_agua, profundidad, 1.0 - exp(-dt * 16.0))
		# Solo los cuerpos que desplazan agua de forma continua producen estela.
		# Los bípedos desplazan agua con cada apoyo, en posiciones alternas.
		if cuerpo is Jugador:
			_desplazar_con_pies(cuerpo, velocidad, profundidad, dt)
			var id := cuerpo.get_instance_id()
			if profundidad > 0.045 and contiene_xz(pies) and not _ropa_mojada.has(id):
				_ropa_mojada[id] = RopaMojada.new(cuerpo)
		if cuerpo is Moto:
			var ancho := 0.40 + absf(cuerpo.global_basis.x.dot(Rbx.flat(velocidad).normalized())) * 0.45
			_registrar_estela(cuerpo, pies, velocidad, profundidad, ancho, dt)

	_actualizar_ropa_mojada(dt)
	_superficie.avanzar(dt)
	if _gotas != null:
		_gotas.avanzar(dt, self)


func _actualizar_ropa_mojada(dt: float) -> void:
	for id in _ropa_mojada.keys():
		var ropa: RopaMojada = _ropa_mojada[id]
		var cuerpo := ropa.jugador.get_ref() as Jugador
		if cuerpo == null:
			_ropa_mojada.erase(id)
			continue
		var goteos := ropa.avanzar(self, dt)
		if _gotas != null:
			for punto in goteos:
				_gotas.gotear(Vector3(punto.x, punto.y, punto.z), cuerpo.vel_real, punto.w, cuerpo.get_rid())
		if ropa.seca() and not _cuerpos.has(cuerpo):
			_ropa_mojada.erase(id)


func _desplazar_con_pies(jugador: Jugador, velocidad: Vector3, profundidad: float, dt: float) -> void:
	var id := jugador.get_instance_id()
	if profundidad < 0.04 or jugador.moto != null or is_instance_valid(jugador.ragdoll) or jugador.rig == null:
		_pies_en_agua.erase(id)
		return
	var izquierdo: Vector3 = jugador.rig.P.LeftFoot.global_position
	var derecho: Vector3 = jugador.rig.P.RightFoot.global_position
	var anteriores: Array = _pies_en_agua.get(id, [izquierdo, derecho])
	var actuales := [izquierdo, derecho]
	_pies_en_agua[id] = actuales
	if Rbx.flat(velocidad).length_squared() < 0.36:
		return
	for i in 2:
		var pie: Vector3 = actuales[i]
		var mov: Vector3 = pie - anteriores[i]
		var rapidez := Rbx.flat(mov).length() / dt
		if rapidez < 0.55 or rapidez > 25.0 or not contiene_xz(pie):
			continue
		var capa := altura_en(pie) - pie.y
		if capa < -0.1 or capa > 1.76:
			continue
		var fuerza := smoothstep(0.55, 9.0, rapidez) * lerpf(1.0, 0.43, smoothstep(0.14, 1.56, capa))
		var impulso := lerpf(16.0, 25.0, smoothstep(2.0, 8.5, Rbx.flat(velocidad).length()))
		_superficie.empujar(Vector2(pie.x, pie.z), Vector2(mov.x, mov.z), 0.48 + maxf(0.0, capa) * 0.17, fuerza * impulso * dt)


func _contacto_pies(cuerpo: Node3D, pies: Vector3, velocidad: Vector3, desnivel: float, dt: float) -> void:
	var id := cuerpo.get_instance_id()
	if (cuerpo is Jugador and (cuerpo.moto != null or is_instance_valid(cuerpo.ragdoll))) \
			or (cuerpo is Zombi and is_instance_valid(cuerpo._ragdoll)):
		_entradas.erase(id)
		return
	if not contiene_xz(pies):
		_entradas.erase(id)
		return
	var previa: Dictionary = _entradas.get(id, {"punto": pies - velocidad * dt, "mojado": false})
	if desnivel < -0.10:
		_entradas[id] = {"punto": pies, "mojado": false}
		return
	if bool(previa.mojado):
		return
	_entradas[id] = {"punto": pies, "mojado": desnivel >= 0.025}
	if desnivel < 0.025:
		return
	var anterior: Vector3 = previa.punto
	# La diferencia entre dos posiciones conserva la caída aunque el controlador
	# haya frenado la velocidad justo antes de tocar el suelo del canal.
	var entrada := (pies - anterior) / dt
	if entrada.length() > maxf(48.0, velocidad.length() * 2.2):
		return
	entrada.y = minf(entrada.y, velocidad.y)
	if entrada.y >= -2.4:
		return
	var fraccion := entrada_gota(anterior, pies)
	var punto := anterior.lerp(pies, fraccion) if fraccion >= 0.0 else pies
	var intensidad := clampf((-entrada.y - 1.8) / 12.0, 0.15, 1.0)
	impacto_agua(punto, entrada, intensidad, 0.66 if cuerpo is Jugador else 0.52, true)


func _lavar_manchas(cuerpo: RigidBody3D) -> void:
	var quedan := false
	for marca in cuerpo.get_children():
		if not marca.has_meta("sangre_lavable") or marca.is_queued_for_deletion():
			continue
		if not contiene(marca.global_position):
			quedan = true
			continue
		var tam := float(marca.get_meta("tamano"))
		disolver_sangre(marca.global_position, tam * tam * 0.045)
		marca.queue_free()
	if not quedan:
		cuerpo.remove_meta("manchas_lavables")


func _paso_rigido(cuerpo: RigidBody3D, dt: float) -> void:
	if cuerpo.has_meta("manchas_lavables") and Engine.get_physics_frames() % 4 == 0:
		_lavar_manchas(cuerpo)
	var punto := cuerpo.global_position
	var profundidad := altura_en(punto) - punto.y
	var es_moto := cuerpo.name == &"MotoFisica"
	if cuerpo.freeze or cuerpo.sleeping:
		_cerrar_estela(cuerpo.get_instance_id())
		return
	var radio := float(cuerpo.get_meta("radio_agua", 0.46 if es_moto else 0.25))
	if cuerpo is ObjetoDinamico:
		radio = cuerpo.radio_vertical()
	var id := cuerpo.get_instance_id()
	if profundidad <= -radio or not contiene_xz(punto):
		_sumergidos.erase(id)
		_cerrar_estela(id)
		return
	var inmersion := smoothstep(-radio, radio, profundidad)
	var empuje := float(cuerpo.get_meta("flotabilidad", 0.40 if es_moto else 1.18))
	var velocidad := cuerpo.linear_velocity
	var relativa := _corriente_mundo - velocidad
	var arrastre := float(cuerpo.get_meta("arrastre_agua", 4.0)) + relativa.length() * 0.65
	if not _sumergidos.has(id) and inmersion > 0.10:
		_sumergidos[id] = true
		if velocidad.y < -1.1:
			var intensidad := clampf(-velocidad.y * sqrt(cuerpo.mass) * 0.065, 0.06, 1.0)
			impacto_agua(punto, velocidad, intensidad, maxf(0.12, radio), true)
			var freno := minf(0.52, intensidad * 0.58) * minf(1.0, inmersion * 2.0)
			cuerpo.apply_central_impulse(relativa * (cuerpo.mass * freno))
	# Integración exponencial para que el arrastre no invierta la velocidad al cruzar deprisa.
	var factor := (1.0 - exp(-arrastre * inmersion * dt)) / dt
	var flotacion := Vector3.UP * GRAVEDAD * empuje * inmersion * cuerpo.mass
	if cuerpo is ObjetoDinamico:
		cuerpo.apply_force(flotacion, cuerpo.brazo_flotacion(profundidad, radio))
		cuerpo.apply_central_force(relativa * factor * cuerpo.mass)
		# Un arma larga gira mucho más fácilmente sobre su eje longitudinal.
		# Frenar según la inercia de cada eje evita invertir el giro al hundirse.
		var inversa := cuerpo.get_inverse_inertia_tensor()
		if not is_zero_approx(inversa.determinant()):
			var frenado := (1.0 - exp(-5.0 * inmersion * dt)) / dt
			cuerpo.apply_torque(-(inversa.inverse() * cuerpo.angular_velocity) * frenado)
	else:
		cuerpo.apply_central_force(relativa * factor * cuerpo.mass + flotacion)
		cuerpo.apply_torque(-cuerpo.angular_velocity * (cuerpo.mass * radio * radio * 3.5 * inmersion))
	var contacto_superficie := 1.0 - smoothstep(radio * 0.5, radio + 0.26, profundidad)
	var ancho := _ancho_superficie(id, velocidad, radio)
	_registrar_estela(cuerpo, punto, velocidad, (profundidad + radio) * contacto_superficie, ancho, dt)


func _ancho_superficie(id: int, velocidad: Vector3, radio: float) -> float:
	var forma = _formas_contacto.get(id)
	if not is_instance_valid(forma):
		return radio
	var figura: Shape3D = forma.shape
	if figura is SphereShape3D:
		return clampf(figura.radius, 0.06, 1.65)
	var lateral := Vector3.UP.cross(Rbx.flat(velocidad)).normalized()
	var eje: Vector3 = (forma.global_basis.inverse() * lateral).abs()
	if figura is BoxShape3D:
		return clampf(eje.dot(figura.size) * 0.5, 0.06, 1.65)
	if (figura is CapsuleShape3D or figura is CylinderShape3D):
		var corte := sqrt(eje.x * eje.x + eje.z * eje.z)
		return clampf(corte * figura.radius + eje.y * figura.height * 0.5, 0.06, 1.65)
	return radio



func _process(dt: float) -> void:
	var reloj_visual := _t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	_material.set_shader_parameter("reloj", reloj_visual)
	_actualizar_vista_sumergida(dt)
	if not _tintes.is_empty() or _subida_tintes:
		_publicar_tintes(reloj_visual)
	if _calidad != Opciones.calidad:
		_calidad = clampi(Opciones.calidad, 0, 2)
		_material.set_shader_parameter("pasos_reflejo", [0, 5, 9][_calidad])
	_publicar_estelas(reloj_visual)
	if _revision_publicada != _superficie.revision:
		_superficie.publicar()
		_material.set_shader_parameter("altura_local", _superficie.textura)
		_material.set_shader_parameter("altura_local_anterior", _superficie.textura_anterior)
		var borde := _superficie.origen - Vector2.ONE * SuperficieAgua.PASO * 0.5
		_material.set_shader_parameter("rectangulo_local", Vector4(borde.x, borde.y, 1.0 / SuperficieAgua.ALCANCE, SuperficieAgua.PASO))
		_revision_publicada = _superficie.revision
	_material.set_shader_parameter("mezcla_altura_local", _superficie.fraccion(reloj_visual - _t))
	_gotas.dibujar(_mezcla_sumergida)
	if not _actualizar_rastros and reloj_visual < _proxima_limpieza:
		return
	var activos := PackedVector4Array()
	_proxima_limpieza = INF
	for rastro in _rastros:
		var caduca := rastro.z + DURACION_RASTRO
		if caduca > reloj_visual and rastro.w > 0.0:
			activos.append(rastro)
			_proxima_limpieza = minf(_proxima_limpieza, caduca)
	_material.set_shader_parameter("rastros_activos", activos.size())
	activos.resize(RASTROS)
	_material.set_shader_parameter("rastros", activos)
	_actualizar_rastros = false


func _registrar_estela(cuerpo: Node3D, punto: Vector3, velocidad: Vector3, inmersion: float, radio: float, dt: float) -> void:
	var id := cuerpo.get_instance_id()
	var rumbo := Vector2(velocidad.x, velocidad.z)
	var rapidez := rumbo.length()
	if rapidez < 0.55 or inmersion <= 0.035 or not contiene_xz(punto):
		_cerrar_estela(id)
		return
	var relativa := rumbo - corriente_agua
	var eje := rumbo / rapidez
	var posicion := Vector2(punto.x, punto.z)
	var fuerza := smoothstep(0.035, 0.61, inmersion) * smoothstep(0.50, 6.5, relativa.length())
	fuerza *= lerpf(0.12, 1.0, smoothstep(0.06, 0.48, radio))
	# El frente de presión viaja con el objeto y sigue propagándose al parar.
	# Integrar por tiempo evita que el empuje cambie con los FPS.
	if fuerza > 0.04 and _superficie.abarca(posicion):
		var proa := posicion + eje * radio * 0.65
		_superficie.empujar(proa, relativa, clampf(radio, 0.51, 1.15), fuerza * dt * 31.0)
	var largo := clampf(rapidez * 0.24, 0.56, 2.50)
	var frente := Vector4(posicion.x, posicion.y, _t, fuerza)
	var perfil := Vector4(eje.x, eje.y, radio, largo)
	if not _emisores.has(id):
		_emisores[id] = {"ancla": posicion, "tiempo": _t, "frente": frente, "perfil": perfil, "cuerpo": weakref(cuerpo)}
		return
	var previo: Dictionary = _emisores[id]
	var tramo := posicion - Vector2(previo.ancla)
	var distancia := tramo.length()
	var antiguedad := _t - float(previo.tiempo)
	var perfil_anterior: Vector4 = previo.perfil
	var giro := Vector2(perfil_anterior.x, perfil_anterior.y).dot(eje) < 0.90
	if (antiguedad >= (0.09 if giro else 0.21) and distancia >= 0.24) or distancia > 1.8:
		# Registrar el tramo recorrido. Un traslado brusco no dibuja una estela a través del mapa.
		if distancia < maxf(2.8, rapidez * (antiguedad + 0.09)):
			var dir := tramo / distancia
			_guardar_estela(frente, Vector4(dir.x, dir.y, radio, distancia))
		previo.ancla = posicion
		previo.tiempo = _t
	previo.frente = frente
	previo.perfil = perfil
	if fuerza > 0.37 and is_processing() and _t >= _proxima_salpicadura:
		if _t - float(_contactos.get(id, -1.0)) > 0.30:
			var camara := get_viewport().get_camera_3d()
			if camara != null and camara.global_position.distance_squared_to(punto) < 3025.0:
				_contactos[id] = _t
				_proxima_salpicadura = _t + 0.07
				punto.y = altura_en(punto) + 0.04
				_gotas.emitir(punto, velocidad * 0.42, fuerza * 0.22, radio * 0.76)


func _guardar_estela(frente: Vector4, perfil: Vector4) -> void:
	if frente.w < 0.009:
		return
	if _estelas.size() >= MAX_ESTELAS:
		_estelas.pop_front()
		_perfiles_estela.pop_front()
	_estelas.append(frente)
	_perfiles_estela.append(perfil)


func _cerrar_estela(id: int) -> void:
	if _emisores.has(id):
		var anterior: Dictionary = _emisores[id]
		var frente: Vector4 = anterior.frente
		var distancia := Vector2(frente.x, frente.y).distance_to(anterior.ancla)
		var perfil: Vector4 = anterior.perfil
		perfil.w = -maxf(0.42, distancia)
		_guardar_estela(frente, perfil)
		_emisores.erase(id)


func _publicar_estelas(reloj_visual: float) -> void:
	if _emisores.is_empty() and _estelas.is_empty():
		if _estelas_publicadas:
			_material.set_shader_parameter("estelas_activas", 0)
			_estelas_publicadas = false
		return
	for id in _emisores.keys():
		var emisor: Dictionary = _emisores[id]
		if emisor.cuerpo.get_ref() == null or reloj_visual - float(emisor.frente.z) > 0.22:
			_cerrar_estela(id)
	var camara := get_viewport().get_camera_3d()
	var observador := Vector2.INF
	if camara != null:
		observador = Vector2(camara.global_position.x, camara.global_position.z)
	var frentes := PackedVector4Array()
	var formas := PackedVector4Array()
	for emisor in _emisores.values():
		var frente: Vector4 = emisor.frente
		if observador.is_finite() and observador.distance_squared_to(Vector2(frente.x, frente.y)) > 4900.0:
			continue
		frentes.append(frente)
		var perfil: Vector4 = emisor.perfil
		perfil.w = -perfil.w # Frente vivo. El shader añade la onda de proa.
		formas.append(perfil)
		if frentes.size() == MAX_ESTELAS:
			break
	for i in range(_estelas.size() - 1, -1, -1):
		if frentes.size() == MAX_ESTELAS:
			break
		var frente := _estelas[i]
		if _perfiles_estela[i].w < 0.0 and reloj_visual - frente.z > 0.63:
			continue
		if observador.is_finite() and observador.distance_squared_to(Vector2(frente.x, frente.y)) > 4900.0:
			continue
		frentes.append(frente)
		formas.append(_perfiles_estela[i])
	_estelas_publicadas = not frentes.is_empty()
	_material.set_shader_parameter("estelas_activas", frentes.size())
	if not frentes.is_empty():
		frentes.resize(MAX_ESTELAS)
		formas.resize(MAX_ESTELAS)
		_material.set_shader_parameter("estelas", frentes)
		_material.set_shader_parameter("perfiles_estela", formas)
