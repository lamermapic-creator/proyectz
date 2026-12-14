extends SceneTree

var fallos := 0

func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, mensaje: String) -> void:
	if not ok:
		printerr("MAL suspensión ", mensaje)
		fallos += 1


func probar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(100, 1, 100)
	col.shape = caja
	piso.position.y = -0.5
	piso.add_child(col)
	mundo.add_child(piso)
	await physics_frame
	var referencia := 0.0
	for fps: int in [30, 60, 120]:
		var m := Moto.new()
		mundo.add_child(m)
		m.piloto = Node.new()
		m.add_child(m.piloto)
		m.aparcada = false
		m.motor_on = true
		var dt := 1.0 / fps
		for i in fps:
			m.paso(dt, {})
		comprobar(absf(m.sus_d - Moto.SUSP_SAG_PILOTO) < 0.002, "reposo con piloto")
		for i in fps:
			m.paso(dt, {"gas": 1.0})
		comprobar(m.sus_t > m.sus_d and m.carga_tras > m.carga_del, "tracción trasera")
		for i in int(fps * 0.2):
			m.paso(dt, {"freno": 1.0})
		comprobar(m.sus_d > m.sus_t and m.carga_del > m.carga_tras, "frenada")
		m.global_position.y += 6.0
		m.vel_v = 0.0
		m.apoyo = 0
		m.en_aire = true
		var pico := 0.0
		for i in fps * 2:
			m.paso(dt, {"gas": 1.0} if i < fps / 2.0 else {})
			if i + 1 == int(fps * 0.5):
				comprobar(m.apoyo == 0 and m.sus_d + m.sus_t < 0.01, "extensión en vuelo")
				comprobar(m.carga_del + m.carga_tras == 0.0 and m._omega_tras > m._omega_del, "giro libre")
			if m.apoyo == 2:
				pico = maxf(pico, m.sus_d)
		print("SUSPENSION fps=%d pico=%.4f reposo=%.4f" % [fps, pico, m.sus_d])
		comprobar(pico > 0.32 and pico <= Moto.SUSP_RECORRIDO, "aterrizaje")
		comprobar(absf(m.sus_t - m.sus_d) < 0.05, "retorno tras aterrizar")
		if referencia > 0.0:
			comprobar(absf(pico - referencia) < 0.065, "pico consistente entre frecuencias")
		referencia = pico
		# El borde del piso queda entre los dos ejes.
		m.global_position = Vector3(0, 0, 50)
		m.vel_h = Vector3.ZERO
		m.vel_v = 0.0
		m.paso(dt, {})
		comprobar(m.apoyo == 1 and m.carga_tras == 0.0 and m.carga_del > 0.0, "solo apoya la horquilla")
		m.gas = 1.0
		m.paso(dt, {"gas": 1.0})
		comprobar(m._acel_long <= 0.01, "sin empuje con la rueda motriz en el aire")
		m.free()
	print("SUSPENSION_DINAMICA fallos=", fallos)
	quit(1 if fallos else 0)
