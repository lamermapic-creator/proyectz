extends SceneTree

var fallos := 0


func _initialize() -> void:
	var argumentos := OS.get_cmdline_user_args()
	if not argumentos.is_empty() and argumentos[0] in ["30", "60", "120"]:
		Engine.physics_ticks_per_second = int(argumentos[0])
	probar.call_deferred()


func comprobar(ok: bool, caso: String) -> void:
	if not ok:
		printerr("MAL ", caso)
		fallos += 1


func caja(pos: Vector3, tam: Vector3) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	col.shape = forma
	cuerpo.add_child(col)
	current_scene.add_child(cuerpo)
	cuerpo.position = pos
	return cuerpo


func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	caja(Vector3.DOWN * 0.25, Vector3(100, 0.5, 100))
	var j := load("res://escenas/jugador.tscn").instantiate() as Jugador
	mundo.add_child(j)
	for i in 5:
		await physics_frame
	for hz in [30, 60, 120]:
		var v := Vector3.ZERO
		for i in hz:
			v = Jugador.Locomocion.avanzar(v, Vector3.FORWARD * 5.1, 0, 1.0 / hz)
		comprobar(is_equal_approx(v.length(), 5.1), "marcha a %d Hz" % hz)
		var giro := Jugador.Locomocion.avanzar(v, Vector3.BACK * 5.1, 0, 1.0 / hz)
		comprobar(giro.z < 0.0 and giro.z > v.z, "inversión a %d Hz" % hz)
		for i in ceili(hz * 0.16):
			v = Jugador.Locomocion.avanzar(v, Vector3.ZERO, 0, 1.0 / hz)
		comprobar(v.is_zero_approx(), "parada a %d Hz" % hz)
	# En WA/WD la carrera previa debe avanzar en ambos ejes desde la
	# primera muestra, sin corregir toda la desviación al despegar.
	for lado in [-1.0, 1.0]:
		for paso in [true, false]:
			var origen := Vector3(0, 3.1, 2.8)
			var borde := Vector3(lado * 2.8, 1.43, 0)
			var datos := {"kind": "vault", "paso": paso, "edge": borde, "dir": Vector3.FORWARD,
				"h": 1.43, "topY": 1.43, "depth": 1.42, "landY": 0.0, "pEnd": borde + Vector3(0, 3.1, -0.71)}
			var recorrido := Jugador.TrayectoriaParkour.new()
			recorrido.preparar(datos, origen, Vector3(lado, 0, -1) * 6.0)
			var anterior := origen
			for i in range(1, 61):
				var posicion := recorrido.evaluar(datos.dur * i / 60.0, datos)
				if i == 1:
					comprobar(posicion.x * lado > 0.01, "inercia lateral al entrar")
				comprobar((posicion.x - anterior.x) * lado >= -0.001 and posicion.z <= anterior.z + 0.001, "avance diagonal continuo")
				anterior = posicion
			comprobar(absf(anterior.x - borde.x) < 0.001, "alineación final")
	var x := -30.0
	for altura in [1.6, 2.8, 3.55]:
		for velocidad in [0.0, 14.9]:
			x += 8.0
			caja(Vector3(x, altura / 2, -0.5), Vector3(5, altura, 1))
			j.teletransportar(Vector3(x, 0, 1.2 if velocidad == 0 else 4.1), 0)
			for i in 6:
				await physics_frame
			j.vel_real = Vector3.FORWARD * velocidad
			var plan = j.find_vault()
			if plan == null or plan.kind != "vault" or not j.start_vault(plan):
				comprobar(false, "inicio de valla %s a %s" % [altura, velocidad])
				continue
			var retroceso := false
			var anterior := j.position.z
			for i in 130:
				await physics_frame
				retroceso = retroceso or j.position.z > anterior + 0.01
				anterior = j.position.z
				if j.vaulting == null:
					break
			comprobar(j.position.distance_to(plan.trayectoria.puntos[-1]) < 0.01, "integrar una sola vez al aterrizar")
			print("Valla ", altura, " velocidad ", velocidad, " fin ", j.position)
			comprobar(not retroceso and j.position.z < -2 and j.en_suelo, "cruce de valla %s a %s" % [altura, velocidad])
	j.teletransportar(Vector3(30, 0, 1.4), 0)
	caja(Vector3(30, 1.3, -0.5), Vector3(6, 2.6, 1))
	caja(Vector3(30, 3.2, -2.6), Vector3(5, 0.4, 1.2))
	for i in 5:
		await physics_frame
	var bloqueado = j.find_vault()
	var reserva := j.stamina
	comprobar(bloqueado == null or not j.start_vault(bloqueado), "destino ocupado")
	comprobar(j.stamina == reserva and j.collision_layer != 0, "rechazo sin coste")
	# Al pasar de un borde a caída libre se conserva un único despegue.
	j.teletransportar(Vector3(0, 2, 12), 0)
	j._set_estado("Freefall")
	j.en_suelo = false
	j._ultimo_apoyo = j.ahora() - 0.04
	j.jump_or_vault()
	for i in 3:
		await physics_frame
	comprobar(j.estado == "Jumping" and j.velocity.y > 0, "salto al dejar el borde")
	j.teletransportar(Vector3(0, 0.33, 12), 0)
	j._set_estado("Freefall")
	j.en_suelo = false
	j.velocity = Vector3.DOWN * 8.0
	j.jump_prep_t = -1.0
	j.jump_or_vault()
	var salto_al_llegar := false
	for i in 25:
		await physics_frame
		salto_al_llegar = salto_al_llegar or j.estado == "Jumping"
	comprobar(salto_al_llegar, "pulsación antes de aterrizar")
	print("LOCOMOCION_PARKOUR hz=", Engine.physics_ticks_per_second, " fallos=", fallos)
	quit(fallos)
