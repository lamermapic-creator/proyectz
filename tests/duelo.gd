extends SceneTree
## Dos situaciones idénticas con y sin espacio para salir del golpe.
var fallos := 0
var pies := Vector3(-100, 0, 100)
var j: Jugador
var z: Zombi
var nivel: Node3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] in ["30", "60", "120"]:
		Engine.physics_ticks_per_second = int(args[0])
	probar.call_deferred()


func comprobar(ok: bool, caso: String) -> void:
	if not ok:
		print("MAL ", caso)
		fallos += 1


func esperar(segundos: float) -> void:
	var fin := j.reloj + segundos
	while j.reloj < fin:
		await physics_frame


func pared(posicion: Vector3, medidas: Vector3) -> StaticBody3D:
	var muro := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = medidas
	muro.add_child(col)
	muro.position = posicion
	nivel.add_child(muro)
	return muro


func enfrentar() -> void:
	j.teletransportar(pies, 0.0)
	var director: DirectorZombis = nivel.get_node("Zombis")
	z = director.crear_zombi(pies + Vector3.FORWARD * 2.55, 180.0, false)
	z.set_physics_process(false)
	await esperar(0.20)
	z.alerta = 1.0
	z._cambiar(Zombi.Estado.ATACAR)
	z.set_physics_process(true)
	await esperar(0.23)


func probar() -> void:
	var mitad := Vector3.ONE * 0.5
	var cruce := Arsenal._contacto_miembro(Vector3(-0.9, 0.64, 0.64), Vector3(0.9, 0.64, 0.64), mitad, 0.24)
	comprobar(cruce.is_finite(), "barrido que roza la esquina entre dos cuadros")
	var aire := Arsenal._contacto_miembro(Vector3(-0.9, 0.70, 0.70), Vector3(0.9, 0.70, 0.70), mitad, 0.24)
	comprobar(not aire.is_finite(), "sin impacto en la esquina exterior")
	seed(27)
	nivel = load("res://escenas/pruebas_movimiento.tscn").instantiate()
	nivel.set_meta("sin_zombis", true)
	root.add_child(nivel)
	current_scene = nivel
	j = nivel.get_node("Jugador")
	await esperar(0.4)
	j.estamina_infinita = false
	j.stamina = 1.0
	comprobar(not j.duelo.esquivar(j, Vector3.RIGHT), "sin estamina")
	j.stamina = 100.0
	await enfrentar()
	var salud := j.health
	var energia := j.stamina
	comprobar(j.duelo.esquivar(j, Vector3.RIGHT), "iniciar esquiva")
	comprobar(j.stamina == energia - j.duelo.COSTE and not j.duelo.esquivar(j, Vector3.LEFT), "coste y rearme")
	await esperar(0.26)
	comprobar(j.health == salud and j.duelo.vulnerable(z, j.reloj), "esquiva lateral sin daño")
	j.arsenal.accion_primaria(true)
	# Medir al terminar la esquiva, antes de que el paso del puñetazo
	# devuelva al jugador hacia el rival.
	while j.duelo.activo(j.reloj):
		await physics_frame
	var paso := j.global_position.x - pies.x
	comprobar(absf(paso - 2.30) < 0.10 and j.arsenal.cc.accion != null, "paso y golpe reservado")
	await esperar(0.50)
	print("RESPUESTA paso=", paso, " impacto=", j.arsenal.cc_ultimo_impacto, " giro=", j.rotation.y)
	comprobar(not z.en_pie() and not j.duelo.vulnerable(z, j.reloj) and j.arsenal.cc_ultimo_impacto.get("contraataque", false), "contraataque con contacto")
	z.queue_free()
	await esperar(0.8)
	var muro := pared(pies + Vector3(1.3, 3, 0), Vector3(0.4, 7, 8))
	await enfrentar()
	salud = j.health
	comprobar(j.duelo.esquivar(j, Vector3.RIGHT), "segundo paso")
	await esperar(0.29)
	comprobar(j.health < salud and not j.duelo.vulnerable(z, j.reloj), "la pared impide escapar")
	muro.queue_free()
	z.queue_free()
	await esperar(0.6)
	await enfrentar()
	salud = j.health
	var vida := z.health
	pared(pies + Vector3(0, 3, -4.3), Vector3(8, 7, 0.4))
	z.empujar(Vector3.FORWARD * 40, 1.0)
	await esperar(0.44)
	comprobar(j.health == salud and z.estado != Zombi.Estado.ATACAR, "interrupción del ataque")
	comprobar(z.health < vida and z.health >= vida - 23.0, "impacto contra pared")
	vida = z.health
	await esperar(0.3)
	comprobar(z.health == vida, "sin daño repetido")
	comprobar(not z.ceder_equilibrio(0.55, false) and z.ceder_equilibrio(0.55, false), "presión acumulada")
	var boton := InputEventJoypadButton.new()
	boton.button_index = JOY_BUTTON_RIGHT_SHOULDER
	boton.pressed = true
	j._unhandled_input(boton)
	comprobar(j.duelo.activo(j.reloj) and j.duelo.direccion.z > 0.9, "mando sin palanca retrocede")
	z.queue_free()
	await esperar(0.7)
	await enfrentar()
	salud = j.health
	var mano: Node3D = z.rig.P.RightLowerArm
	z.recibir_disparo(14.0, "RightLowerArm", Vector3.FORWARD * 12.0, mano.global_position)
	await esperar(0.30)
	comprobar(j.health == salud and z.estado != Zombi.Estado.ATACAR, "disparo al brazo interrumpe")
	z.queue_free()
	await esperar(0.35)
	await enfrentar()
	salud = j.health
	j.aiming = true
	j._apuntar_pedido = true
	j.arsenal.cc_espacio(true)
	await esperar(0.30)
	comprobar(j.health == salud and j.duelo.vulnerable(z, j.reloj), "parada a tiempo permite responder")
	comprobar(not j.duelo.consumir(j, j.reloj), "no transferir la respuesta a otro objetivo")
	comprobar(j.duelo.consumir(z, j.reloj) and not j.duelo.consumir(z, j.reloj), "una respuesta por parada")
	j.arsenal.cc_espacio(false)
	j.aiming = false
	j._apuntar_pedido = false
	z.queue_free()
	await esperar(0.35)
	j.teletransportar(pies, 0.0)
	j.set_stance(1)
	await esperar(0.5)
	var director: DirectorZombis = nivel.get_node("Zombis")
	z = director.crear_zombi(pies + Vector3.FORWARD * 2.65, 0.0, false)
	await esperar(0.25)
	comprobar(z.espalda_expuesta(j), "acercamiento agachado a la espalda")
	j.arsenal.punetazo()
	await esperar(0.54)
	comprobar(not z.en_pie() and j.arsenal.cc_ultimo_impacto.get("emboscada", false), "derribo desde sigilo")
	print("DUELO hz=", Engine.physics_ticks_per_second, " fallos=", fallos)
	quit(int(fallos != 0))
