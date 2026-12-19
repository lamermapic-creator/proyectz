extends SceneTree

func _initialize() -> void:
	probar.call_deferred()

func tecla(codigo: Key, activa: bool) -> void:
	var entrada := InputEventKey.new()
	entrada.keycode = codigo
	entrada.physical_keycode = codigo
	entrada.pressed = activa
	Input.parse_input_event(entrada)

func probar() -> void:
	change_scene_to_file("res://escenas/pruebas_movimiento.tscn")
	await scene_changed
	var j: Jugador = current_scene.get_node("Jugador")
	j.teletransportar(Vector3(-100, 0, 100), 0.0)
	j.arsenal.dar_arma("Rifle", true)
	j.arsenal._equipar("Rifle")
	j.arsenal.switching = null
	var fallos := 0
	var periodos: Array[float] = []
	for apuntando in [false, true]:
		j.teletransportar(Vector3(-100, 0, 100), 0.0)
		var medida := await comprobar_marcha(j, apuntando)
		fallos += int(not medida.ok)
		periodos.append(medida.periodo)
	if periodos[0] > periodos[1] * 0.94 or periodos[0] <= 0:
		printerr("MAL la marcha con arma baja debe completar antes el ciclo")
		fallos += 1
	print("MARCHA_ARMADA modos=2 fallos=", fallos)
	quit(fallos)


