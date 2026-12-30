extends SceneTree
## Integración con el servidor 3D real: contacto, CCD, interacción, fuerzas y agua.
var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, mensaje: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL Jolt: ", mensaje)


func esperar(pasos: int) -> void:
	for i in pasos:
		await physics_frame


func pared(pos: Vector3, tam: Vector3) -> StaticBody3D:
	var muro := StaticBody3D.new()
	muro.position = pos
	var forma := BoxShape3D.new()
	forma.size = tam
	var col := CollisionShape3D.new()
	col.shape = forma
	muro.add_child(col)
	current_scene.add_child(muro)
	return muro


func caja(pos: Vector3, tam: Vector3, peso: float, flotacion := 0.3) -> ObjetoDinamico:
	var objeto := ObjetoDinamico.caja(tam, null, peso, "Metal", flotacion)
	objeto.position = pos
	current_scene.add_child(objeto)
	return objeto


func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	await physics_frame
	comprobar(root.world_3d.direct_space_state.get_class() == "JoltPhysicsDirectSpaceState3D", "servidor Jolt activo")
	pared(Vector3(0, -0.5, 0), Vector3(48, 1, 48))
	pared(Vector3(7, 2, -10), Vector3(0.06, 4, 4))
	var rapida := caja(Vector3(4.5, 1, -10), Vector3.ONE * 0.17, 0.2)
	rapida.linear_velocity = Vector3.RIGHT * 240.0
	var blanco := caja(Vector3(0, 0.74, 0), Vector3.ONE * 1.4, 1.0)
	await esperar(6)
	comprobar(rapida.position.x < 7.0 and rapida.linear_velocity.x < 1.0, "un objeto rápido no atraviesa 0,06 studs")
	await esperar(90)
	comprobar(blanco.sleeping and absf(blanco.position.y - 0.7) < 0.04, "el objeto descansa sobre el suelo")
	await probar_arma(blanco)
	await probar_agua()
	print("FISICA_JOLT comprobaciones=", comprobaciones, " fallos=", fallos)
	quit(int(fallos != 0))


func probar_arma(blanco: ObjetoDinamico) -> void:
	var j := preload("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = Vector3(0, 3.1, 8)
	current_scene.add_child(j)
	j.set_process(false)
	j.set_physics_process(false)
	j.get_node("Animador").set_process(false)
	var a := j.arsenal
	a.set_process(false)
	a._equipar("Pistola")
	a.switching = null
	a.modelo_mano.visible = true
	a.draw_until = -100.0
	a.last_shot = -100.0
	j.aiming = true
	j.en_suelo = true
	var origen := blanco.position + Vector3(0.4, 0.25, 7)
	j.camara.global_transform = Transform3D(Basis.IDENTITY, origen)
	var boca := a.modelo_mano.get_node("Muzzle") as Node3D
	boca.global_transform = j.camara.global_transform
	await esperar(3)
	var rayo := a._rayo_bala(origen, Vector3.FORWARD, 12.0)
	comprobar(rayo.get("collider") == blanco and blanco.sleeping, "apuntar no aplica impulsos")
	a.shoot()
	await esperar(3)
	comprobar(blanco.linear_velocity.z < -0.1 and not blanco.sleeping, "el disparo despierta y desplaza la caja")
	comprobar(blanco.angular_velocity.length() > 0.1, "el tiro descentrado produce giro")
	var caja_golpe := caja(Vector3(0, 3, 6), Vector3.ONE, 2.0)
	caja_golpe.gravity_scale = 0.0
	var barrera := pared(Vector3(0, 3, 7), Vector3(2, 2, 0.1))
	await esperar(3)
	var fin := caja_golpe.position
	comprobar(not a._golpear_objeto(j.position, fin, Vector3.FORWARD * 4), "la pared bloquea el golpe")
	barrera.queue_free()
	await esperar(3)
	comprobar(a._golpear_objeto(j.position, fin, Vector3.FORWARD * 4), "el golpe sin obstáculo toca el objeto")
	await esperar(2)
	comprobar(caja_golpe.linear_velocity.z < -1.5, "el golpe transmite impulso")
	a.soltar_en_suelo({"name":"Revolver", "mag":3, "reserve":9}, Vector3(1, 0, 8), 0.0)
	var item: Dictionary = a.suelo.back()
	var arma := item.nodo as ObjetoDinamico
	await esperar(3)
	comprobar(arma != null and arma.continuous_cd and arma.radio_vertical() < 0.4, "arma tumbada con CCD")
	a._empezar_recoger(item)
	arma.global_position += Vector3.RIGHT * 5.0
	a._paso_recoger()
	comprobar(a.recogiendo == null and a.suelo.has(item), "no se recoge a distancia un arma desplazada")


func probar_agua() -> void:
	var agua := preload("res://scripts/nivel/agua_canal.gd").new()
	agua.position = Vector3(-12, 1.8, 0)
	agua.ancho_agua = 10.0
	agua.largo_agua = 12.0
	agua.amplitud_agua = 0.0
	agua.corriente_agua = Vector2.ZERO
	current_scene.add_child(agua)
	var madera := caja(Vector3(-12, 2.5, 1), Vector3(1.5, 0.48, 0.7), 0.65, 1.7)
	var metal := caja(Vector3(-12, 2.5, -1), Vector3.ONE * 0.6, 2.0)
	var barra := caja(Vector3(-15, 0.92, 0), Vector3(0.1, 1.4, 0.1), 0.7, 1.0)
	barra.angular_velocity = Vector3.UP * 8.0
	madera.rotation.z = 0.35
	comprobar(madera.brazo_flotacion(0, madera.radio_vertical()).x < 0.0, "el extremo sumergido recibe mayor empuje")
	await esperar(24)
	comprobar(barra.angular_velocity.y > 0 and barra.angular_velocity.y < 3, "el agua frena una barra sin invertir su giro")
	await esperar(111)
	comprobar(absf(madera.position.y - agua.position.y) < 0.28, "la madera flota")
	comprobar(metal.position.y < 0.36 and metal.position.y > 0.26, "el metal descansa en el lecho")
