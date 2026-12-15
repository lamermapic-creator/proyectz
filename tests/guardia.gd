extends SceneTree
## Integración a 60 Hz. El giro en guardia deja libre la cámara.
var fallos := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, caso: String) -> void:
	if not ok:
		print("MAL ", caso)
		fallos += 1


func probar() -> void:
	var nivel := (load("res://escenas/pruebas_movimiento.tscn") as PackedScene).instantiate()
	nivel.set_meta("sin_zombis", true)
	root.add_child(nivel)
	current_scene = nivel
	for i in 30:
		await process_frame
	var j: Jugador = nivel.get_node("Jugador")
	var director: DirectorZombis = nivel.get_node("Zombis")
	var pies := Vector3(-100, 0, 100)
	j.teletransportar(pies, 0.0)
	j.arsenal._equipar("Pistola")
	j.arsenal.switching = null
	var cerca := director.crear_zombi(pies + Vector3.RIGHT * 5, 0, false)
	var otro := director.crear_zombi(pies + Vector3.LEFT * 9, 0, false)
	for z in [cerca, otro]:
		z.set_physics_process(false)
	for i in 80:
		await process_frame
	comprobar(j._amenaza == cerca and absf(j.rotation.y + PI/2) < 0.04, "giro al más cercano")
	comprobar(absf(j.yaw) < 0.001, "cámara independiente")
	var pared := StaticBody3D.new()
	var caja := CollisionShape3D.new()
	caja.shape = BoxShape3D.new()
	caja.shape.size = Vector3(0.3, 7, 4)
	pared.add_child(caja)
	pared.position = pies + Vector3(2.5, 3, 0)
	nivel.add_child(pared)
	for i in 8:
		await process_frame
	comprobar(j._amenaza == otro, "pared oculta al más cercano")
	j.aiming = true
	await process_frame
	comprobar(j._amenaza == null, "prioridad manual")
	j.aiming = false
	j.arsenal.last_shot = j.reloj
	for i in 12:
		await process_frame
	comprobar(j._amenaza == null, "sin tirones entre disparos")
	for i in 24:
		await process_frame
	comprobar(j._amenaza == otro, "recuperar guardia")
	otro.estado = Zombi.Estado.CAIDO
	for i in 8:
		await process_frame
	comprobar(j._amenaza == null, "excluir caído")
	otro.estado = Zombi.Estado.DEAMBULAR
	otro.global_position.x = pies.x - 14.0
	for i in 8:
		await process_frame
	comprobar(j._amenaza == null, "fuera de alcance")
	j._carrera_hasta = j.reloj + Jugador.PAUSA_TRAS_CARRERA
	j._apuntar_pedido = true
	await process_frame
	comprobar(not j.aiming, "evitar solapar carrera y apuntado")
	for i in 4:
		await process_frame
	comprobar(j.aiming and j.reloj < j._carrera_hasta, "apuntar antes del montaje")
	j._apuntar_pedido = false
	j.aiming = false
	for lado in [KEY_A, KEY_D]:
		var tecla := InputEventKey.new()
		tecla.physical_keycode = lado
		tecla.pressed = true
		Input.parse_input_event(tecla)
		for i in (60 if lado == KEY_A else 9):
			await process_frame
		comprobar(j.vel_real.x < -2.8 if lado == KEY_A else j.vel_real.x > 0, "inversión lateral en 150 ms")
		tecla.pressed = false
		Input.parse_input_event(tecla)
	for nombre in Armas.WEAPONS:
		j.arsenal.dar_arma(nombre, false)
		j.arsenal._equipar(nombre)
		await process_frame
		comprobar(j.arsenal._hud.mira.modelo == nombre, "retícula " + nombre)
	print("GUARDIA fallos=", fallos)
	quit(fallos)
