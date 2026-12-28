class_name CicloDiaNoche
extends Node
## Reloj, sol, luna y atmósfera del Barrio del Canal.
## 15 minutos reales de día y 15 de noche. El cielo compartido se duplica
## para no alterar la Zona de pruebas ni el menú.

const GRUPO := &"ciclo_dia_noche"
const HORA_INICIO := 9.75
const HORA_AMANECER := 6.0
const HORA_OCASO := 18.0
const MINUTOS_DIA := 15.0
const MINUTOS_NOCHE := 15.0
const SEGUNDOS_DIA := MINUTOS_DIA * 60.0
const SEGUNDOS_NOCHE := MINUTOS_NOCHE * 60.0
const SEGUNDOS_CICLO := SEGUNDOS_DIA + SEGUNDOS_NOCHE
const HORAS_POR_SEGUNDO := 24.0 / SEGUNDOS_CICLO
const ELEVACION_MAX := 36.0
const AZIMUT_ALBA := -174.25
const AZIMUT_OCASO := 5.75
# En este tramo el disco está oculto y la luz lunar apagada.
const INICIO_CAMBIO_FASE := 8.0
const FIN_CAMBIO_FASE := 16.0
const FASES := [
	{"fase": 0.500, "nombre": "Luna llena"},
	{"fase": 0.625, "nombre": "Gibosa menguante"},
	{"fase": 0.750, "nombre": "Cuarto menguante"},
	{"fase": 0.875, "nombre": "Menguante cóncava"},
	{"fase": 0.000, "nombre": "Luna nueva"},
	{"fase": 0.125, "nombre": "Creciente cóncava"},
	{"fase": 0.250, "nombre": "Cuarto creciente"},
	{"fase": 0.375, "nombre": "Gibosa creciente"},
]

