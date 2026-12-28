extends RefCounted
## Motion matching de tren inferior. Coordenadas locales de la pelvis,
## posiciones en studs, velocidades en studs/s y fases en ciclos.
const Locomocion := preload("res://scripts/jugador/locomocion.gd")
const N := Movimientos.N
const Enlace := preload("res://scripts/jugador/enlace_marcha.gd")
var enlace := Enlace.new()
const PERFILES := [["andar", 1.8], ["andar", 3.4], ["andar", 5.1], ["andar", 7.0],
	["correr", 9.5], ["correr", 12.0], ["correr", 14.9],
	["agachado", 1.6], ["agachado", 2.7], ["agachado", 6.8]]

# Las dos piernas comparten ciclo desplazado media vuelta. Cada posición
# contiene avance y altura. La anchura del esqueleto se descuenta al consultar.
class Clip:
	var tipo: String
	var rapidez: float
	var fr: float
	var largo: float
	var pie := PackedVector2Array()
	var velocidad := PackedVector2Array()

	func _init(nombre: String, v: float) -> void:
		tipo = nombre
		rapidez = v
		fr = Movimientos.FRACCION_AIRE[tipo]
		largo = Movimientos.zancada(tipo, v)
		var datos: Dictionary = Movimientos.PIERNAS[tipo]
		var apoyo := largo * (1.0 - fr)
		for i in N:
			var f := float(i) / N
			var avance: float = datos.delante - f / (1.0 - fr)
			var alto := 0.0
			if f >= 1.0 - fr:
				var u := (f + fr - 1.0) / fr
				var m := -fr / (1.0 - fr)
				avance = datos.delante - 1.0 + Movimientos.pierna(tipo, "avance", u)
				avance += m * u * (u - 1.0) * (u - 1.0 + datos.retrae * u)
				alto = Movimientos.pierna(tipo, "alto", u) * clampf(v / datos.v_ref, 0.35, 1.0)
			pie.append(Vector2(avance * apoyo, alto))
		for i in N:
			velocidad.append((pie[(i + 1) % N] - pie[i - 1]) * (0.5 * N * v / largo))

static var clips: Array[Clip] = []
var seleccionado: Clip
var fase := 0.0
var direccion := Vector3.FORWARD
var consultas := 0
var ajuste := 0.0
var _espera := 0.0
var _prev_l := Vector3.ZERO
var _prev_r := Vector3.ZERO
var _vl := Vector3.ZERO
var _vr := Vector3.ZERO
var _intencion := Vector3.ZERO
var _agachado := false
var _transcurrido := 0.0

func _init() -> void:
	if clips.is_empty():
		for perfil in PERFILES:
			clips.append(Clip.new(perfil[0], perfil[1]))

func reiniciar() -> void:
	seleccionado = null
	_espera = 0.0
	ajuste = 0.0
	_vl = Vector3.ZERO
	_vr = Vector3.ZERO

# Predecir con el mismo frenado y aceleración que el controlador.
func actualizar(dt: float, vel: Vector3, meta: Vector3, lateral: float, agachado: bool,
		izq: Vector3, der: Vector3, reloj: float, contactos: int, inicio: bool) -> void:
	if inicio:
		reiniciar()
	else:
		var filtro := 1.0 - exp(-22.0 * dt)
		_vl = _vl.lerp(((izq - _prev_l) / maxf(dt, 0.001)).limit_length(32.0), filtro)
		_vr = _vr.lerp(((der - _prev_r) / maxf(dt, 0.001)).limit_length(32.0), filtro)
	_prev_l = izq
	_prev_r = der
	_espera -= dt
	_transcurrido += dt
	if _espera > 0.0 and agachado == _agachado and meta.distance_squared_to(_intencion) < 6.25:
		return
	_espera = 1.0 / 12.0
	_agachado = agachado
	_intencion = meta
	var futura := vel
	var cerca := Vector3.ZERO
	var lejos := Vector3.ZERO
	for i in 8:
		var siguiente := Locomocion.avanzar(futura, meta, lateral, 0.05)
		lejos += (futura + siguiente) * 0.025
		if i == 2:
			cerca = lejos
		futura = siguiente
	buscar(izq, der, _vl, _vr, cerca, lejos, reloj, contactos, agachado, inicio)
	ajuste = wrapf(fase - reloj, -0.5, 0.5)

