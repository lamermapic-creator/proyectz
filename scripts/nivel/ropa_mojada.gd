extends RefCounted
## Agua retenida en las piezas del jugador. Las botas escurren antes que la ropa.
const PIEZAS := ["LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "LeftUpperLeg", "RightUpperLeg",
	"LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm", "LowerTorso", "UpperTorso", "Head"]

var jugador: WeakRef
var humedad := PackedFloat32Array()
var gotas_emitidas := 0

var _tiempos := PackedFloat32Array()
var _anterior: Vector3


func _init(cuerpo: Jugador) -> void:
	jugador = weakref(cuerpo)
	_anterior = cuerpo.global_position
	humedad.resize(PIEZAS.size())
	_tiempos.resize(PIEZAS.size())
	for i in PIEZAS.size():
		_tiempos[i] = 0.025 + 0.023 * (i % 7)


func avanzar(agua: Node, dt: float) -> Array[Vector4]:
	var goteos: Array[Vector4] = []
	var cuerpo := jugador.get_ref() as Jugador
	if cuerpo == null or cuerpo.rig == null:
		humedad.fill(0.0)
		return goteos
	if cuerpo.global_position.distance_squared_to(_anterior) > 4.0 * 4.0:
		# Una reaparición o un cambio brusco de posición no arrastra gotas.
		humedad.fill(0.0)
	_anterior = cuerpo.global_position
	for i in PIEZAS.size():
		var pieza: Node3D = cuerpo.rig.P[PIEZAS[i]]
		var tam: Vector3 = pieza.get_meta("size", Vector3.ONE)
		var bajo := pieza.global_position.y - tam.y * 0.43
		var inmersion: float = agua.altura_en(pieza.global_position) - bajo if agua.contiene_xz(pieza.global_position) else -1.0
		if inmersion > 0.035:
			var mojado := smoothstep(0.035, maxf(0.18, tam.y * 0.62), inmersion)
			humedad[i] = maxf(humedad[i], mojado * 0.30)
			humedad[i] = move_toward(humedad[i], maxf(humedad[i], mojado), dt * mojado * (3.0 if i < 2 else 1.85))
			continue
		if humedad[i] <= 0.0:
			continue
		humedad[i] = maxf(0.0, humedad[i] - dt * (0.46 if i < 2 else 0.30))
		_tiempos[i] -= dt * (0.65 + 0.85 * humedad[i])
		if humedad[i] > 0.045 and _tiempos[i] <= 0.0:
			_tiempos[i] += 0.17 + 0.05 * ((gotas_emitidas + i * 2) % 6)
			# Alternar el lado de salida y mantener la gota fuera de la ropa.
			var lado := -1.0 if (gotas_emitidas + i) % 2 == 0 else 1.0
			var origen := pieza.to_global(Vector3(tam.x * lado * 0.49, -tam.y * 0.38, tam.z * lado * 0.26))
			goteos.append(Vector4(origen.x, origen.y, origen.z, humedad[i]))
			gotas_emitidas += 1
	return goteos


func seca() -> bool:
	for valor in humedad:
		if valor > 0.0:
			return false
	return true
