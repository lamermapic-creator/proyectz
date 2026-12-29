extends RefCounted
## La guardia conserva un blanco. El atacante de la última parada es independiente.
const BUSCAR := 9.0
const SOLTAR := 11.0
var objetivo: Node3D
var _buscar_t := 0.0
var _cambio := 0
var _atacante: Node3D
var _limite := -1.0


func anclado() -> bool:
	return is_instance_valid(objetivo) and not objetivo.is_queued_for_deletion() and objetivo.en_pie()


func soltar() -> void:
	objetivo = null
	_buscar_t = 0.0
	_cambio = 0


func cambiar(sentido: int) -> void:
	# La consulta a física se realiza en el próximo tick.
	if anclado():
		_cambio = sentido


func _visible(j: Jugador, o: Node3D, radio: float, frente: Vector3) -> bool:
	if not is_instance_valid(o) or o.is_queued_for_deletion() or not o.is_inside_tree() or not o.en_pie() or not o.vivo():
		return false
	var centro: Vector3 = o.centro()
	var origen := j.global_position + Vector3.UP * 0.8
	var delta := Rbx.flat(centro - origen)
	if absf(centro.y - origen.y) > 3.0 or delta.length_squared() > radio * radio:
		return false
	# Margen adicional al mantener el blanco, para que no parpadee en el borde.
	if frente.dot(delta.normalized()) < (0.04 if o == objetivo else 0.43):
		return false
	return j.raycast(origen, centro - origen).is_empty()


func paso(j: Jugador) -> void:
	var a := j.arsenal
	if not j.aiming or j.free_mouse or a.es_arma_fuego() or not a.cc_puede() \
			or a.interfaz.abierto() or not a.cambio_mochila.is_empty():
		soltar()
		return
	var frente := Vector3(-sin(j.yaw), 0, -cos(j.yaw))
	if anclado() and _visible(j, objetivo, SOLTAR, frente):
		if _cambio == 0:
			return
	else:
		objetivo = null
		_cambio = 0
		if j.reloj < _buscar_t:
			return
	_buscar_t = j.reloj + 0.08
	var mejor := INF
	var siguiente := objetivo
	var derecha := frente.cross(Vector3.UP)
	var actual := angulo(j, frente, derecha, objetivo) if objetivo else 0.0
	for o in j.get_tree().get_nodes_in_group("objetivos"):
		if o == objetivo or not _visible(j, o, BUSCAR, frente):
			continue
		var a_lado := angulo(j, frente, derecha, o)
		var coste := absf(a_lado) * 3.5 + Rbx.flat(o.global_position - j.global_position).length()
		if _cambio != 0:
			# Vecino angular a ese lado. Al llegar al extremo, volver al opuesto.
			coste = fposmod((a_lado - actual) * _cambio, TAU)
		if coste < mejor:
			mejor = coste
			siguiente = o
	objetivo = siguiente
	_cambio = 0


func angulo(j: Jugador, frente: Vector3, derecha: Vector3, o: Node3D) -> float:
	var delta := o.global_position - j.global_position
	return atan2(delta.dot(derecha), delta.dot(frente))


func rumbo(j: Jugador) -> float:
	var hacia := objetivo.global_position - j.global_position
	return atan2(-hacia.x, -hacia.z)


func desplazar(j: Jugador, entrada: Vector3) -> Vector3:
	# W/S controlan distancia y A/D recorren la tangente. Frenar antes de
	# empujar al rival con la cápsula. La física resuelve paredes y escalones.
	var hacia := Rbx.flat(objetivo.global_position - j.global_position)
	var avance := hacia.normalized()
	var local := Basis(Vector3.UP, -j.yaw) * entrada
	var radial := -local.z
	if radial > 0.0:
		radial *= smoothstep(2.12, 3.2, hacia.length())
	return avance * radial + avance.cross(Vector3.UP) * local.x


func abrir(j: Jugador, atacante: Node3D) -> void:
	_atacante = atacante
	_limite = j.reloj + 0.86
	j.notify("¡Contraataque!")


func vulnerable(o, t: float) -> bool:
	return t <= _limite and is_instance_valid(_atacante) and _atacante == o and _atacante.en_pie()


func consumir(o, t: float) -> bool:
	if not vulnerable(o, t):
		return false
	_atacante = null
	return true