## hora, sol_color, sol_energia, ambiente, ambiente_energia, niebla, niebla_densidad,
## cenit, horizonte, nubes_sombra, nubes_luz, destello_agua, reflejo_bajo, reflejo_alto
const CLAVES := [
	[0.00, Color(0.62, 0.70, 0.86), 0.00, Color(0.34, 0.40, 0.52), 0.32, Color(0.14, 0.17, 0.22), 0.00205,
		Color(0.055, 0.07, 0.12), Color(0.12, 0.14, 0.18), Color(0.09, 0.10, 0.13), Color(0.18, 0.20, 0.24),
		Color(0.62, 0.70, 0.82), Color(0.10, 0.13, 0.16), Color(0.04, 0.06, 0.09)],
	[5.20, Color(0.62, 0.70, 0.86), 0.00, Color(0.34, 0.40, 0.52), 0.32, Color(0.14, 0.17, 0.22), 0.00205,
		Color(0.055, 0.07, 0.12), Color(0.12, 0.14, 0.18), Color(0.09, 0.10, 0.13), Color(0.18, 0.20, 0.24),
		Color(0.62, 0.70, 0.82), Color(0.10, 0.13, 0.16), Color(0.04, 0.06, 0.09)],
	[6.15, Color(1.00, 0.62, 0.40), 0.28, Color(0.55, 0.48, 0.46), 0.38, Color(0.62, 0.46, 0.38), 0.00205,
		Color(0.22, 0.28, 0.42), Color(0.78, 0.52, 0.38), Color(0.42, 0.34, 0.34), Color(0.92, 0.70, 0.52),
		Color(1.00, 0.62, 0.40), Color(0.42, 0.34, 0.30), Color(0.18, 0.20, 0.28)],
	[7.40, Color(1.00, 0.78, 0.58), 0.72, Color(0.60, 0.66, 0.78), 0.52, Color(0.58, 0.58, 0.60), 0.00180,
		Color(0.24, 0.38, 0.56), Color(0.74, 0.68, 0.58), Color(0.40, 0.44, 0.52), Color(0.95, 0.88, 0.76),
		Color(1.00, 0.74, 0.48), Color(0.38, 0.44, 0.46), Color(0.14, 0.24, 0.34)],
	[9.75, Color(1.00, 0.85, 0.68), 0.96, Color(0.63, 0.73, 0.87), 0.62, Color(0.56, 0.65, 0.72), 0.00165,
		Color(0.23, 0.39, 0.59), Color(0.72, 0.71, 0.66), Color(0.40, 0.47, 0.56), Color(0.96, 0.93, 0.87),
		Color(1.00, 0.77, 0.50), Color(0.39, 0.47, 0.51), Color(0.15, 0.27, 0.39)],
	[12.00, Color(1.00, 0.95, 0.88), 1.04, Color(0.66, 0.75, 0.88), 0.66, Color(0.58, 0.67, 0.74), 0.00150,
		Color(0.22, 0.42, 0.64), Color(0.74, 0.76, 0.74), Color(0.42, 0.50, 0.58), Color(0.97, 0.96, 0.92),
		Color(1.00, 0.90, 0.72), Color(0.40, 0.50, 0.54), Color(0.16, 0.30, 0.42)],
	[16.20, Color(1.00, 0.88, 0.70), 0.92, Color(0.64, 0.70, 0.80), 0.58, Color(0.60, 0.62, 0.64), 0.00162,
		Color(0.24, 0.38, 0.56), Color(0.74, 0.70, 0.60), Color(0.42, 0.46, 0.52), Color(0.96, 0.90, 0.78),
		Color(1.00, 0.78, 0.50), Color(0.40, 0.46, 0.48), Color(0.16, 0.26, 0.36)],
	[17.70, Color(1.00, 0.70, 0.42), 0.70, Color(0.62, 0.54, 0.48), 0.46, Color(0.70, 0.50, 0.36), 0.00188,
		Color(0.26, 0.30, 0.44), Color(0.82, 0.54, 0.36), Color(0.46, 0.36, 0.32), Color(0.96, 0.72, 0.48),
		Color(1.00, 0.64, 0.36), Color(0.46, 0.36, 0.28), Color(0.20, 0.20, 0.28)],
	[18.40, Color(1.00, 0.52, 0.30), 0.34, Color(0.52, 0.44, 0.44), 0.40, Color(0.52, 0.34, 0.28), 0.00205,
		Color(0.16, 0.18, 0.30), Color(0.62, 0.34, 0.24), Color(0.32, 0.24, 0.24), Color(0.78, 0.46, 0.32),
		Color(0.92, 0.48, 0.28), Color(0.28, 0.20, 0.18), Color(0.10, 0.10, 0.16)],
	[19.30, Color(0.70, 0.62, 0.72), 0.08, Color(0.38, 0.40, 0.50), 0.34, Color(0.20, 0.20, 0.26), 0.00212,
		Color(0.08, 0.10, 0.16), Color(0.18, 0.18, 0.22), Color(0.12, 0.13, 0.16), Color(0.24, 0.24, 0.28),
		Color(0.70, 0.62, 0.58), Color(0.14, 0.15, 0.18), Color(0.06, 0.08, 0.11)],
	[20.40, Color(0.62, 0.70, 0.86), 0.00, Color(0.34, 0.40, 0.52), 0.32, Color(0.14, 0.17, 0.22), 0.00205,
		Color(0.055, 0.07, 0.12), Color(0.12, 0.14, 0.18), Color(0.09, 0.10, 0.13), Color(0.18, 0.20, 0.24),
		Color(0.62, 0.70, 0.82), Color(0.10, 0.13, 0.16), Color(0.04, 0.06, 0.09)],
	[24.00, Color(0.62, 0.70, 0.86), 0.00, Color(0.34, 0.40, 0.52), 0.32, Color(0.14, 0.17, 0.22), 0.00205,
		Color(0.055, 0.07, 0.12), Color(0.12, 0.14, 0.18), Color(0.09, 0.10, 0.13), Color(0.18, 0.20, 0.24),
		Color(0.62, 0.70, 0.82), Color(0.10, 0.13, 0.16), Color(0.04, 0.06, 0.09)],
]

