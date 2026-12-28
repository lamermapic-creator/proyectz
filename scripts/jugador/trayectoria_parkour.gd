extends RefCounted
## Los puntos de apoyo se resuelven una vez. La física y la pose usan el
## mismo reloj, aunque el render vaya a otra frecuencia.
const C := preload("res://scripts/config/zconfig.gd")

var puntos := PackedVector3Array()
var tiempos := PackedFloat32Array()
var fases := PackedFloat32Array()
var tangentes := PackedVector3Array()


func _punto(pos: Vector3, segundos: float, fase: float) -> void:
	var previo := 0.0 if tiempos.is_empty() else tiempos[-1]
	puntos.append(pos)
	tiempos.append(previo + segundos * C.PLAYER.ParkourTimeScale)
	fases.append(fase)


func preparar(v: Dictionary, origen: Vector3, velocidad: Vector3) -> void:
	var d: Vector3 = v.dir
	var borde: Vector3 = v.edge
	var avance := maxf(0.0, velocidad.dot(d))
	var carrera := smoothstep(3.0, C.PLAYER.SprintSpeed, avance)
	var distancia := maxf(0.0, (borde - origen).dot(d))
	var centro: float = C.STANCE[0].Center
	# Llegar al punto de batida por la diagonal de entrada. Desviar el
	# rumbo hacia la normal de la valla a lo largo de todo el acercamiento.
	var lateral := (borde - origen).slide(Vector3.UP).slide(d)
	_punto(origen, 0.0, 0.0)
	if v.get("paso", false):
		var batida := minf(distancia, 1.05)
		if distancia > batida + 0.1:
			_punto(origen + (d * distancia + lateral) * (1.0 - batida / distancia), (distancia - batida) / maxf(5.1, avance), 0.10)
		var carga := borde - d * batida * 0.58
		carga.y = origen.y + v.h * 0.19
		_punto(carga, lerpf(0.21, 0.14, carrera), 0.42)
		_punto(v.pEnd, lerpf(0.29, 0.19, carrera), 1.0)
		v.exitVel = d * minf(avance, 4.5)
	elif v.kind == "vault":
		var salida: Vector3 = borde + d * (v.depth + 1.4)
		salida.y = v.landY + centro
		var elevacion := smoothstep(1.2, 3.6, v.h)
		# La batida empieza antes cuanto más alta sea la valla.
		var impulso := minf(distancia, lerpf(1.25, 2.25, elevacion))
		if distancia - impulso > 0.22:
			var carrera_previa := distancia - impulso
			_punto(origen + (d * distancia + lateral) * (carrera_previa / distancia), carrera_previa / maxf(6.0, avance), 0.09)
		var cima: Vector3 = borde + d * (v.depth * 0.45)
		cima.y = maxf(origen.y + 0.4, v.topY + 1.62 + 0.16 * carrera)
		var subida := lerpf(0.34, 0.24, carrera) + 0.095 * elevacion
		var caida := sqrt(2.0 * maxf(0.0, cima.y - salida.y) / C.WORLD.Gravity)
		var bajada := maxf(lerpf(0.35, 0.24, carrera), caida)
		_punto(cima, subida, 0.48)
		_punto(salida, bajada, 1.0)
		v.exitVel = d * minf(avance, (salida - cima).dot(d) * 1.65 / bajada)
	else:
		# Transferencia de peso de manos a rodilla y de rodilla al pie.
		var altura := maxf(0.0, borde.y - origen.y)
		var contacto := borde - d * 0.82
		contacto.y = origen.y + minf(0.35, altura * 0.22)
		var pecho := borde - d * 0.62
		pecho.y = maxf(contacto.y, borde.y + 0.72)
		var rodilla := borde + d * 0.35
		rodilla.y = maxf(pecho.y, borde.y + 1.95)
		# Si hay pretil, dejar las dos botas y la cápsula detrás del remate.
		if not v.has("pEnd"):
			v.pEnd = borde + d * (1.48 if v.topY - v.landY > 0.25 else 1.05)
		v.pEnd.y = v.landY + centro
		_punto(contacto, clampf(distancia * 0.12, 0.12, 0.25), 0.16)
		_punto(pecho, 0.27 + altura * 0.092, 0.54)
		_punto(rodilla, 0.29, 0.78)
		if v.topY - v.landY > 1.15:
			_punto(rodilla + d * 0.82, 0.16, 0.86)
			_punto(v.pEnd, maxf(0.25, sqrt(2.0 * maxf(0.0, rodilla.y - v.pEnd.y) / C.WORLD.Gravity)), 1.0)
		else:
			_punto(v.pEnd, 0.27, 1.0)
		v.exitVel = Vector3.ZERO
	v.dur = tiempos[-1]
	# Tangentes acotadas por ambos tramos para no sobrepasar el borde ni
	# invertir el movimiento al enlazar un apoyo con el siguiente.
	var inicial := minf(avance, maxf(0.0, (puntos[1] - origen).dot(d)) * 1.6 / tiempos[1])
	var entrada := (puntos[1] - origen).slide(Vector3.UP)
	var transversal := entrada.slide(d)
	var deriva := clampf(velocidad.dot(transversal.normalized()), 0.0, transversal.length() * 1.6 / tiempos[1])
	tangentes.append(d * inicial + transversal.normalized() * deriva)
	for i in range(1, puntos.size() - 1):
		var antes := (puntos[i] - puntos[i - 1]) / (tiempos[i] - tiempos[i - 1])
		var despues := (puntos[i + 1] - puntos[i]) / (tiempos[i + 1] - tiempos[i])
		var velocidad_nodo := Vector3.ZERO
		for eje in 3:
			if antes[eje] * despues[eje] > 0.0:
				velocidad_nodo[eje] = 2.0 * antes[eje] * despues[eje] / (antes[eje] + despues[eje])
		tangentes.append(velocidad_nodo)
	tangentes.append(v.exitVel)


func evaluar(segundos: float, v: Dictionary) -> Vector3:
	var i := 0
	while i < tiempos.size() - 2 and segundos > tiempos[i + 1]:
		i += 1
	var duracion := tiempos[i + 1] - tiempos[i]
	var u := clampf((segundos - tiempos[i]) / duracion, 0.0, 1.0)
	v.fase = lerpf(fases[i], fases[i + 1], u)
	return puntos[i].bezier_interpolate(puntos[i] + tangentes[i] * duracion / 3.0,
		puntos[i + 1] - tangentes[i + 1] * duracion / 3.0, puntos[i + 1], u)
