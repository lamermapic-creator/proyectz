extends SceneTree
## Integración física: impulso/punto, disparos reales de Arsenal, cadáver y recuperación del muñeco.
var mundo: Node3D
var fallos := 0
var comprobaciones := 0

func _initialize() -> void:
	probar.call_deferred()

func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL balística: ", texto)

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func crear(zombi := false):
	var obj = Zombi.new() if zombi else Maniqui.new()
	if zombi:
		obj.deambula = false
	else:
		obj.reaparecer = 30.0
	obj.position = Vector3(0, 12, 0)
	mundo.add_child(obj)
	obj.set_process(false)
	return obj

func momento(rd: Ragdoll) -> Vector3:
	var p := Vector3.ZERO
	for b in rd.cuerpos.values():
		p += b.mass * b.linear_velocity
	return p

func tiro(zombi: bool, pieza: String, j: Vector3, local: Vector3, perdigones := 1) -> Dictionary:
	var obj = crear(zombi)
	var p: Vector3 = obj.rig.P[pieza].global_transform * local
	for i in perdigones:
		obj.recibir_disparo(10000.0, pieza, j, p)
	var rd: Ragdoll = obj._ragdoll
	comprobar(rd != null and rd._muerte_bala, "la muerte usa física balística")
	rd._preparar_muerte(123) # aislar el impacto de la variedad aleatoria en esta prueba
	for b in rd.cuerpos.values():
		b.gravity_scale = 0.0 # aislar la cantidad de movimiento de gravedad y suelo
	await frames(3)
	var bp: RigidBody3D = rd.cuerpos[pieza]
	var result := {"p": momento(rd), "w": bp.angular_velocity, "v": bp.linear_velocity}
	comprobar(result.p.dot(j) > 0.0, "el movimiento sigue a la bala")
	comprobar(result.p.length() < j.length() * perdigones * 1.15, "sin impulso extra que lance el cuerpo")
	comprobar(rd.cuerpos[pieza].has_meta("objetivo") and (rd.cuerpos[pieza].collision_layer & 2) != 0, "cadáver alcanzable por rayos")
	var fuerzas: Dictionary = rd._b_morir(8.0)[1]
	comprobar(fuerzas.values().all(func(f): return is_zero_approx(f)), "sin actividad muscular al terminar los espasmos")
	obj.free()
	await frames(1)
	return result

