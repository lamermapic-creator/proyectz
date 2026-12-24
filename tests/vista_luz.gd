extends SceneTree
## Vista según luz y sombra. godot --headless --fixed-fps 60 -s tests/vista_luz.gd
## Sin CicloDiaNoche el factor es 1. Con ciclo: día > luna llena > luna nueva,
## y la exposición directa supera a la sombra o el techo.

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if ok:
		print("  [bien] ", texto)
	else:
		fallos += 1
		printerr("MAL vista_luz: ", texto)


func esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


func cargar(ruta: String) -> void:
	Zombi.ciegos = false
	Zombi.sordos = false
	ExposicionLuz.invalidar()
	change_scene_to_file(ruta)
	await scene_changed
	await esperar(16)


func probar() -> void:
	await cargar("res://escenas/pruebas_movimiento.tscn")
	var zona := current_scene
	comprobar(zona.get_node_or_null("CicloDiaNoche") == null, "la Zona de pruebas no tiene CicloDiaNoche")
	comprobar(not ExposicionLuz.hay_ciclo(zona), "ExposicionLuz no encuentra ciclo en la Zona de pruebas")
	var factor_zona := ExposicionLuz.factor_jugador(zona)
	comprobar(factor_zona == 1.0, "sin ciclo el factor es exactamente 1.0 (%.4f)" % factor_zona)
	var dz_zona := zona.get_node_or_null("Zombis") as DirectorZombis
	if dz_zona:
		comprobar(dz_zona.factor_luz_jugador() == 1.0, "el director de la Zona de pruebas expone factor 1.0")
	var j_zona := zona.get_node("Jugador") as Jugador
	j_zona.invencible = true
	if dz_zona:
		var pies_z := j_zona.global_position - Vector3(0, j_zona.center_cur, 0)
		var zv := dz_zona.crear_zombi(pies_z + Vector3(-14, 0, 0), -90.0, false)
		await esperar(8)
		var ve_zona := zv._cuanto_ve()
		comprobar(ve_zona > 0.0, "en la Zona de pruebas el zombi sigue viendo de frente (%.3f)" % ve_zona)
	var ciclo_tardio := CicloDiaNoche.new()
	ciclo_tardio.name = "CicloTardio"
	zona.add_child(ciclo_tardio)
	await esperar(2)
	comprobar(ExposicionLuz.hay_ciclo(zona), "si el ciclo entra tarde en el grupo, la consulta lo encuentra")
	ciclo_tardio.queue_free()
	await esperar(2)
	ExposicionLuz.invalidar()

	await cargar("res://escenas/barrio_canal.tscn")
	var barrio := current_scene
	var ciclo := barrio.get_node_or_null("CicloDiaNoche") as CicloDiaNoche
	comprobar(ciclo != null, "el Barrio del Canal tiene CicloDiaNoche")
	if ciclo == null:
		print("VISTA_LUZ comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
		quit(1)
		return
	ciclo.pausar_ciclo(true)
	var jugador := barrio.get_node("Jugador") as Jugador
	jugador.invencible = true
	var director := barrio.get_node("Zombis") as DirectorZombis
	Zombi.sordos = true

	ciclo.poner_indice_fase(0)
	ciclo.poner_hora(12.0)
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	ExposicionLuz.invalidar()
	await esperar(10)
	var dia := director.factor_luz_jugador()
	comprobar(dia > 0.92, "mediodía soleado al descubierto deja un factor alto (%.3f)" % dia)
	comprobar(not director.en_sombra_jugador(), "a mediodía en la calle el jugador no está en sombra")

	ciclo.poner_hora(17.5)
	ExposicionLuz.invalidar()
	await esperar(10)
	var ocaso := director.factor_luz_jugador()
	comprobar(ocaso < dia - 0.08, "el atardecer ilumina menos que el mediodía (%.3f < %.3f)" % [ocaso, dia])
	comprobar(ocaso > 0.62, "el atardecer sigue siendo más claro que la noche (%.3f)" % ocaso)

	ciclo.poner_indice_fase(0)
	ciclo.poner_hora(22.5)
	ExposicionLuz.invalidar()
	await esperar(10)
	var llena := director.factor_luz_jugador()
	comprobar(llena < ocaso - 0.08, "la luna llena ilumina menos que el atardecer (%.3f < %.3f)" % [llena, ocaso])
	comprobar(ciclo.direccion_luna().y > 0.1, "con luna llena el disco está sobre el horizonte")

	ciclo.poner_indice_fase(4)
	ciclo.poner_hora(22.5)
	ExposicionLuz.invalidar()
	await esperar(10)
	var nueva := director.factor_luz_jugador()
	comprobar(nueva < llena - 0.08, "la luna nueva ilumina menos que la llena (%.3f < %.3f)" % [nueva, llena])
	comprobar(dia > llena and llena > nueva, "orden día (%.3f) > luna llena (%.3f) > luna nueva (%.3f)" % [dia, llena, nueva])

	# Sombra geométrica a mediodía y con luna llena.
	ciclo.poner_indice_fase(0)
	ciclo.poner_hora(12.0)
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	ExposicionLuz.invalidar()
	await esperar(10)
	var calle_dia := director.factor_luz_jugador()
	var casa := barrio.get_node("Casa0") as Node3D
	jugador.teletransportar(casa.to_global(Vector3(0, 0, 5)), casa.rotation.y)
	ExposicionLuz.invalidar()
	await esperar(14)
	var techo_dia := director.factor_luz_jugador()
	comprobar(director.en_sombra_jugador(), "dentro de la casa el rayo al sol queda cortado")
	comprobar(calle_dia > techo_dia + 0.12, "de día, la calle supera al interior (%.3f > %.3f)" % [calle_dia, techo_dia])
	jugador.remove_from_group("jugador")
	await esperar(3)
	comprobar(not ExposicionLuz.en_sombra_jugador(barrio), "sin jugador no queda la sombra anterior")
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	jugador.add_to_group("jugador")
	await esperar(4)
	var calle_tras_sombra := director.factor_luz_jugador()
	comprobar(calle_tras_sombra > 0.90, "al volver a la calle no arrastra la sombra del interior (%.3f)" % calle_tras_sombra)

	ciclo.poner_hora(22.5)
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	ExposicionLuz.invalidar()
	await esperar(10)
	var calle_luna := director.factor_luz_jugador()
	jugador.teletransportar(casa.to_global(Vector3(0, 0, 5)), casa.rotation.y)
	ExposicionLuz.invalidar()
	await esperar(14)
	var techo_luna := director.factor_luz_jugador()
	comprobar(calle_luna > techo_luna + 0.08, "con luna llena, la calle supera al interior (%.3f > %.3f)" % [calle_luna, techo_luna])

	# Luna nueva y ocaso: sin astro con fuerza, el techo sigue restando.
	ciclo.poner_indice_fase(4)
	ciclo.poner_hora(22.5)
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	ExposicionLuz.invalidar()
	await esperar(10)
	var calle_nueva := director.factor_luz_jugador()
	jugador.teletransportar(casa.to_global(Vector3(0, 0, 5)), casa.rotation.y)
	ExposicionLuz.invalidar()
	await esperar(14)
	var techo_nueva := director.factor_luz_jugador()
	comprobar(director.en_sombra_jugador(), "en luna nueva el interior de Casa0 queda bajo techo")
	comprobar(calle_nueva > techo_nueva + 0.06,
		"en luna nueva, la calle supera al interior (%.3f > %.3f)" % [calle_nueva, techo_nueva])

	ciclo.poner_indice_fase(0)
	ciclo.poner_hora(18.1)
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	ExposicionLuz.invalidar()
	await esperar(10)
	var calle_ocaso := director.factor_luz_jugador()
	jugador.teletransportar(casa.to_global(Vector3(0, 0, 5)), casa.rotation.y)
	ExposicionLuz.invalidar()
	await esperar(14)
	var techo_ocaso := director.factor_luz_jugador()
	comprobar(director.en_sombra_jugador(), "en el ocaso el interior de Casa0 queda bajo techo")
	comprobar(calle_ocaso > techo_ocaso + 0.06,
		"en el ocaso, la calle supera al interior (%.3f > %.3f)" % [calle_ocaso, techo_ocaso])

	# Ocaso y amanecer: la curva no baja de la noche de luna llena.
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	ciclo.poner_indice_fase(0)
	ciclo.poner_hora(22.5)
	ExposicionLuz.invalidar()
	await esperar(8)
	var piso_llena := director.factor_luz_jugador()
	var minimo_ocaso := 9.0
	var hora_baja := 17.0
	while hora_baja <= 19.301:
		ciclo.poner_hora(hora_baja)
		ExposicionLuz.invalidar()
		await esperar(3)
		var f_ocaso := ExposicionLuz.factor_en(jugador, Vector3(0, 3.1, 74))
		minimo_ocaso = minf(minimo_ocaso, f_ocaso)
		hora_baja += 0.25
	comprobar(minimo_ocaso + 0.001 >= piso_llena,
		"de 17:00 a 19:30 el factor no baja de luna llena (mín. %.3f, llena %.3f)" % [minimo_ocaso, piso_llena])
	var minimo_alba := 9.0
	var hora_alba := 5.0
	while hora_alba <= 7.001:
		ciclo.poner_hora(hora_alba)
		ExposicionLuz.invalidar()
		await esperar(3)
		var f_alba := ExposicionLuz.factor_en(jugador, Vector3(0, 3.1, 74))
		minimo_alba = minf(minimo_alba, f_alba)
		hora_alba += 0.25
	comprobar(minimo_alba + 0.001 >= piso_llena,
		"de 5:00 a 7:00 el factor no baja de luna llena (mín. %.3f, llena %.3f)" % [minimo_alba, piso_llena])

	# Transición suave: ningún salto brusco al cruzar el ocaso.
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	ciclo.poner_indice_fase(0)
	var previo := -1.0
	var salto := 0.0
	var hora := 16.0
	while hora <= 20.01:
		ciclo.poner_hora(hora)
		ExposicionLuz.invalidar()
		await esperar(3)
		var f := ExposicionLuz.factor_en(jugador, Vector3(0, 3.1, 74))
		if previo >= 0.0:
			salto = maxf(salto, absf(f - previo))
		previo = f
		hora += 0.2
	comprobar(salto < 0.16, "la luz cruza el ocaso sin saltos (máx. %.3f cada 0,2 h)" % salto)

	# La vista usa el factor: de día la sospecha crece antes que en luna nueva.
	ciclo.poner_indice_fase(0)
	ciclo.poner_hora(12.0)
	jugador.teletransportar(Vector3(0, 0, 74), 0)
	await esperar(8)
	var pies := jugador.global_position - Vector3(0, jugador.center_cur, 0)
	var z := director.crear_zombi(pies + Vector3(-16, 0, 0), -90.0, false)
	z.deambula = false
	await esperar(8)
	var ve_dia := z._cuanto_ve()
	ciclo.poner_indice_fase(4)
	ciclo.poner_hora(22.5)
	ExposicionLuz.invalidar()
	await esperar(10)
	var ve_noche := z._cuanto_ve()
	comprobar(ve_dia > 0.0, "de día a 16 studs el zombi ve al jugador (%.3f)" % ve_dia)
	comprobar(ve_dia > ve_noche + 0.05, "de frente a 16 studs ve más de día (%.3f) que en luna nueva (%.3f)" % [ve_dia, ve_noche])
	comprobar(ve_noche > 0.0, "la luna nueva no deja ciego al zombi a 16 studs (%.3f)" % ve_noche)

	# Periférica intacta: de espaldas y cerca sigue notando, con la misma rapidez de día y de noche.
	ciclo.poner_indice_fase(4)
	ciclo.poner_hora(22.5)
	z.rotation.y += PI
	var giro_espalda := z.rotation.y
	var detras := z.global_position + z.global_transform.basis.z * 6.0
	jugador.teletransportar(Vector3(detras.x, 0.0, detras.z), 0.0)
	ExposicionLuz.invalidar()
	await esperar(2)
	z.rotation.y = giro_espalda
	var peri := z._cuanto_ve()
	comprobar(peri > 0.0, "de noche la periférica a quemarropa sigue activa (%.3f)" % peri)
	ciclo.poner_indice_fase(0)
	ciclo.poner_hora(12.0)
	ExposicionLuz.invalidar()
	await esperar(2)
	z.rotation.y = giro_espalda
	jugador.teletransportar(Vector3(detras.x, 0.0, detras.z), 0.0)
	var peri_dia := z._cuanto_ve()
	comprobar(peri_dia > 0.0, "de día la periférica a quemarropa sigue activa (%.3f)" % peri_dia)
	comprobar(absf(peri_dia - peri) < 0.015,
		"la periférica no cambia de rapidez entre día y luna nueva (%.3f vs %.3f)" % [peri_dia, peri])

	# Contacto: pegado y con camino libre, la luz no lo anula.
	var junto := z.global_position + Vector3(2.2, 0, 0)
	jugador.teletransportar(Vector3(junto.x, 0.0, junto.z), 0.0)
	z.alerta = 0.0
	z.pista = null
	z.estado = Zombi.Estado.DEAMBULAR
	Zombi.sordos = false
	await esperar(10)
	comprobar(z.alerta > 0.2 or z.pista != null, "el contacto a quemarropa sigue notando al jugador de noche (alerta %.2f)" % z.alerta)

	print("VISTA_LUZ comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(0 if fallos == 0 else 1)