var hora := HORA_INICIO
var velocidad := 1.0
var pausado := false
var numero_dia := 1
var desfase_fase := 0

var _sol: DirectionalLight3D
var _luna_luz: DirectionalLight3D
var _ambiente: WorldEnvironment
var _cielo: ShaderMaterial
var _agua: Node
var _energia_luz := 0.0
var _energia_solar := 0.0
var _energia_relleno := 0.0


func _ready() -> void:
	add_to_group(GRUPO)
	_sol = get_parent().get_node_or_null("Sol") as DirectionalLight3D
	_ambiente = get_parent().get_node_or_null("Ambiente") as WorldEnvironment
	_duplicar_cielo()
	call_deferred("_preparar_luz_lunar")
	hora = HORA_INICIO
	numero_dia = 1
	desfase_fase = 0
	velocidad = 1.0
	pausado = false
	_aplicar()


func _process(dt: float) -> void:
	_sincronizar_sombras()
	if get_tree().paused or pausado or velocidad == 0.0:
		return
	_avanzar(dt * velocidad)


func hora_actual() -> float:
	return hora


func fraccion_dia() -> float:
	var elev := direccion_sol().y
	return clampf(smoothstep(-0.08, 0.18, elev), 0.0, 1.0)


func fraccion_noche() -> float:
	return 1.0 - fraccion_dia()


func direccion_sol() -> Vector3:
	return _direccion_astro(_hora_solar(hora))


func direccion_luna() -> Vector3:
	return _direccion_astro(_hora_solar(fposmod(hora - fase_lunar() * 24.0, 24.0)))


func fase_lunar() -> float:
	var fase := float(FASES[indice_fase()].fase)
	if numero_dia == 1 or hora < INICIO_CAMBIO_FASE or hora >= FIN_CAMBIO_FASE:
		return fase
	# Avanza un octavo de órbita sin retroceder al pasar de 0.875 a 0.
	var progreso := smoothstep(INICIO_CAMBIO_FASE, FIN_CAMBIO_FASE, hora)
	return fposmod(fase - (1.0 - progreso) / FASES.size(), 1.0)


func nombre_fase() -> String:
	return str(FASES[indice_fase()].nombre)


func indice_fase() -> int:
	return posmod(numero_noche() - 1 + desfase_fase, FASES.size())


func numero_noche() -> int:
	if hora < INICIO_CAMBIO_FASE:
		return maxi(1, numero_dia - 1)
	return numero_dia


func iluminacion_lunar() -> float:
	return 0.5 - 0.5 * cos(fase_lunar() * TAU)


func poner_hora(nueva: float) -> void:
	# Los botones ±1 h pueden cruzar medianoche. El calendario comienza el día 1.
	var dias := floori(nueva / 24.0)
	if numero_dia + dias < 1:
		numero_dia = 1
		hora = 0.0
	else:
		numero_dia += dias
		hora = fposmod(nueva, 24.0)
	_aplicar()


func poner_velocidad(nueva: float) -> void:
	velocidad = maxf(0.0, nueva)
	if velocidad > 0.0:
		pausado = false


func pausar_ciclo(valor := true) -> void:
	pausado = valor


func avanzar_fase() -> void:
	desfase_fase = posmod(desfase_fase + 1, FASES.size())
	_aplicar()


func poner_indice_fase(indice: int) -> void:
	var actual := posmod(numero_noche() - 1, FASES.size())
	desfase_fase = posmod(indice - actual, FASES.size())
	_aplicar()


func energia_lunar() -> float:
	return _luna_luz.light_energy if is_instance_valid(_luna_luz) else 0.0


func energia_luz() -> float:
	return _energia_luz


func _avanzar(dt: float) -> void:
	if dt <= 0.0:
		return
	poner_hora(hora + dt * HORAS_POR_SEGUNDO)


