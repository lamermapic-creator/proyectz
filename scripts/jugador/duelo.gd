extends RefCounted
## Paso defensivo y respuesta. El cuerpo sigue usando la cápsula de Jugador.
## Los tiempos usan el reloj de simulación, también durante los impactos.
const DURACION := 0.36
const COSTE := 12.0
const REARME := 0.62
var inicio := -10.0
var direccion := Vector3.ZERO
var distancia := 0.0
var pendiente := ""
var arma := ""
var rival: Node3D
var limite := -10.0


func activo(t: float) -> bool:
	return direccion != Vector3.ZERO and t - inicio < DURACION


func esquivar(j, rumbo: Vector3) -> bool:
	var a = j.arsenal
	if j.reloj - inicio < REARME or not a.cc_puede(true) or a.interfaz.abierto() \
			or not a.cambio_mochila.is_empty() or j._despegue >= 0.0 or j.free_mouse \
			or j.profundidad_agua > 1.25 or j.firing or a.pending_shot != null:
		return false
	if not j.estamina_infinita and j.stamina < COSTE:
		j.notify("Estás agotado")
		return false
	# Permitir salir de la recuperación, nunca saltarse el contacto pendiente.
	var ac = a.cc.accion
	if ac != null:
		if not a.cc_golpes.is_empty() or (j.reloj - ac.t0) < ac.dur * 0.68:
			return false
		a.cc.accion = null
	if a.recargando > 0.0:
		a.recargando = 0.0
		a.anim.cancelar_recarga()
	a.cancelar_pedidos()
	a.cc_espacio(false)
	a.cc.bloqueo = false
	if not j.estamina_infinita:
		j.stamina -= COSTE
	inicio = j.reloj
	var frente := Rbx.flat(Rbx.look(j.root_cf())).normalized()
	direccion = Rbx.flat(rumbo).normalized() if rumbo.length() > 0.25 else -frente
	distancia = lerpf(2.30, 2.02, absf(direccion.dot(frente)))
	j._frenar_combate_hasta = inicio + DURACION
	j._vel_giro_cuerpo = 0.0
	pendiente = ""
	rival = null
	Efectos.sonido(j, "Swing", j.global_position, 0.28, 0.82)
	return true


func paso(j) -> void:
	if direccion == Vector3.ZERO:
		return
	var a = j.arsenal
	if not a.cc_puede(true) or a.interfaz.abierto() or not a.cambio_mochila.is_empty():
		direccion = Vector3.ZERO
		pendiente = ""
		rival = null
	elif not activo(j.reloj):
		direccion = Vector3.ZERO
		var pedido := pendiente
		pendiente = ""
		if arma == a.equipado:
			if pedido == "golpe":
				a.accion_primaria(true)
			elif pedido == "patada":
				a.patada()


func reservar(j, tipo: String) -> void:
	if j.reloj - inicio >= 0.13:
		pendiente = tipo
		arma = j.arsenal.equipado


func velocidad(t: float, dt: float, marcha: Vector3) -> Vector3:
	# Integrar la curva de distancia para que el paso mida lo mismo a 30 y 120 Hz.
	var u := (t - inicio) / DURACION
	var anterior := smoothstep(0.0, 0.90, u - dt / DURACION)
	var avance := smoothstep(0.0, 0.90, u) - anterior
	return direccion * distancia * avance / dt + marcha * smoothstep(0.72, 1.0, u)


func inclinacion(j) -> Vector3:
	var u: float = (j.reloj - inicio) / DURACION
	var local: Vector3 = j.global_basis.inverse() * direccion
	var carga := smoothstep(0.0, 0.24, u) * (1.0 - smoothstep(0.38, 1.0, u))
	var freno := smoothstep(0.37, 0.68, u) * (1.0 - smoothstep(0.68, 1.0, u))
	var lado := local.x * (carga - freno * 0.43)
	# La marcha mantiene las plantas. El torso se aparta y recupera el equilibrio.
	return Vector3((-0.29 + local.z * 0.19) * carga, -lado * 0.23, -lado * 0.33)


func abrir(j, atacante: Node3D) -> void:
	rival = atacante
	limite = j.reloj + 0.86
	j.notify("¡Contraataque!")


func vulnerable(objetivo, t: float) -> bool:
	return t <= limite and is_instance_valid(rival) and rival == objetivo and rival.en_pie()


func consumir(objetivo, t: float) -> bool:
	if not vulnerable(objetivo, t):
		return false
	rival = null
	return true
