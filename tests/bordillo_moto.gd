extends SceneTree
## BUG-001: roce lateral de la moto contra el bordillo oeste del Canal.
## Moto en (-14.3, 0.3, 30), rumbo 3°, W mantenido. El canto está en x=-15
## y mide 0,15 studs. A 1,5° debe seguir subiendo el bordillo.
var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL bordillo moto: ", texto)


func cuadros(n: int) -> void:
	for i in n:
		await physics_frame


func colocar(rumbo_deg: float) -> Moto:
	var m := Moto.new()
	current_scene.add_child(m)
	m.global_position = Vector3(-14.3, 0.3, 30.0)
	m.rumbo = deg_to_rad(rumbo_deg)
	m.rotation.y = m.rumbo
	m.piloto = Node.new()
	m.add_child(m.piloto)
	m.aparcada = false
	m.motor_on = true
	m._poner_en_el_suelo()
	return m


func conducir(m: Moto, pasos: int, gas: float) -> Dictionary:
	var quieta := 0
	var quieta_max := 0
	var fantasma := 0
	var prev := m.global_position
	var recorrido := 0.0
	var vmax := 0.0
	for i in pasos:
		await physics_frame
		m.paso(1.0 / 60.0, {"gas": gas})
		var ahora := m.global_position
		var paso := Vector2(ahora.x - prev.x, ahora.z - prev.z).length()
		recorrido += paso
		vmax = maxf(vmax, absf(m.velocidad()))
		if paso < 0.012:
			quieta += 1
			quieta_max = maxi(quieta_max, quieta)
			if absf(m.velocidad()) > 4.0:
				fantasma += 1
		else:
			quieta = 0
		prev = ahora
	return {
		"quieta_max": quieta_max,
		"fantasma": fantasma,
		"recorrido": recorrido,
		"vmax": vmax,
		"pos": m.global_position,
		"v": m.velocidad(),
		"y": m.global_position.y,
		"caida": m.caida,
	}


func probar() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	await cuadros(20)
	var dz := current_scene.get_node_or_null("Zombis") as DirectorZombis
	if dz != null:
		for zombi in dz.zombis():
			zombi.queue_free()
		await cuadros(2)

	var roce := colocar(3.0)
	await cuadros(2)
	# 2 s bastan para pasar el atasco del bordillo; más adelante hay un frente de hormigón.
	var con_gas := await conducir(roce, 120, 1.0)
	print("BORDILLO roce pos=", con_gas.pos, " v=", con_gas.v, " vmax=", con_gas.vmax,
		" recorrido=", con_gas.recorrido, " quieta=", con_gas.quieta_max, " fantasma=", con_gas.fantasma)
	comprobar(not bool(con_gas.caida), "el roce a 3° no tira la moto")
	comprobar(float(con_gas.recorrido) > 12.0, "a 3° sigue a lo largo del bordillo (recorrido %.2f)" % float(con_gas.recorrido))
	comprobar(int(con_gas.quieta_max) < 12, "a 3° no se clava (quieta %d cuadros)" % int(con_gas.quieta_max))
	comprobar(int(con_gas.fantasma) == 0, "a 3° no hay velocidad fantasma (%d cuadros)" % int(con_gas.fantasma))
	comprobar(roce.global_position.z < 18.0, "a 3° avanza más allá del atasco (z=%.2f)" % roce.global_position.z)
	var v_suelta := roce.velocidad()
	var p_suelta := roce.global_position
	var sin_gas := await conducir(roce, 60, 0.0)
	var avance_suelta := Vector2(roce.global_position.x - p_suelta.x, roce.global_position.z - p_suelta.z).length()
	print("BORDILLO suelta pos=", sin_gas.pos, " v=", sin_gas.v, " avance=", avance_suelta, " v_antes=", v_suelta)
	comprobar(absf(float(sin_gas.v)) < absf(v_suelta) - 1.0 or absf(float(sin_gas.v)) < 2.0,
		"al soltar W la velocidad baja (%.2f -> %.2f)" % [v_suelta, float(sin_gas.v)])
	comprobar(avance_suelta > 0.4 or absf(float(sin_gas.v)) < 2.0,
		"al soltar W no queda quieta con velocidad (avance %.2f, v %.2f)" % [avance_suelta, float(sin_gas.v)])
	roce.queue_free()
	await cuadros(2)

	var subida := colocar(1.5)
	await cuadros(2)
	var trepa := await conducir(subida, 180, 1.0)
	print("BORDILLO subida pos=", trepa.pos, " v=", trepa.v, " y=", trepa.y, " recorrido=", trepa.recorrido)
	comprobar(not bool(trepa.caida), "a 1,5° no se cae")
	comprobar(float(trepa.y) > 0.10, "a 1,5° sube el bordillo (y=%.3f)" % float(trepa.y))
	comprobar(float(trepa.recorrido) > 20.0, "a 1,5° sigue avanzando (recorrido %.2f)" % float(trepa.recorrido))
	subida.queue_free()

	print("BORDILLO_MOTO comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(int(fallos > 0))
