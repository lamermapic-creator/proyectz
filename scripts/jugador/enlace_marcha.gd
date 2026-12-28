extends RefCounted
## Búsqueda de transiciones entre ciclos de locomoción. Se trabaja en el
## mundo para no confundir un giro de cámara con un cambio de trayectoria.
const Banco := preload("res://scripts/jugador/transiciones_marcha.gd")
const Locomocion := preload("res://scripts/jugador/locomocion.gd")

# Cada recorrido se describe por la velocidad de entrada y la de salida.
# Los giros se reflejan al lado de la maniobra.
const MARCHA: float = ZConfig.PLAYER.WalkSpeed
const CARRERA: float = ZConfig.PLAYER.SprintSpeed
const RECTAS := [
	["salida", 0.0, MARCHA], ["impulso", 0.0, CARRERA], ["acelerar", MARCHA, CARRERA],
	["reducir", CARRERA, MARCHA], ["parar", MARCHA, 0.0], ["frenar", CARRERA, 0.0],
]
const GIROS := ["curva", "corte", "pivote", "inversion"]

var accion := ""
var tiempo := 0.0
var signo := 1.0
var cuerpo := Vector4.ZERO # descenso, inclinación, giro y desplazamiento
var paso := Vector3.ZERO # elevación de bota, longitud y brazo
var _anterior := Vector3.ZERO
var _origen_cuerpo := Vector4.ZERO
var _origen_paso := Vector3.ZERO
var _fuerza := 0.0
var _activo := false


class Recorrido:
	var nombre: String
	var inicio: Vector3
	var fin: Vector3
	var puntos: PackedVector3Array

	func _init(tipo: String, entrada: float, destino: float, giro: float) -> void:
		nombre = tipo
		inicio = Vector3.FORWARD * entrada
		fin = Vector3.FORWARD.rotated(Vector3.UP, giro) * destino
		puntos = _trayectoria(inicio, fin)

	static func _trayectoria(vel: Vector3, objetivo: Vector3) -> PackedVector3Array:
		var p := Vector3.ZERO
		var salida := PackedVector3Array()
		for i in 8:
			var v := Locomocion.avanzar(vel, objetivo, 0.0, 0.05)
			p += (vel + v) * 0.025
			if i == 2 or i == 7:
				salida.append(p)
			vel = v
		return salida


static var rutas: Array[Recorrido] = []


func _init() -> void:
	if rutas.is_empty():
		for r in RECTAS:
			rutas.append(Recorrido.new(r[0], r[1], r[2], 0.0))
		for i in GIROS.size():
			for v in [MARCHA, CARRERA]:
				for fin in [MARCHA, CARRERA]:
					rutas.append(Recorrido.new(GIROS[i], v, fin, (i + 1) * PI / 4.0))


func buscar(vel: Vector3, meta: Vector3) -> String:
	# Proyectar a un marco común con el giro a la izquierda.
	var frente := vel.normalized() if vel.length_squared() > 0.25 else meta.normalized()
	var inicial := Vector3.FORWARD * vel.length()
	var destino := Vector3(-absf(frente.cross(meta).y), 0.0, -frente.dot(meta))
	var objetivo := Recorrido._trayectoria(inicial, destino)
	var minimo := INF
	var elegida := ""
	for r in rutas:
		if meta.is_zero_approx() != r.fin.is_zero_approx():
			continue
		var coste := 0.045 * r.inicio.distance_squared_to(inicial) + 0.06 * r.fin.distance_squared_to(destino)
		coste += 2.0 * r.puntos[0].distance_squared_to(objetivo[0]) + r.puntos[1].distance_squared_to(objetivo[1])
		if coste < minimo:
			minimo = coste
			elegida = r.nombre
	return elegida


func reiniciar() -> void:
	_activo = false
	accion = ""
	cuerpo = Vector4.ZERO
	paso = Vector3.ZERO
	_anterior = Vector3.ZERO


func actualizar(dt: float, vel: Vector3, meta: Vector3, apoyo: float, peso: float) -> void:
	if not _activo:
		_anterior = vel if vel.length() > 2.0 else Vector3.ZERO
		_activo = true
	var cambio := _anterior.distance_to(meta)
	var soltar := meta.is_zero_approx() and not _anterior.is_zero_approx()
	if cambio > 2.35 or soltar:
		_anterior = meta
		if vel.distance_to(meta) > 1.45:
			accion = buscar(vel, meta)
			tiempo = 0.0
			_origen_cuerpo = cuerpo
			_origen_paso = paso
			var cruce := vel.cross(meta).y
			signo = signf(cruce) if absf(cruce) > 0.04 * vel.length() * meta.length() else apoyo
			_fuerza = lerpf(0.48, 1.0, smoothstep(2.0, 13.0, maxf(vel.length(), meta.length())))
	if accion.is_empty():
		return
	var curva: Dictionary = Banco.ACCIONES[accion]
	tiempo += dt
	var u := minf(tiempo / curva.dur, 1.0)
	var ultimo: int = curva.baja.size() - 1
	var muestra := u * ultimo
	var i := mini(ultimo - 1, floori(muestra))
	var t := muestra - i
	var nuevo := Vector4(_valor(curva.baja, i, t), _valor(curva.inclina, i, t),
		signo * _valor(curva.gira, i, t), -signo * _valor(curva.lateral, i, t))
	var pie := Vector3(_valor(curva.eleva, i, t), _valor(curva.paso, i, t), _valor(curva.brazo, i, t))
	# Si se interrumpe un gesto, mezclar en vez de sumar impulsos.
	# Al alternar teclas rápidamente la pelvis no acumula desplazamiento.
	var mezcla := 1.0 if _origen_cuerpo.is_zero_approx() else smoothstep(0.0, 0.095, tiempo)
	cuerpo = _origen_cuerpo.lerp(nuevo * (_fuerza * peso), mezcla)
	paso = _origen_paso.lerp(pie * (_fuerza * peso), mezcla)
	if u >= 1.0:
		accion = ""


static func _valor(curva: Array, i: int, t: float) -> float:
	return lerpf(curva[i], curva[i + 1], t)


## Comparar la orientación de la bota con el giro previsto hasta apoyarla.
static func pivote(error: float, velocidad: float) -> Dictionary:
	var mejor := INF
	var elegido: Dictionary
	for curva in Banco.PIVOTES:
		var recorrido := absf(rad_to_deg(error + velocidad * curva.dur * 0.85))
		var coste := absf(recorrido - curva.grados)
		if coste < mejor:
			mejor = coste
			elegido = curva
	return elegido


static func muestra(curva: Array, u: float) -> float:
	var punto := u * (curva.size() - 1)
	var i := mini(floori(punto), curva.size() - 2)
	return _valor(curva, i, punto - i)