func probar() -> void:
	seed(31)
	mundo = Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var suelo := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(200, 0.5, 200)
	cs.shape = caja
	suelo.position.y = -0.25
	suelo.add_child(cs)
	mundo.add_child(suelo)
	Zombi.sordos = true
	Zombi.ciegos = true
	for zombi in [false, true]:
		var izq := await tiro(zombi, "UpperTorso", Vector3(0, 0, 0.65), Vector3(-0.45, 0, -0.37))
		var der := await tiro(zombi, "UpperTorso", Vector3(0, 0, 0.65), Vector3(0.45, 0, -0.37))
		comprobar(izq.w.y * der.w.y < 0.0, "los impactos opuestos producen giros opuestos")
		var atras := await tiro(zombi, "UpperTorso", Vector3(0, 0, -0.65), Vector3(0, 0, 0.37))
		comprobar(atras.p.z < 0.0 and izq.p.z > 0.0, "frente/espalda tienen resultados distintos")
		var cabeza := await tiro(zombi, "Head", Vector3(0.65, 0, 0), Vector3(0, 0.15, -0.39))
		var pierna := await tiro(zombi, "LeftLowerLeg", Vector3(0.65, 0, 0), Vector3(0, -0.3, -0.23))
		comprobar(cabeza.w.distance_to(pierna.w) > 0.1, "cabeza y pierna reaccionan de forma diferente")
		var uno := await tiro(zombi, "UpperTorso", Vector3(0, 0, 0.20), Vector3(0, 0, -0.37))
		var nueve := await tiro(zombi, "UpperTorso", Vector3(0, 0, 0.20), Vector3(0, 0, -0.37), 9)
		comprobar(nueve.p.z > uno.p.z * 7.0 and nueve.p.z < uno.p.z * 10.0, "se conservan los nueve perdigones antes del arranque")
	await probar_impacto_antes_de_caer()
	await probar_reaccion_viva()
	await probar_cadaver()
	await probar_arma()
	await probar_paralaje_cercano()
	await probar_reaparicion()
	print("BALISTICA comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	mundo.free()
	quit(1 if fallos else 0)

func probar_arma() -> void:
	var j := load("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = Vector3(0, 3.1, 15)
	mundo.add_child(j)
	await frames(3)
	j.set_process(false)
	j.get_node("Animador").set_process(false)
	j.arsenal.set_process(false)
	j.arsenal._equipar("Pistola")
	j.arsenal.modelo_mano.visible = true # cañón físico de prueba, sin salida alternativa desde cámara
	j.arsenal.draw_until = -100.0
	j.arsenal.last_shot = -100.0
	j.aiming = true
	j.en_suelo = true
	var obj := Maniqui.new()
	obj.health = 20.0
	mundo.add_child(obj)
	obj.health = 20.0
	obj.set_process(false)
	j.camara.global_position = Vector3(0, obj.centro().y, 15)
	j.camara.look_at(obj.centro())
	var boca := j.arsenal.modelo_mano.get_node("Muzzle") as Node3D
	boca.global_transform = j.camara.global_transform
	await frames(2)
	j.arsenal.shoot()
	comprobar(not obj.vivo() and is_instance_valid(obj._ragdoll) and obj._ragdoll._balistica, "Arsenal transmite el impacto balístico real")
	if is_instance_valid(obj._ragdoll):
		await frames(3)
		obj._ragdoll._congelar()
		var p: Vector3 = obj._ragdoll.cuerpos.UpperTorso.global_position
		j.camara.global_position = p + Vector3(0, 0, 15)
		j.camara.look_at(p)
		boca.global_transform = j.camara.global_transform
		var marcador := j.arsenal.hit_t
		j.arsenal.last_shot = -100.0
		j.arsenal.shoot()
		comprobar(not obj._ragdoll._congelado, "Arsenal alcanza y despierta el cadáver")
		comprobar(j.arsenal.hit_t == marcador, "disparar al cadáver no concede otra baja")
	obj.free()
	j.free()
	await frames(2)

func probar_paralaje_cercano() -> void:
	var j := load("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = Vector3(0, 3.1, 5)
	mundo.add_child(j)
	j.set_process(false)
	j.set_physics_process(false)
	j.get_node("Animador").set_process(false)
	j.arsenal._equipar("Pistola")
	j.arsenal.modelo_mano.visible = true
	j.arsenal.draw_until = -100.0
	j.aiming = true
	j.en_suelo = true
	var blanco := Maniqui.new()
	mundo.add_child(blanco)
	blanco.set_process(false)
	var punto: Vector3 = blanco.rig.P.Head.global_position
	j.camara.global_position = punto + Vector3(0, 0, 7.0)
	j.camara.look_at(punto)
	var boca := j.arsenal.modelo_mano.get_node("Muzzle") as Node3D
	var salida := punto + Vector3(0.86, 0, 4.2)
	j.arsenal.modelo_mano.global_transform = Transform3D(Basis.IDENTITY, salida - boca.position)
	await frames(2)
	comprobar(j.arsenal._rayo_bala(salida, Vector3.FORWARD, 8.0).is_empty(), "el cañón sin convergencia pasa al lado del objetivo")
	var pared := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.43, 2.0, 0.18)
	cs.shape = caja
	pared.position = punto + Vector3(0.68, 0, 3.4)
	pared.add_child(cs)
	mundo.add_child(pared)
	await frames(2)
	j.arsenal.last_shot = -100.0
	j.arsenal.shoot()
	comprobar(blanco.health == 100.0, "un obstáculo entre la boca y el blanco detiene el tiro convergente")
	pared.free()
	await frames(2)
	j.arsenal.last_shot = -100.0
	j.arsenal.spread_bloom = 0.0
	j.arsenal.shoot()
	comprobar(blanco.health < 100.0, "la pistola alcanza al blanco cercano centrado en la mira")
	blanco.free()
	j.free()
	await frames(2)


func probar_reaparicion() -> void:
	var obj := Maniqui.new()
	obj.reaparecer = 0.5
	mundo.add_child(obj)
	await frames(1)
	obj.recibir_disparo(10000, "Head", Vector3(0, 0, 0.65), obj.rig.P.Head.global_position)
	for i in 420:
		await frames(1)
		if obj.vivo() and obj.en_pie():
			break
	comprobar(obj.vivo() and obj.en_pie() and obj.health == obj.max_health, "el muñeco se recupera tras el disparo mortal")
	obj.free()

func probar_cadaver() -> void:
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.deambula = false
	z.position = Vector3(0, 3.1, 0)
	mundo.add_child(z)
	await frames(12)
	z.recibir_disparo(10000, "Head", Vector3(0, 0, 0.95), z.rig.P.Head.global_position + Vector3(0.15, 0, -0.38))
	var rd: Ragdoll = z._ragdoll
	rd._preparar_muerte(31)
	var estira := 0.0
	var max_vel := 0.0
	for i in 540:
		await frames(1)
		max_vel = maxf(max_vel, rd.velocidad())
		for mn in Ragdoll.ART:
			var m: RigPersonaje.Motor = z.rig.M[mn]
			var pa: RigidBody3D = rd.cuerpos[m.part0]
			var hi: RigidBody3D = rd.cuerpos[m.part1]
			estira = maxf(estira, (pa.global_transform * m.c0).origin.distance_to((hi.global_transform * m.c1).origin))
	comprobar(estira < 0.6, "las articulaciones conservan su unión al caer por disparo")
	comprobar(max_vel < 25.0, "el disparo no catapulta el cadáver")
	comprobar(rd._congelado or rd.velocidad() < 1.2, "el cadáver se asienta sin espasmos repetidos")
	print("BALISTICA caída estiramiento=%.3f velocidad_max=%.3f quieto=%s" % [estira, max_vel, str(rd._congelado)])
	z.free()
	await frames(2)

func probar_reaccion_viva() -> void:
	for zombi in [false, true]:
		var obj = crear(zombi)
		if zombi:
			obj._var = 0.0
			obj._process(0.0)
		else:
			obj._pose(0.0, 0.0)
		var derecha: RigPersonaje.Motor = obj.rig.M.RightShoulder
		var izquierda: RigPersonaje.Motor = obj.rig.M.LeftShoulder
		var antes_d: Basis = derecha.transform.basis
		var antes_i: Basis = izquierda.transform.basis
		var vida: float = obj.health
		obj.recibir_disparo(10.0, "RightUpperArm", Vector3(0, 0, 0.65), obj.rig.P.RightUpperArm.global_position)
		for i in 5:
			if zombi:
				obj._process(1.0/60.0)
			else:
				obj._pose(1.0/60.0, 0.0)
		var cambia_d := antes_d.get_rotation_quaternion().angle_to(derecha.transform.basis.get_rotation_quaternion())
		var cambia_i := antes_i.get_rotation_quaternion().angle_to(izquierda.transform.basis.get_rotation_quaternion())
		comprobar(obj.vivo() and obj._ragdoll == null and obj.health == vida - 10.0, "el disparo no mortal conserva control y daño")
		comprobar(cambia_d > cambia_i + 0.015, "reacción viva localizada en el brazo alcanzado")
		obj.free()
		await frames(1)

## Comparar con una muerte sin impulso, con la misma postura inicial y el mismo suelo.
## Exigir reacción dirigida mientras la pelvis aún tiene apoyo: un simple desplome no pasa.
func probar_impacto_antes_de_caer() -> void:
	for pieza in ["Head", "UpperTorso"]:
		for signo in [-1.0, 1.0]:
			var pares: Array[Zombi] = []
			for i in 2:
				var z := Zombi.new()
				z.variante_visual = "civil"
				z.deambula = false
				z.position = Vector3(i*8, 3.1, 0)
				mundo.add_child(z)
				z._var = 0.0
				z.set_process(false)
				z.set_physics_process(false)
				z._process(0.0)
				pares.append(z)
			var articulacion := "Neck" if pieza == "Head" else "Waist"
			for i in 2:
				var z := pares[i]
				var p: Vector3 = z.rig.P[pieza].global_transform * Vector3(0, 0.1, -signo*0.37)
				z.recibir_disparo(10000, pieza, Vector3(0,0,signo*0.65) if i==0 else Vector3.ZERO, p)
				z._ragdoll._preparar_muerte(123) # mismo perfil en tiro/control
			var altura := pares[0]._ragdoll.pelvis().y
			var visible := 0.0
			var soporte_visible := 0.0
			for frame in 18:
				await frames(1)
				var bases: Array[Basis] = []
				for z in pares:
					var m: RigPersonaje.Motor = z.rig.M[articulacion]
					var rd: Ragdoll = z._ragdoll
					bases.append((rd.cuerpos[m.part0] as RigidBody3D).global_basis.inverse() * (rd.cuerpos[m.part1] as RigidBody3D).global_basis)
				var pitch: float = (bases[1].inverse()*bases[0]).get_euler().x * signo
				var baja := altura - pares[0]._ragdoll.pelvis().y
				if baja < 0.35:
					visible = maxf(visible, pitch)
					if pitch > deg_to_rad(6.0):
						soporte_visible = maxf(soporte_visible, (frame+1)/60.0)
			print("BALISTICA impacto_visible pieza=%s sentido=%.0f giro=%.2f grados antes_de_caer=%.3f s" % [pieza,signo,rad_to_deg(visible),soporte_visible])
			comprobar(visible > deg_to_rad(6.0), "golpe visible y dirigido antes de desplomarse " + pieza)
			comprobar(soporte_visible >= 0.10, "la reacción precede a la pérdida de apoyo " + pieza)
			for z in pares:
				z.free()
			await frames(1)
