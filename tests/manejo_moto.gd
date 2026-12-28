extends SceneTree
## Conservación de velocidad al girar, agarre combinado, FPS y pausa freno/marcha atrás.
var fallos := 0
var comprobaciones := 0

func _initialize() -> void:
	probar.call_deferred()

func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL manejo: ", texto)

func curva(fps: int) -> float:
	var m := Moto.new()
	var piloto := Node.new()
	m.piloto = piloto
	m.vel_h = m.adelante() * 20.0
	var error_v := 0.0
	for i in 4 * fps:
		m._paso_direccion(1.0 / fps, 0.6, false, m.velocidad(), m.vel_h.dot(m.derecha()), 0.0)
		error_v = maxf(error_v, absf(m.vel_h.length() - 20.0))
	comprobar(error_v < 0.001, "girar no consume velocidad por proyección numérica")
	var rumbo := m.rumbo
	print("MANEJO curva fps=%d rumbo=%.5f velocidad=%.5f" % [fps, rumbo, m.vel_h.length()])
	m.free()
	piloto.free()
	return rumbo

func probar() -> void:
	var r30 := curva(30)
	var r60 := curva(60)
	var r120 := curva(120)
	comprobar(absf(Rbx.wrap_a(r30 - r120)) < 0.045, "curva 30/120 FPS difiere menos de 2.6 grados en cuatro segundos")
	comprobar(absf(Rbx.wrap_a(r60 - r120)) < 0.02, "curva 60/120 FPS difiere menos de 1.2 grados")
	var prueba := Moto.new()
	var piloto := Node.new()
	prueba.piloto = piloto
	prueba.vel_h = prueba.adelante() * 30.0
	var lateral := sqrt(pow(Moto.AGARRE_RUEDA * Moto.GRAV, 2) - 30.0 * 30.0)
	var max_lateral := 0.0
	for i in 120:
		prueba._paso_direccion(1.0 / 60.0, 1.0, false, 30.0, 0.0, 30.0)
		max_lateral = maxf(max_lateral, absf(prueba.yaw_rate * 30.0))
	comprobar(max_lateral <= lateral + 0.01, "frenar y girar comparten el agarre")
	var giro_inicial := prueba.yaw_rate
	for i in 12:
		prueba._paso_direccion(1.0 / 60.0, -1.0, false, 30.0, 0.0, 0.0)
	comprobar(giro_inicial < 0.0 and prueba.yaw_rate > 0.0, "contravirar cambia de sentido sin arrastrar el giro previo")
	var rumbo := prueba.rumbo
	prueba._paso_direccion(1.0 / 60.0, -1.0, false, 0.0, 0.0, 0.0)
	comprobar(is_equal_approx(prueba.rumbo, rumbo) and prueba.yaw_rate == 0.0, "parada sin giro residual")
	for i in 60:
		prueba._paso_direccion(1.0 / 60.0, -1.0, false, -4.0, 0.0, 0.0)
	comprobar(prueba.yaw_rate < 0.0, "el giro se invierte en marcha atrás")
	prueba.free()
	piloto.free()
	await frenos()
	print("MANEJO_MOTO comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(1 if fallos else 0)

func frenos() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(400, 0.5, 400)
	forma.shape = caja
	piso.position.y = -0.25
	piso.add_child(forma)
	mundo.add_child(piso)
	var m := Moto.new()
	mundo.add_child(m)
	var p := Node.new()
	mundo.add_child(p)
	m.piloto = p
	probar_transmision(mundo, p)
	m.aparcada = false
	m.motor_on = true
	m.vel_h = m.adelante() * 15.0
	var parado := -1
	var primera_atras := -1
	for i in 150:
		await process_frame
		m.paso(1.0 / 60.0, {"freno": 1.0})
		if parado < 0 and m.velocidad() <= 0.01:
			parado = i
		if primera_atras < 0 and m.velocidad() < -0.05:
			primera_atras = i
	comprobar(parado >= 0 and primera_atras > parado + 17, "S detiene y hace pausa antes de retroceder")
	comprobar(m.velocidad() < -1.0 and m.velocidad() >= -Moto.ATRAS - 0.01, "marcha atrás controlada con velocidad limitada")
	print("MANEJO freno parado=%d atras=%d pausa=%.3f velocidad=%.3f" % [parado, primera_atras, (primera_atras-parado)/60.0, m.velocidad()])
	m.vel_h = Vector3.ZERO
	for i in 40:
		await process_frame
		m.paso(1.0 / 60.0, {"gas": 1.0, "freno": 1.0})
	comprobar(absf(m.velocidad()) < 0.05, "el freno tiene prioridad sobre el acelerador")
	m.vel_h = m.adelante() * 24.0
	for i in 30:
		await process_frame
		m.paso(1.0 / 60.0, {"gas": 1.0, "giro": 0.75, "freno_mano": true})
	var tras_medio_segundo := m.vel_h.length()
	comprobar(absf(m._giro_delantero - m._giro_ruedas) > 0.2, "la rueda trasera pierde rotación al derrapar")
	comprobar(tras_medio_segundo < 14.0, "Espacio frena al derrapar aunque W siga presionada")
	for i in 60:
		await process_frame
		m.paso(1.0 / 60.0, {"gas": 1.0, "freno_mano": true})
	comprobar(m.vel_h.length() < 0.1, "Espacio puede detener la moto por completo")
	print("MANEJO derrape velocidad_inicial=24.0 velocidad_a_0.5s=%.2f" % tras_medio_segundo)
	for pendiente in [-0.10, 0.10, -0.87, 0.87]:
		piso.rotation.x = pendiente
		m.global_position = Vector3(30, 0, 0)
		m.rumbo = 0.0
		m.vel_h = Vector3.ZERO
		m.vel_v = 0.0
		m.cab_w = 0.0
		m._espera_atras = 0.0
		m.apoyo = 2
		m.en_aire = false
		m._poner_en_el_suelo()
		# Arranca con ambos ejes apoyados, como una moto que acaba de parar en la rampa.
		m.cabeceo = pendiente
		m.cab_suelo = pendiente
		m._pend_del = pendiente
		m._pend_tras = pendiente
		m.global_position.y += ModeloMoto.R_RUEDA * (1.0 / cos(pendiente) - cos(pendiente))
		if absf(pendiente) > 0.8:
			var inicio := m.global_position
			for i in 30:
				await process_frame
				m.paso(1.0 / 60.0, {})
			var descenso := inicio.y - m.global_position.y
			print("MANEJO libre pendiente=%.1f descenso=%.2f" % [rad_to_deg(pendiente), descenso])
			comprobar(descenso > 0.5 and m.apoyo == 2, "sin freno, la moto rueda cuesta abajo desde reposo")
			if pendiente > 0.8:
				var altura := m.global_position.y
				for i in 30:
					await process_frame
					m.paso(1.0 / 60.0, {"gas": 1.0})
				comprobar(m.global_position.y < altura - 0.5 and m.apoyo == 2, "el acelerador no clava la moto al retroceder por falta de tracción")
			m.vel_h = Vector3.ZERO
		for i in 100:
			await process_frame
			m.paso(1.0 / 60.0, {"freno": 1.0})
		comprobar(m.velocidad() < -0.8 and not m.caida, "la pendiente no reinicia la espera de marcha atrás")
	mundo.free()


func probar_transmision(mundo: Node3D, piloto: Node) -> void:
	var m := Moto.new()
	m.position.x = 64.0
	mundo.add_child(m)
	m.piloto = piloto
	m.motor_on = true
	m.aparcada = false
	var dt := 1.0 / 60.0
	m.gas = 1.0
	m._transmision(dt, 9.5, 1.0)
	comprobar(m.marcha == 1, "a plena carga mantiene primera")
	m.gas = 0.2
	m._transmision(dt, 9.5, 0.2)
	comprobar(m.marcha == 2, "con poco gas adelanta el cambio")
	for i in 5:
		m._transmision(dt, 25, 0.2)
	comprobar(m.marcha == 2 and m.selector > 0.7, "la palanca termina un cambio antes de empezar otro")
	m.en_aire = true
	for i in 20:
		m._transmision(dt, 37, 1.0)
	comprobar(m.marcha == 2 and m.rpm > 0.8, "en vuelo el motor gira libre y conserva la marcha")
	m.en_aire = false
	m.marcha = 1
	m.gas = 1.0
	var seco := m._traccion(dt, 1.0, 0.0)
	m.profundidad_agua = 1.5
	var mojado := m._traccion(dt, 1.0, 0.0)
	comprobar(seco > mojado and mojado > 0.0, "el agua reduce la tracción disponible")
	m.profundidad_agua = 0.0
	m.vel_h = m.adelante() * 25
	for i in 15:
		m._conducir(dt, 0.0, 0.0, 1.0)
	comprobar(absf(m.vel_h.dot(m.derecha())) < 0.001, "sin deriva artificial con adherencia")
	m._mano = true
	for i in 12:
		m._conducir(dt, 0.0, 0.0, 1.0)
	var deriva := absf(m.vel_h.dot(m.derecha()))
	comprobar(deriva > 1.0, "el bloqueo trasero separa rumbo y trayectoria")
	m._mano = false
	for i in 40:
		m._conducir(dt, 0.0, 0.0, 0.0)
	comprobar(absf(m.vel_h.dot(m.derecha())) < 0.01, "recupera la línea al soltar el freno")
	m.free()