func _hora_solar(h: float) -> float:
	## 0 en el orto, 0.5 a mediodía, 1 en el ocaso; de noche sigue el arco bajo el horizonte.
	if h >= HORA_AMANECER and h <= HORA_OCASO:
		return (h - HORA_AMANECER) / (HORA_OCASO - HORA_AMANECER)
	var noche := h + 24.0 if h < HORA_AMANECER else h
	return 1.0 + (noche - HORA_OCASO) / (24.0 - (HORA_OCASO - HORA_AMANECER))


func _direccion_astro(arco: float) -> Vector3:
	var azimut := deg_to_rad(lerpf(AZIMUT_ALBA, AZIMUT_OCASO, arco if arco <= 1.0 else arco - 1.0) + (180.0 if arco > 1.0 else 0.0))
	var elevacion: float
	if arco <= 1.0:
		elevacion = deg_to_rad(ELEVACION_MAX * sin(PI * arco))
	else:
		elevacion = deg_to_rad(-ELEVACION_MAX * sin(PI * (arco - 1.0)))
	var c := cos(elevacion)
	return Vector3(sin(azimut) * c, sin(elevacion), cos(azimut) * c).normalized()


func _preparar_luz_lunar() -> void:
	if get_parent() == null:
		return
	_luna_luz = get_parent().get_node_or_null("Luna") as DirectionalLight3D
	if _luna_luz == null:
		_luna_luz = DirectionalLight3D.new()
		_luna_luz.name = "Luna"
		_luna_luz.light_color = Color(0.70, 0.76, 0.88)
		_luna_luz.light_energy = 0.0
		_luna_luz.light_angular_distance = 2.4
		_luna_luz.shadow_enabled = false
		_luna_luz.directional_shadow_max_distance = 130.0
		get_parent().add_child(_luna_luz)
	_aplicar()


func _sincronizar_sombras() -> void:
	if _sol == null or _luna_luz == null:
		return
	# La sombra solar se apaga con la energía del sol. La luna solo entra
	# cuando esa sombra ya se ha ido, para no saltar de dirección.
	var sol_k := 0.0
	if _energia_solar > 0.0:
		sol_k = smoothstep(0.008, 0.16, _sol.light_energy)
	var luna_k := smoothstep(0.008, 0.16, _luna_luz.light_energy) * (1.0 - sol_k)
	# El relleno ya se atenúa al crecer la energía lunar. Su sombra sigue esa
	# curva hasta apagarse, incluso si la luna sale a mitad de la noche.
	var relleno_k := smoothstep(0.008, 0.09, _energia_relleno)
	_sol.shadow_opacity = maxf(sol_k, relleno_k)
	_sol.shadow_enabled = _sol.shadow_opacity > 0.0
	_luna_luz.shadow_opacity = luna_k
	_luna_luz.shadow_enabled = luna_k > 0.0


func _duplicar_cielo() -> void:
	if _ambiente == null or _ambiente.environment == null or _ambiente.environment.sky == null:
		return
	var cielo := _ambiente.environment.sky.duplicate() as Sky
	if cielo.sky_material:
		cielo.sky_material = cielo.sky_material.duplicate()
	_ambiente.environment = _ambiente.environment.duplicate()
	_ambiente.environment.sky = cielo
	_cielo = cielo.sky_material as ShaderMaterial


