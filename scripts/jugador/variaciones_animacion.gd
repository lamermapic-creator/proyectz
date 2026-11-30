extends RefCounted
## Curvas aditivas de cintura y cabeza. Las manos y los pies conservan sus objetivos IK.
## Cada fila de acción contiene cuatro interpretaciones con distinta fuerza, lado y ritmo.
const ESTILOS := [
	Vector3(0.26, 0.56, 0.82),
	Vector3(0.37, 0.70, -0.94),
	Vector3(0.49, 0.78, 1.15),
	Vector3(0.58, 0.86, -1.25),
]
# Canales de rotación en radianes por familia, por orden de acción.
const POSTURAS := [
	Vector3(-0.10, 0.03, 0.04), Vector3(0.08, -0.02, 0.03),
	Vector3(-0.13, 0.04, 0.05), Vector3(0.12, -0.05, 0.05),
]
const PARKOUR := [
	Vector3(-0.11, 0.06, 0.06), Vector3(-0.16, 0.04, 0.05),
	Vector3(0.10, 0.025, 0.055), Vector3(-0.11, 0.035, 0.044),
]
const COMBATE := [
	Vector3(0.07, 0.11, 0.035), Vector3(-0.1, 0.025, 0.075),
	Vector3(-0.12, 0.015, 0.035), Vector3(-0.09, 0.019, 0.025),
	Vector3(0.08, 0.085, 0.055), Vector3(-0.065, 0.065, 0.08),
]
const ARMAS := [
	Vector3(-0.04, 0.06, 0.027), Vector3(0.045, -0.035, 0.035),
	Vector3(-0.055, 0.04, 0.024), Vector3(-0.08, 0.025, 0.02),
	Vector3(0.045, 0.04, 0.025), Vector3(-0.05, 0.025, 0.026),
]
const MOTO := [
	Vector3(-0.12, 0.055, 0.07), Vector3(0.1, -0.06, 0.08),
	Vector3(-0.075, 0.03, 0.05), Vector3(0.08, -0.02, 0.06),
]
const EQUIPO := [
	Vector3(-0.12, 0.06, 0.06), Vector3(0.09, 0.08, 0.055),
	Vector3(-0.075, -0.065, 0.07), Vector3(-0.125, 0.035, 0.045),
]
const ATAQUES_ZOMBI := [Vector3(-0.18, 0.12, 0.12), Vector3(-0.24, -0.16, 0.08)]

var _accion := ""
var _serie := {}
var _estilo := 0


func evento(id: String, perfil: Vector3, avance: float) -> Vector3:
	if id != _accion:
		_accion = id
		var familia := id.get_slice(":", 0)
		_estilo = int(_serie.get(familia, 0))
		_serie[familia] = (_estilo + 1) % ESTILOS.size()
	return muestra(perfil, _estilo, avance)


static func muestra(perfil: Vector3, estilo: int, avance: float) -> Vector3:
	var t: Vector3 = ESTILOS[estilo]
	var carga := smoothstep(0.0, t.x, avance) - smoothstep(t.x, t.y, avance)
	var recupera := smoothstep(t.x, t.y, avance) - smoothstep(t.y, 1.0, avance)
	return Vector3(
		perfil.x * (carga - 0.4 * recupera) * absf(t.z),
		perfil.y * (carga + 0.25 * recupera) * t.z,
		perfil.z * (0.6 * carga + 0.4 * recupera) * t.z
	)


static func marcha(local: Vector3, modo: int, fase: float) -> Vector3:
	# Ocho perfiles de apoyo. Se mezclan los vecinos para evitar saltos al cambiar rumbo.
	var rumbo := fposmod(atan2(local.x, -local.z) / (PI / 4.0), 8.0)
	var anterior := floori(rumbo)
	return _paso(modo, anterior, fase).lerp(_paso(modo, (anterior + 1) % 8, fase), rumbo - anterior)


static func _paso(modo: int, direccion: int, fase: float) -> Vector3:
	var angulo := direccion * PI / 4.0
	var lateral := sin(angulo)
	var avance := cos(angulo)
	var apoyo := sin(fase - lateral * 0.45)
	var ciclo := cos(fase * 2.0 + avance * 0.34)
	var escala: float = [0.56, 1.0, 0.45, 0.30][modo]
	return Vector3(
		(ciclo * (0.031 + avance * 0.013) + 0.022 * absf(lateral)) * escala,
		(apoyo * (0.039 - absf(lateral) * 0.015) + lateral * 0.024) * escala,
		(apoyo * 0.041 + lateral * 0.035) * escala
	)
