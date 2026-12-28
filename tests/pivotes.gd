extends SceneTree
## Giros del jugador real en suelo plano. Medir solo entre contactos consecutivos.
var fallos := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] in ["30", "60", "120"]:
		Engine.physics_ticks_per_second = int(args[0])
	probar.call_deferred()

func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(200, 1, 200)
	col.shape = forma
	piso.add_child(col)
	mundo.add_child(piso)
	piso.position.y = -0.5
	var j := load("res://escenas/jugador.tscn").instantiate() as Jugador
	mundo.add_child(j)
	for i in 10:
		await process_frame
	j.arsenal.dar_arma("Rifle", true)
	j.arsenal._equipar("Rifle")
	j.arsenal.switching = null
	var a := j.arsenal.anim
	for caminar in [false, true]:
		j.teletransportar(Vector3.ZERO, 0.0)
		for i in 40:
			await process_frame
		var e := InputEventKey.new()
		e.physical_keycode = KEY_W
		e.pressed = caminar
		Input.parse_input_event(e)
		var previas := {}
		var giros := 0.0
		var giro_max := 0.0
		var distancia := 0.0
		var sin_apoyo := 0
		var levantados := {}
		var cuerpo := 0.0
		var previo := j.rotation.y
		var error := 0.0
		var hz := Engine.physics_ticks_per_second
		for rumbo in [90, -45, 135, 0]:
			j.yaw = deg_to_rad(rumbo)
			for i in hz:
				await process_frame
				cuerpo += absf(wrapf(j.rotation.y - previo, -PI, PI))
				previo = j.rotation.y
				var contactos := 0
				for k in ["L", "R"]:
					var f: Dictionary = a.feet[k]
					if f.swing != null:
						previas.erase(k)
						levantados[k] = true
						continue
					contactos += 1
					var bota := a._bota_izq if k == "L" else a._bota_der
					var angulo: float = f.yaw
					error = maxf(error, absf(wrapf(angulo - j.rotation.y, -PI, PI)))
					if previas.has(k):
						var delta := absf(wrapf(angulo - previas[k].yaw, -PI, PI))
						giros += delta
						giro_max = maxf(giro_max, delta)
						distancia += Rbx.flat(bota - previas[k].p).length()
					previas[k] = {"yaw": angulo, "p": bota}
				if contactos == 0:
					sin_apoyo += 1
		print("GIROS andar=", caminar, " cuerpo=", rad_to_deg(cuerpo), " botas=", rad_to_deg(giros), " pico=", rad_to_deg(giro_max), " desfase=", rad_to_deg(error), " arrastre=", distancia, " aire=", sin_apoyo, " pies=", levantados)
		var estable := sin_apoyo == 0 and error < deg_to_rad(68.0)
		var desliza := distancia > (6.1 if caminar else 1.35)
		var rota := giros > deg_to_rad(160.0 if caminar else 1.0)
		if cuerpo < TAU or levantados.size() != 2 or not estable or desliza or rota:
			fallos += 1
	print("PIVOTES fallos=", fallos)
	quit(fallos)