func _aplicar() -> void:
	if _sol == null or _ambiente == null or _ambiente.environment == null:
		return
	var sol := direccion_sol()
	var luna := direccion_luna()
	var noche := fraccion_noche()
	var clave := _interpolar(hora)
	var ilum := iluminacion_lunar()
	var energia_sol: float = clave.sol_energia * smoothstep(-0.05, 0.10, sol.y)
	_energia_solar = energia_sol
	# La luna no ilumina mientras el sol sigue sobre el horizonte; después entra con un fundido.
	var puerta_luna := 0.0 if sol.y > 0.0 else smoothstep(0.0, -0.08, sol.y)
	var energia_luna := lerpf(0.12, 0.32, ilum) * smoothstep(-0.03, 0.15, luna.y) * puerta_luna
	# La misma luz sirve de sol y de relleno. Gira solo mientras está apagada.
	var giro_relleno := smoothstep(-0.05, -0.07, sol.y)
	var puerta_relleno := smoothstep(-0.07, -0.12, sol.y)
	var energia_relleno := 0.10 * puerta_relleno * (1.0 - smoothstep(0.0, 0.07, energia_luna))
	_energia_relleno = energia_relleno
	var ambiente_noche := lerpf(0.50, 0.54, ilum)
	var ambiente_energia: float = lerpf(clave.ambiente_energia, ambiente_noche, noche)
	var hacia_sol := sol
	if hacia_sol.y < 0.02:
		hacia_sol = Vector3(hacia_sol.x, 0.02, hacia_sol.z)
		if hacia_sol.length_squared() < 0.0001:
			hacia_sol = Vector3.UP
		else:
			hacia_sol = hacia_sol.normalized()
	var hacia_luna := luna
	if hacia_luna.y < 0.02:
		hacia_luna = Vector3(hacia_luna.x, 0.02, hacia_luna.z)
		if hacia_luna.length_squared() < 0.0001:
			hacia_luna = Vector3.UP
		else:
			hacia_luna = hacia_luna.normalized()
	# El relleno nocturno mira siempre al mismo punto alto, para no girar la sombra.
	var hacia_relleno := Vector3(0.18, 0.42, 0.12).normalized()
	# El sol se apaga antes de orientar su luz al relleno, y la luna tiene su propia luz.
	var energia_sol_luz := energia_sol + energia_relleno
	var hacia_sol_luz := hacia_sol.slerp(hacia_relleno, giro_relleno)
	var color_sol := (clave.sol_color as Color).lerp(Color(0.58, 0.64, 0.78), giro_relleno)
	_energia_luz = maxf(energia_sol_luz, energia_luna)
	_orientar_luz(_sol, hacia_sol_luz)
	_sol.light_color = color_sol
	_sol.light_energy = maxf(energia_sol_luz, 0.0)
	_sol.light_angular_distance = lerpf(1.3, 2.2, noche)
	if _luna_luz:
		_orientar_luz(_luna_luz, hacia_luna)
		_luna_luz.light_color = Color(0.62, 0.70, 0.86).lerp(Color(0.78, 0.82, 0.90), ilum)
		_luna_luz.light_energy = maxf(energia_luna, 0.0)
		_luna_luz.light_angular_distance = 2.4
	_sincronizar_sombras()
	var env := _ambiente.environment
	env.ambient_light_color = (clave.ambiente as Color).lerp(Color(0.34, 0.40, 0.52).lerp(Color(0.42, 0.48, 0.60), ilum), noche)
	env.ambient_light_energy = maxf(ambiente_energia, lerpf(0.36, 0.46, noche))
	env.fog_light_color = (clave.niebla as Color).lerp(Color(0.12, 0.15, 0.20), noche * 0.65)
	env.fog_density = maxf(float(clave.niebla_densidad), 0.0012)
	# El sol bajo atraviesa una capa más densa. Atenuar la dispersión lunar.
	var rasante := 1.0 - smoothstep(0.04, 0.52, absf(sol.y))
	env.volumetric_fog_density = lerpf(0.00145, 0.00085, noche) + 0.00165 * rasante
	env.volumetric_fog_albedo = Color(0.83, 0.88, 0.94).lerp(Color(0.54, 0.65, 0.84), noche)
	_sol.light_volumetric_fog_energy = (1.25 + 0.85 * rasante) * (1.0 - noche)
	if _luna_luz:
		_luna_luz.light_volumetric_fog_energy = 0.42
	if _cielo:
		_cielo.set_shader_parameter("usar_ciclo", 1.0)
		_cielo.set_shader_parameter("cenit", clave.cenit)
		_cielo.set_shader_parameter("horizonte", clave.horizonte)
		_cielo.set_shader_parameter("nubes_sombra", clave.nubes_sombra)
		_cielo.set_shader_parameter("nubes_luz", clave.nubes_luz)
		_cielo.set_shader_parameter("dir_sol", sol)
		_cielo.set_shader_parameter("dir_luna", luna)
		_cielo.set_shader_parameter("fase_lunar", fase_lunar())
		_cielo.set_shader_parameter("ciclo_noche", noche)
		_cielo.set_shader_parameter("ciclo_estrellas", smoothstep(0.22, 0.78, noche) * (1.0 - smoothstep(-0.16, 0.05, sol.y)))
		_cielo.set_shader_parameter("luz_lunar", ilum)
	# Si ambas luces casi se apagan, la primera contribución lunar no debe
	# cambiar por sí sola la dirección del reflejo de 0 a 100 %.
	var peso_agua := energia_luna / maxf(0.04, energia_sol_luz + energia_luna)
	var hacia_agua := hacia_sol_luz.slerp(hacia_luna, peso_agua)
	_aplicar_agua(clave, hacia_agua, noche, ilum)


