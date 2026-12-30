extends SceneTree
## Contacto real de Jolt con las ruedas, el piloto y el chasis en movimiento.

func _initialize() -> void:
	probar.call_deferred()

func cuadros(n: int) -> void:
	for i in n:
		await physics_frame

func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(100.0, 1.0, 400.0)
	forma.shape = caja
	piso.position.y = -0.5
	piso.add_child(forma)
	mundo.add_child(piso)
	var moto := Moto.new()
	mundo.add_child(moto)
	var j := preload("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = Vector3(2, 3.2, 0)
	mundo.add_child(j)
	await cuadros(8)
	j.subir_moto(moto, true)
	await cuadros(49)
	if not is_instance_valid(moto._contacto_piloto):
		print("MAL montaje")
		quit(1)
		return
	var pecho := moto._formas_piloto.UpperTorso as CollisionShape3D
	var rueda := moto._contacto_moto.get_node("Rueda_del") as CollisionShape3D
	var tren := await lanzar(mundo, rueda.global_position, moto._contacto_moto, moto.derecha())
	var piloto := await lanzar(mundo, pecho.global_position, moto._contacto_piloto, moto.derecha())
	var continuo := await probar_avance(mundo, moto, 42.0)
	# Margen por encima de VMAX para bajadas y cierres rápidos.
	var rapido := await probar_avance(mundo, moto, 75.0)
	var encuentro := await probar_avance(mundo, moto, Moto.VMAX, 10.0)
	var ligero := await probar_objeto(mundo, moto)
	var marcha := await probar_en_marcha(mundo, moto)
	var suelo := await probar_cadaver(mundo, moto)
	var lento := await probar_contacto_lento(mundo, moto)
	var lado := await probar_lado(mundo, moto)
	var giros := 0
	for signo in [-1.0, 1.0]:
		giros += int(await probar_cola(mundo, signo))
		giros += int(await probar_curva(mundo, signo))
	var fallos := 4 - giros + int(not ligero) + int(not rapido) + int(not encuentro) + int(not continuo) + int(not tren) + int(not piloto) + int(not marcha) + int(not suelo) + int(not lento) + int(not lado)
	print("CONTACTOS_MOTO caja=", ligero, " rueda=", tren, " piloto=", piloto, " marcha=", marcha,
		" cadaver=", suelo, " contacto_lento=", lento, " lateral=", lado, " fallos=", fallos)
	quit(int(fallos > 0))

func lanzar(mundo: Node3D, centro: Vector3, cuerpo: PhysicsBody3D, lateral: Vector3) -> bool:
	var s := pieza_rigida(mundo, centro + lateral * 2.4)
	s.linear_velocity = -lateral * 20.0
	var contacto := [false]
	s.body_entered.connect(func(tocado): contacto[0] = contacto[0] or tocado == cuerpo)
	await cuadros(18)
	var valido := bool(contacto[0]) and (s.global_position - centro).dot(lateral) > 0.13
	s.queue_free()
	return valido


func pieza_rigida(mundo: Node3D, posicion: Vector3) -> RigidBody3D:
	var s := RigidBody3D.new()
	s.collision_layer = Ragdoll.CAPA
	s.collision_mask = Moto.CAPA_CONTACTO
	s.gravity_scale = 0.0
	s.continuous_cd = true
	s.contact_monitor = true
	s.max_contacts_reported = 8
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3.ONE * 0.28
	forma.shape = caja
	s.add_child(forma)
	s.position = posicion
	mundo.add_child(s)
	return s


func probar_objeto(mundo: Node3D, moto: Moto) -> bool:
	var frente := moto.adelante()
	var raiz := moto.global_position
	var caja := ObjetoDinamico.caja(Vector3.ONE * 0.6, null, 0.8, "Wood", 1.4)
	var punto := raiz + frente * 5.0 + Vector3.UP * 0.35
	caja.position = punto
	mundo.add_child(caja)
	caja.contact_monitor = true
	caja.max_contacts_reported = 6
	var contacto := [false]
	caja.body_entered.connect(func(otro): contacto[0] = contacto[0] or otro == moto._contacto_moto)
	moto.vel_h = frente * 24.0
	await cuadros(16)
	var avance := (moto.global_position - raiz).dot(frente)
	var desplazamiento := (caja.global_position - punto).dot(frente)
	caja.queue_free()
	return bool(contacto[0]) and avance > 3.2 and desplazamiento > 0.45


func probar_en_marcha(mundo: Node3D, moto: Moto) -> bool:
	var f := moto.adelante()
	var rueda := moto._contacto_moto.get_node("Rueda_del") as CollisionShape3D
	var inicio := rueda.global_position + f * 2.3
	var s := pieza_rigida(mundo, inicio)
	var contacto := [false]
	s.body_entered.connect(func(tocado): contacto[0] = contacto[0] or tocado == moto._contacto_moto)
	moto.vel_h = f * 24.0
	var raiz := moto.global_position
	await cuadros(16)
	var avance := (moto.global_position - raiz).dot(f)
	var cedio := (s.global_position - inicio).dot(f)
	return bool(contacto[0]) and avance > 3.2 and cedio > 0.50


func probar_cadaver(mundo: Node3D, moto: Moto) -> bool:
	moto.vel_h = Vector3.ZERO
	var f := moto.adelante()
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.deambula = false
	z.position = moto.global_position + f * 5.0 + Vector3.UP * 3.0
	mundo.add_child(z)
	z.set_physics_process(false)
	z.recibir_danio(100.0, "UpperTorso", Vector3.ZERO)
	await cuadros(3)
	var rd := z._ragdoll
	rd._congelar()
	# Colocar un cadáver inmóvil transversalmente en la trayectoria de la rueda.
	var piso := moto.global_position + f * 5.0 + Vector3.UP * 0.37
	var origen := rd.torso().global_position
	var rotar := Basis(f, PI * 0.5)
	for cuerpo: RigidBody3D in rd.cuerpos.values():
		var pose := cuerpo.global_transform
		cuerpo.global_transform = Transform3D(rotar * pose.basis, piso + rotar * (pose.origin - origen))
	await cuadros(2)
	moto.vel_h = f * 26.0
	await cuadros(20)
	return not rd._congelado and (rd.torso().global_position - piso).dot(f) > 0.35


func probar_contacto_lento(mundo: Node3D, moto: Moto) -> bool:
	# Un bípedo inmóvil representa a un zombi sin sitio para apartarse.
	var f := moto.adelante()
	moto.vel_h = Vector3.ZERO
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.deambula = false
	z.position = moto.global_position + f * 4.7 + Vector3.UP * 3.1
	mundo.add_child(z)
	z.set_physics_process(false)
	await cuadros(2)
	var distancia := INF
	for i in 28:
		moto.vel_h = f * 4.5
		await cuadros(1)
		distancia = minf(distancia, (z.global_position - moto.global_position).dot(f))
	var detiene := z.en_pie() and distancia > 3.7 and distancia < 4.2 and z._empuje.dot(f) > 0.0
	z.queue_free()
	return detiene


func probar_lado(mundo: Node3D, referencia: Moto) -> bool:
	var moto := Moto.new()
	moto.position = referencia.global_position + Vector3.RIGHT * 12.0
	mundo.add_child(moto)
	var derecha := moto.derecha()
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.deambula = false
	z.position = moto.global_position + derecha * 1.62 + Vector3.UP * 3.1
	mundo.add_child(z)
	z.set_physics_process(false)
	await cuadros(2)
	var golpe := moto._barrer_contacto_objetivo(derecha * 0.70, Basis.IDENTITY, Basis.IDENTITY, 1.0 / 60.0)
	return golpe.get("cuerpo") == z and float(golpe.get("recorrido", 1.0)) < 0.7


func probar_avance(mundo: Node3D, moto: Moto, rapidez: float, contramarcha := 0.0) -> bool:
	var f := moto.adelante()
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.deambula = false
	z.position = moto.global_position + f * 5.0 + Vector3.UP * 3.1
	mundo.add_child(z)
	await cuadros(2)
	var inicio := z.global_position
	if contramarcha > 0.0:
		z.set_physics_process(false)
		z.velocity = -f * contramarcha
	moto.vel_h = f * rapidez
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.collision_mask = Moto.CAPA_CONTACTO
	var nucleo := BoxShape3D.new()
	consulta.shape = nucleo
	var espacio := mundo.get_world_3d().direct_space_state
	var cruces := 0
	var p := moto.global_position
	var minimo := INF
	var previo := moto.atropellos
	for i in 32:
		await physics_frame
		if is_instance_valid(z._ragdoll):
			# Permitir contacto superficial, nunca la entrada del núcleo de un
			# segmento en las formas reales del piloto o del vehículo.
			for parte: RigidBody3D in z._ragdoll.cuerpos.values():
				var forma := parte.get_child(0) as CollisionShape3D
				nucleo.size = (forma.shape as BoxShape3D).size * 0.55
				consulta.transform = forma.global_transform
				var choque := espacio.intersect_shape(consulta, 1)
				if not choque.is_empty():
					if cruces == 0:
						print("PENETRACIÓN ", parte.name, " en ", choque[0].collider.name, " paso=", i)
					cruces += 1
		if moto.atropellos > previo:
			var real := (moto.global_position - p).dot(f)
			minimo = minf(minimo, real * Engine.physics_ticks_per_second)
		p = moto.global_position
	var traslado := (z._ragdoll.torso().global_position - inicio).dot(f) if is_instance_valid(z._ragdoll) else 0.0
	print("AVANCE_REAL entrada=", rapidez, " cruces=", cruces, " mínimo=", minimo, " traslado_zombi=", traslado)
	var ok := cruces == 0 and moto.atropellos == previo + 1 and minimo > rapidez * 0.56 and traslado > 1.0 and moto.piloto != null
	z.queue_free()
	moto.vel_h = Vector3.ZERO
	await cuadros(3)
	return ok


func probar_cola(mundo: Node3D, signo: float) -> bool:
	var m := Moto.new()
	m.position.x = 20.0 * signo
	mundo.add_child(m)
	var z := Zombi.new()
	z.position = m.position + Vector3(signo * 1.34, 3.1, 2.85)
	mundo.add_child(z)
	z.set_physics_process(false)
	await cuadros(2)
	var recto := m._barrer_contacto_objetivo(Vector3.FORWARD * 0.18, Basis.IDENTITY, Basis.IDENTITY, 1.0 / 60.0)
	var giro := m._barrer_contacto_objetivo(Vector3.FORWARD * 0.18, Basis.IDENTITY, Basis(Vector3.UP, signo * 0.03), 1.0 / 60.0)
	var ok: bool = recto.is_empty() and giro.get("cuerpo") == z and giro.velocidad.x * signo > 2.0
	print("COLA signo=", signo, " contacto=", ok)
	m.queue_free()
	z.queue_free()
	return ok


func probar_curva(mundo: Node3D, signo: float) -> bool:
	var m := Moto.new()
	m.position = Vector3(signo * 24.0, 0, 40)
	mundo.add_child(m)
	var j := preload("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = m.position + Vector3(2, 3.2, 0)
	mundo.add_child(j)
	await cuadros(8)
	j.subir_moto(m, true)
	await cuadros(49)
	var z := Zombi.new()
	z.position = m.global_position + Vector3(signo * 2.7, 3.1, -7)
	z.deambula = false
	mundo.add_child(z)
	z.set_physics_process(false)
	await cuadros(2)
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_D if signo > 0 else KEY_A
	tecla.pressed = true
	Input.parse_input_event(tecla)
	m.vel_h = m.adelante() * 23.0
	await cuadros(30)
	tecla.pressed = false
	Input.parse_input_event(tecla)
	var ok := m.atropellos == 1 and not z.en_pie() and m.velocidad() > 12.0 and m.piloto == j
	print("CURVA signo=", signo, " giro=", m.rumbo, " contacto=", m.atropellos, " avance=", m.velocidad())
	j.queue_free()
	m.queue_free()
	z.queue_free()
	await cuadros(2)
	return ok