func comprobar_marcha(j: Jugador, apuntando: bool) -> Dictionary:
	var a := j.arsenal.anim
	var dt := maxf(0.001, j.get_process_delta_time())
	for i in roundi(65.0 / 60.0 / dt):
		j.aiming = apuntando
		await process_frame
	var reposo: float = j.rig.P.LowerTorso.global_position.y - j.global_position.y
	var caida := 0.0
	var margen := INF
	var altura := 0.0
	var amplitud := 0.0
	var maximo_lateral := 0.0
	var velocidad := 0.0
	var sin_apoyo := 0
	var clips_vistos := {}
	var flexion_minima := INF
	var cruces := 0
	var giro_torso := 0.0
	var inclinacion_torso := 0.0
	var salto_del_pie := 0.0
	var pies_previos := {}
	var apoyos_previos := {}
	var arrastre := 0.0
	var suma_periodos := 0.0
	var cuadros_estables := 0
	var huellas := {}
	var zancadas: Array[float] = []
	var velocidad_esperada := 2.45 if apuntando else 3.10
	for codigo in [KEY_A, KEY_D, KEY_A, KEY_D]:
		huellas.clear()
		tecla(codigo, true)
		for i in roundi(68.0 / 60.0 / dt):
			j.aiming = apuntando
			await process_frame
			caida = maxf(caida, reposo - (j.rig.P.LowerTorso.global_position.y - j.global_position.y))
			maximo_lateral = maxf(maximo_lateral, a.lat_k)
			for nombre in ["LeftFoot", "RightFoot"]:
				var bota: Node3D = j.rig.P[nombre]
				var pos := bota.global_position
				if pies_previos.has(nombre):
					salto_del_pie = maxf(salto_del_pie, pos.distance_to(pies_previos[nombre]))
				var fase_pie: Dictionary = a.feet.L if nombre == "LeftFoot" else a.feet.R
				var apoyado := not bool(fase_pie.get("anim_paso", false))
				# process_frame se emite antes de animar. Comparar dos poses terminadas
				# evita mezclar la ubicación física nueva con el pie del cuadro previo.
				var dibujado := a._bota_izq if nombre == "LeftFoot" else a._bota_der
				# Medir contactos reales. El controlador puede adelantar el despegue
				# aunque el periodo teórico siga siendo correcto.
				if apoyado and apoyos_previos.get(nombre) == null and i * dt > 0.22:
					if huellas.has(nombre):
						zancadas.append(Rbx.flat(dibujado - huellas[nombre]).length())
					huellas[nombre] = dibujado
				if apoyado and apoyos_previos.get(nombre) != null:
					arrastre += Rbx.flat(dibujado - apoyos_previos[nombre]).length()
				apoyos_previos[nombre] = dibujado if apoyado else null
				pies_previos[nombre] = pos
			if a.lat_k > 0.65:
				var velocidad_actual := j.vel_real.length()
				velocidad = maxf(velocidad, velocidad_actual)
				if a.lat_k > 0.89 and velocidad_actual > velocidad_esperada - 0.06:
					suma_periodos += a.ritmo_periodo
					cuadros_estables += 1
				var pecho: Node3D = j.rig.P.UpperTorso
				var frente := Rbx.flat(-pecho.global_basis.z).normalized()
				giro_torso = maxf(giro_torso, rad_to_deg(frente.angle_to(-j.global_basis.z)))
				inclinacion_torso = maxf(inclinacion_torso, rad_to_deg(pecho.global_basis.y.angle_to(Vector3.UP)))
				for pie in [a.feet.L, a.feet.R]:
					if pie.has("paso_lateral"):
						clips_vistos[bool(pie.paso_lateral.guia)] = true
				if bool(a.feet.L.get("anim_paso", false)) and bool(a.feet.R.get("anim_paso", false)):
					sin_apoyo += 1
				for nombre in ["LeftKnee", "RightKnee"]:
					var rodilla: RigPersonaje.Motor = j.rig.M[nombre]
					var angulo := rad_to_deg(rodilla.transform.basis.get_rotation_quaternion().get_angle())
					flexion_minima = minf(flexion_minima, angulo)
				var izq: Vector3 = j.rig.P.LeftFoot.global_position
				var der: Vector3 = j.rig.P.RightFoot.global_position
				var separacion := (der - izq).dot(j.global_basis.x)
				if separacion < -0.025:
					cruces += 1
				margen = minf(margen, separacion)
				amplitud = maxf(amplitud, separacion)
				altura = maxf(altura, absf(der.y - izq.y))
		tecla(codigo, false)
	var periodo := suma_periodos / maxi(cuadros_estables, 1)
	print("APOYO apuntando=", apuntando, " arrastre acumulado=", arrastre, " periodo=", periodo)
	print("MARCHA_AD apuntando=", apuntando, " velocidad=", velocidad, " separación mínima=", margen, " ancho=", amplitud, " sin apoyo=", sin_apoyo, " clips=", clips_vistos.size(), " flexión mínima=", flexion_minima, " cruces=", cruces)
	print("Descenso de pelvis ", caida)
	print("MARCHA_TORSO apuntando=", apuntando, " giro=", giro_torso, " inclinación=", inclinacion_torso, " distancia máxima por cuadro=", salto_del_pie)
	zancadas.sort()
	var mediana := 0.0
	if not zancadas.is_empty():
		var centro := (zancadas.size() - 1) * 0.5
		mediana = (zancadas[floori(centro)] + zancadas[ceili(centro)]) * 0.5
	print("ZANCADA apuntando=", apuntando, " mediana=", mediana, " muestras=", zancadas.size())
	var paso_correcto := mediana > 1.10 and zancadas.size() >= 3 and margen > 0.30 and cruces == 0
	var estable := caida < 0.22 and maximo_lateral > 0.9 and paso_correcto and amplitud < 1.9 and altura < 0.55 and sin_apoyo == 0 and clips_vistos.size() == 2 and flexion_minima > 15.0
	var torso_erguido := giro_torso < 7.0 and inclinacion_torso < 5.0
	var planta_estable := arrastre < (5.2 if apuntando else 4.2)
	var fluido := salto_del_pie < minf(0.42, 0.09 + 10.0 * dt)
	var ritmo_ok := cuadros_estables > 0 and absf(velocidad - velocidad_esperada) < 0.05
	return {"ok": estable and planta_estable and torso_erguido and fluido and ritmo_ok, "periodo": periodo}