func _aplicar_agua(clave: Dictionary, hacia: Vector3, noche: float, ilum: float) -> void:
	if _agua == null or not is_instance_valid(_agua):
		_agua = get_parent().get_node_or_null("Canal/Agua")
	if _agua == null:
		return
	var material: ShaderMaterial = _agua.get("_material") as ShaderMaterial
	if material == null:
		return
	var destello: Color = clave.destello
	var fuerza := lerpf(0.22, lerpf(0.08, 0.20, ilum), noche)
	material.set_shader_parameter("dir_luz", hacia)
	material.set_shader_parameter("color_destello", destello)
	material.set_shader_parameter("fuerza_destello", fuerza)
	material.set_shader_parameter("reflejo_bajo", clave.reflejo_bajo)
	material.set_shader_parameter("reflejo_alto", clave.reflejo_alto)


func _orientar_luz(luz: DirectionalLight3D, hacia: Vector3) -> void:
	if hacia.length_squared() < 0.0001 or not luz.is_inside_tree():
		return
	var arriba := Vector3.UP
	if absf(hacia.dot(arriba)) > 0.96:
		arriba = Vector3.FORWARD
	luz.look_at(luz.global_position - hacia.normalized(), arriba)


func _interpolar(h: float) -> Dictionary:
	var i := 0
	while i < CLAVES.size() - 2 and float(CLAVES[i + 1][0]) < h:
		i += 1
	var a: Array = CLAVES[i]
	var b: Array = CLAVES[i + 1]
	var t := 0.0
	var span := float(b[0]) - float(a[0])
	if span > 0.0001:
		t = clampf((h - float(a[0])) / span, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return {
		"sol_color": (a[1] as Color).lerp(b[1], t),
		"sol_energia": lerpf(float(a[2]), float(b[2]), t),
		"ambiente": (a[3] as Color).lerp(b[3], t),
		"ambiente_energia": lerpf(float(a[4]), float(b[4]), t),
		"niebla": (a[5] as Color).lerp(b[5], t),
		"niebla_densidad": lerpf(float(a[6]), float(b[6]), t),
		"cenit": (a[7] as Color).lerp(b[7], t),
		"horizonte": (a[8] as Color).lerp(b[8], t),
		"nubes_sombra": (a[9] as Color).lerp(b[9], t),
		"nubes_luz": (a[10] as Color).lerp(b[10], t),
		"destello": (a[11] as Color).lerp(b[11], t),
		"reflejo_bajo": (a[12] as Color).lerp(b[12], t),
		"reflejo_alto": (a[13] as Color).lerp(b[13], t),
	}
