extends SceneTree
## Verifica olas, vadeo, resistencia y flotación en el mapa real.

func _initialize() -> void:
	probar.call_deferred()


func _esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


func probar() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	var agua := current_scene.get_node("Canal/Agua")
	var j := current_scene.get_node("Jugador") as Jugador
	var fondo := Vector3(112, -4.65, 58)
	var y_antes: float = agua.altura_en(fondo)
	j.teletransportar(fondo, 0.0)
	await _esperar(18)
	var profundidad := j.profundidad_agua
	var cambian_olas := absf(agua.altura_en(fondo) - y_antes) > 0.002
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_W
	tecla.pressed = true
	Input.parse_input_event(tecla)
	await _esperar(70)
	var velocidad_mojado := Rbx.flat(j.vel_real).length()
	j.teletransportar(Vector3(4, 0, 64), 0.0)
	await _esperar(70)
	var velocidad_seco := Rbx.flat(j.vel_real).length()
	tecla.pressed = false
	Input.parse_input_event(tecla)
	var salio := j.profundidad_agua < 0.02

	# El mismo control de gas se simula en seco y en el fondo horizontal.
	var moto := Moto.new()
	current_scene.add_child(moto)
	moto.set_physics_process(false)
	moto.global_position = fondo + Vector3(3, 0, 4)
	moto._poner_en_el_suelo()
	await _esperar(20)
	var moto_mojada := moto.profundidad_agua
	moto.aparcada = false
	moto.vel_h = moto.adelante() * 20.0
	moto.paso(1.0 / 60.0, {})
	var v_mojada := absf(moto.velocidad())
	moto.piloto = j
	moto._mano = true
	moto._paso_motor(1.0 / 60.0, v_mojada, 0.0)
	var sin_caucho_sumergido := moto._huella == null and moto._nivel_arrastre < 0.001
	moto.piloto = null
	moto._mano = false
	moto.global_position = Vector3(6, 0, 79)
	moto._poner_en_el_suelo()
	await _esperar(8)
	moto.aparcada = false
	moto.vel_h = moto.adelante() * 20.0
	moto.paso(1.0 / 60.0, {})
	var v_seca := absf(moto.velocidad())

	var objeto := RigidBody3D.new()
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 0.20
	forma.shape = esfera
	objeto.add_child(forma)
	objeto.position = Vector3(fondo.x, -3.46, fondo.z + 6.0)
	current_scene.add_child(objeto)
	await _esperar(135)
	var flota := objeto.global_position.y > -4.05 and objeto.global_position.y < -3.10
	var andar_ok := profundidad > 1.2 and velocidad_mojado < velocidad_seco * 0.75 and salio
	var moto_ok := moto_mojada > 1.2 and moto.profundidad_agua < 0.02 		and v_mojada < v_seca - 0.45 and sin_caucho_sumergido
	var manchas_antes := Efectos._decals
	var base_tinte: Vector3 = fondo + Vector3(2.0, 0.7, 13.0)
	var gotas_antes := Efectos.GotaSangre.activas
	Efectos.blood_at(current_scene, base_tinte, Vector3.UP, 1.0)
	var disuelta: bool = agua._tintes.size() == 1 and Efectos.GotaSangre.activas == gotas_antes
	var from_aire := base_tinte + Vector3(3.0, 2.7, 0.0)
	Efectos.blood_at(current_scene, from_aire, Vector3.DOWN, 1.0)
	await _esperar(58)
	var sin_manchas_en_fondo: bool = Efectos._decals == manchas_antes and agua._tintes.size() > 1
	await _esperar(840)
	var se_diluye: bool = agua._tintes.is_empty()
	var sangre_ok := disuelta and sin_manchas_en_fondo and se_diluye
	print("SANGRE_AGUA disuelta=", disuelta, " sin_manchas=", sin_manchas_en_fondo, " se_diluye=", se_diluye)
	var ok := cambian_olas and andar_ok and moto_ok and flota and sangre_ok
	print("AGUA_CANAL jugador=", velocidad_mojado, "/", velocidad_seco, " profundidad=", profundidad,
		" moto=", v_mojada, "/", v_seca, " profundidad moto=", moto_mojada,
		" sale=", salio, " flota=", flota, " olas=", cambian_olas, " fallos=", int(not ok))
	quit(int(not ok))
