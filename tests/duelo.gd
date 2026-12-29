extends SceneTree
## Anclaje, contacto real, interrupción, parada y ataque por la espalda.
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
	probar_clips()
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
	await probar_guardia()
	await enfrentar()
	var salud := j.health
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


func probar_guardia() -> void:
	j.teletransportar(pies, 0.0)
	var director: DirectorZombis = nivel.get_node("Zombis")
	var centro := director.crear_zombi(pies + Vector3(0, 0, -3.5), 180.0, false)
	var derecha := director.crear_zombi(pies + Vector3(2.8, 0, -3.1), 180.0, false)
	for rival in [centro, derecha]:
		rival.set_physics_process(false)
	await esperar(0.3)
	j.aiming = true
	j._apuntar_pedido = true
	await esperar(0.18)
	comprobar(j.duelo.objetivo == centro, "fijar el rival de frente")
	comprobar(j.arsenal._hud.marca.visible, "indicador en pantalla")
	var boton := InputEventJoypadButton.new()
	boton.button_index = JOY_BUTTON_DPAD_RIGHT
	boton.pressed = true
	j._unhandled_input(boton)
	await esperar(0.32)
	comprobar(j.duelo.objetivo == derecha and j.rotation.y < -0.22, "cruceta y giro del cuerpo")
	var blanco := j.arsenal.cc_blanco(4.6)
	comprobar(not blanco.is_empty() and blanco[1] == derecha, "conservar blanco aunque haya otro más cerca")
	if j.duelo.anclado():
		var lateral := j.duelo.desplazar(j, Basis(Vector3.UP, j.yaw) * Vector3.RIGHT)
		comprobar(absf(lateral.dot(derecha.global_position - j.global_position)) < 0.001 and lateral.length() > 0.99, "paso tangencial")
	var rueda := InputEventMouseButton.new()
	rueda.button_index = MOUSE_BUTTON_WHEEL_DOWN
	rueda.pressed = true
	var zoom := j.zoom_cam
	j._unhandled_input(rueda)
	await esperar(0.20)
	comprobar(j.duelo.objetivo == centro and j.zoom_cam == zoom, "rueda cambia objetivo sin zoom")
	# Volver a seleccionar al otro rival con el puño ya en marcha.
	await esperar(0.22)
	var salud_centro := centro.health
	var salud_derecha := derecha.health
	j.arsenal.accion_primaria(true)
	j._unhandled_input(boton)
	await esperar(0.07)
	comprobar(j.duelo.objetivo == derecha and j.arsenal.impacto.blanco_de_pie() == centro, "el cambio se aplica al siguiente golpe")
	var anterior := 0.0
	while j.arsenal.cc.accion != null:
		var fase := ImpactoCC.fase(j.arsenal.cc.accion, j.reloj)
		comprobar(fase >= anterior - 0.0001, "la pose no retrocede al tocar")
		anterior = fase
		await physics_frame
	comprobar(centro.health < salud_centro and derecha.health == salud_derecha, "el puño toca al rival original")
	j.teletransportar(pies, 0.0)
	await esperar(0.24)
	var muro := pared(pies + Vector3(0, 3, -1.75), Vector3(1.4, 7, 0.3))
	await esperar(0.24)
	comprobar(j.duelo.objetivo == derecha, "soltar al quedar detrás de una pared")
	derecha.queue_free()
	await esperar(0.18)
	comprobar(not j.duelo.anclado(), "descartar al rival eliminado")
	muro.queue_free()
	await esperar(0.24)
	comprobar(j.duelo.objetivo == centro, "recuperar al rival visible")
	j.aiming = false
	j._apuntar_pedido = false
	await esperar(0.10)
	comprobar(not j.duelo.anclado() and not j.arsenal._hud.marca.visible, "soltar guardia")
	var hombro := j.side
	boton.button_index = JOY_BUTTON_RIGHT_SHOULDER
	j._unhandled_input(boton)
	comprobar(j.side == -hombro, "RB/R1 cambia de hombro")
	j.arsenal._equipar("Pistola")
	j.arsenal.switching = null
	j.aiming = true
	j._apuntar_pedido = true
	await esperar(1.0)
	comprobar(not j.duelo.anclado(), "apuntado manual con pistola")
	j.aiming = false
	j._apuntar_pedido = false
	j.arsenal._equipar("")
	j.arsenal.switching = null
	centro.queue_free()
	await esperar(0.7)


func probar_clips() -> void:
	var clips := CombateCC.PUNOS + CombateCC.PATADA + CombateCC.PISOTON + [CombateCC.SUELO]
	for lista in CombateCC.EMPUJON.values():
		clips.append_array(lista)
	for arma in Arsenal.CONTACTO_ARMA:
		var arcos: Array = CombateCC.GOLPES.get(arma, [])
		comprobar(arcos.size() == 3, "tres trayectorias de " + arma)
		clips.append_array(arcos)
	var nombres := {}
	for clip in clips:
		nombres[clip.nombre] = true
		comprobar(clip.dur > 0 and clip.golpe > 0 and clip.golpe < 1, "contacto de " + clip.nombre)
		var previo := 0.0
		for i in CombateCC.N:
			var pose := CombateCC.pose(clip, float(i) / (CombateCC.N - 1))
			var avance := float(pose.avance)
			comprobar(avance >= previo - 0.0001, "apoyo de " + clip.nombre)
			previo = avance
			for v in pose.values():
				comprobar(is_finite(v), "curva de " + clip.nombre)
	comprobar(nombres.size() == 37 and nombres.size() == clips.size(), "37 acciones de Blender sin nombres duplicados")