func buscar(izq: Vector3, der: Vector3, vl: Vector3, vr: Vector3, cerca: Vector3, lejos: Vector3,
		reloj: float, contactos: int, agachado: bool, inicio: bool) -> void:
	consultas += 1
	_transcurrido = 0.0
	var mejor := INF
	var centro := roundi((reloj - 0.25) * N)
	var radio := ceili(0.17 * N)
	var desde := 0 if inicio else centro - radio
	var hasta := N if inicio else centro + radio + 1
	# Evaluar primero el rumbo más probable para acotar el coste.
	var rumbo_base := roundi(atan2(-lejos.x, -lejos.z) * 8.0 / TAU)
	# Descartar trayectorias completas antes de evaluar sus 48 poses.
	for desfase in [0, 1, -1, 2, -2, 3, -3, 4]:
		var eje := Vector3.FORWARD.rotated(Vector3.UP, posmod(rumbo_base + desfase, 8) * TAU / 8.0)
		var li := Vector2(izq.dot(eje), izq.y)
		var ld := Vector2(der.dot(eje), der.y)
		var vi := Vector2(vl.dot(eje), vl.y)
		var vd := Vector2(vr.dot(eje), vr.y)
		for clip in clips:
			if (clip.tipo == "agachado") != agachado:
				continue
			var v := eje * clip.rapidez
			var ruta := 2.4 * cerca.distance_squared_to(v * 0.15) + 0.65 * lejos.distance_squared_to(v * 0.4)
			if clip != seleccionado:
				ruta += 0.07
			if ruta >= mejor:
				continue
			for indice in range(desde, hasta):
				var i := posmod(indice, N)
				var f := fposmod(float(i) / N + 0.25, 1.0)
				var diferencia := wrapf(f - reloj, -0.5, 0.5)
				if not inicio and absf(diferencia) > 0.17:
					continue
				var j := (i + N / 2) % N
				var apoyo := int(i < (1.0 - clip.fr) * N) + 2 * int(j < (1.0 - clip.fr) * N)
				var coste := ruta + diferencia * diferencia * (3.0 if inicio else 16.0)
				if apoyo != contactos:
					coste += 0.45
				coste += li.distance_squared_to(clip.pie[i]) + ld.distance_squared_to(clip.pie[j])
				coste += 0.004 * (vi.distance_squared_to(clip.velocidad[i]) + vd.distance_squared_to(clip.velocidad[j]))
				if coste < mejor:
					mejor = coste
					seleccionado = clip
					fase = f
					direccion = eje

# El reloj nunca retrocede ni salta a otra pose con una bota plantada.
func avanzar(incremento: float, dt: float) -> float:
	var cambio := clampf(ajuste * (1.0 - exp(-9.0 * dt)), -incremento * 0.16, incremento * 0.16)
	ajuste -= cambio
	return incremento + cambio


# Elegir entre las dos batidas simétricas por la posición y la velocidad
# previstas en el instante de despegar, no al pulsar el botón a distancia.
func guia_izquierda(segundos: float, separacion: float, alineacion: float) -> bool:
	if seleccionado == null or alineacion < 0.6:
		return separacion > 0.12
	var clip := seleccionado
	var futuro := fase + (segundos + _transcurrido) * clip.rapidez / clip.largo
	var i := posmod(roundi((futuro - 0.25) * N), N)
	var j := (i + N / 2) % N
	var delante := clip.pie[i].x - clip.pie[j].x
	var impulso := clip.velocidad[i].x - clip.velocidad[j].x
	var ventaja := lerpf(separacion, delante, smoothstep(0.0, 0.2, segundos))
	return ventaja + clampf(impulso * 0.055, -0.55, 0.55) > 0.0
