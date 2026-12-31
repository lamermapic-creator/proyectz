extends SceneTree
## Verifica olas, vadeo, resistencia y flotación en el mapa real.
const Pelicula := preload("res://scripts/fisica/pelicula_sangre.gd")
const LIMITE_CUADROS := 10800
var _cerrada := false


func _initialize() -> void:
	_vigilar.call_deferred()
	probar.call_deferred()


func _vigilar() -> void:
	# Cuadros de física: con --fixed-fps el reloj de pared no coincide.
	for i in LIMITE_CUADROS:
		if _cerrada:
			return
		await physics_frame
	if _cerrada:
		return
	printerr("AGUA_CANAL: la prueba no terminó")
	print("AGUA_CANAL jugador=0/0 profundidad=0 moto=0/0 profundidad moto=0 sale=false flota=false olas=false fallos=1")
	_cerrar(false)


func _cerrar(ok: bool) -> void:
	if _cerrada:
		return
	_cerrada = true
	quit(0 if ok else 1)


func _esperar(cuadros: int) -> void:
	for i in cuadros:
		await physics_frame


func _capas_en(soporte: Node) -> Array:
	var capas: Array = []
	for hijo in soporte.get_children():
		if hijo.is_in_group(Pelicula.GRUPO):
			capas.append(hijo)
	return capas


func _masa_charco(soporte: Node) -> float:
	var total := 0.0
	for capa in _capas_en(soporte):
		var masa = capa.get("masa")
		if masa == null:
			return -1.0
		for v in masa:
			total += float(v)
	return total


func _celdas_charco(soporte: Node) -> int:
	var n := 0
	for capa in _capas_en(soporte):
		var masa = capa.get("masa")
		if masa == null:
			return -1
		for v in masa:
			if float(v) > 0.0:
				n += 1
	return n


func _marcas_ajenas(soporte: Node) -> int:
	var n := 0
	for hijo in soporte.get_children():
		if hijo is CollisionShape3D:
			continue
		if not hijo.is_in_group(Pelicula.GRUPO):
			n += 1
	return n


func _probar_disparo() -> bool:
	var j := preload("res://escenas/jugador.tscn").instantiate() as Jugador
	j.position = Vector3(6, 40, 75)
	current_scene.add_child(j)
	j.set_process(false)
	j.set_physics_process(false)
	j.get_node("Animador").set_process(false)
	j.arsenal.set_process(false)
	j.arsenal._equipar("Pistola")
	j.arsenal.switching = null
	j.arsenal.modelo_mano.visible = true
	j.arsenal.draw_until = -100.0
	j.aiming = true
	j.en_suelo = true
	var blanco := Maniqui.new()
	current_scene.add_child(blanco)
	blanco.set_process(false)
	var objetivo := Vector3(114.0, -3.82, 100.0)
	blanco.global_position += objetivo - blanco.centro()
	var modelo := j.arsenal.modelo_mano as Node3D
	var boca := modelo.get_node("Muzzle") as Node3D
	var vida := blanco.health
	for distancia in [5.0, 0.45]:
		j.camara.global_position = objetivo + Vector3.BACK * distancia
		j.camara.look_at(objetivo)
		modelo.global_transform = j.camara.global_transform
		boca.global_transform = j.camara.global_transform
		j.arsenal.last_shot = -100.0
		await _esperar(2)
		j.arsenal.shoot()
		print("DISPARO_AGUA distancia=", distancia, " disparo=", j.arsenal.last_shot > -100.0, " vida=", blanco.health)
		if j.arsenal.last_shot == -100.0 or (distancia > 1.0 and blanco.health != vida):
			return false
	return blanco.health < vida and blanco.vivo()


func _probar_nivel_local(agua: Node) -> bool:
	# Comparar dentro del mismo tick para excluir el oleaje ambiental.
	var centro: Vector3 = agua.global_position
	agua._superficie.enfocar(Vector2(centro.x, centro.z))
	var inicial: float = agua.altura_en(centro)
	agua.impacto_agua(centro, Vector3.DOWN * 10.0, 0.8, 0.7, true)
	agua._superficie.avanzar(1.0 / 30.0)
	var cambio: float = agua.altura_en(centro) - inicial
	var onda: float = agua._superficie.muestra(Vector2(centro.x, centro.z))
	print("NIVEL_LOCAL cambio=", cambio, " onda=", onda)
	return cambio < -0.02 and absf(cambio - clampf(onda, -0.18, 0.18)) < 0.00001


func _probar_estela(agua: Node) -> bool:
	var caja := RigidBody3D.new()
	caja.gravity_scale = 0.0
	caja.set_meta("flotabilidad", 0.0)
	caja.set_meta("radio_agua", 0.54)
	caja.position = Vector3(111, -3.21, 104)
	var forma := CollisionShape3D.new()
	var volumen := BoxShape3D.new()
	volumen.size = Vector3(0.60, 1.08, 1.60)
	forma.shape = volumen
	caja.add_child(forma)
	current_scene.add_child(caja)
	var id := caja.get_instance_id()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.global_position = caja.position + Vector3.UP * 5.0
	cam.make_current()
	var anillos: int = agua._indice
	for i in 19:
		caja.linear_velocity = Vector3(4.8, 0.0, 0.0)
		await physics_frame
	var tramo_x: Vector4 = agua._emisores.get(id, {}).get("perfil", Vector4.ZERO)
	for i in 17:
		caja.linear_velocity = Vector3(0.0, 0.0, -4.8)
		await physics_frame
	var tramo_z: Vector4 = agua._emisores.get(id, {}).get("perfil", Vector4.ZERO)
	var presion: bool = agua._superficie.altura_maxima > 0.001
	cam.queue_free()
	var sigue_el_giro := tramo_x.x > 0.93 and tramo_z.y < -0.93
	var ancho := tramo_x.z > tramo_z.z + 0.36
	caja.linear_velocity = Vector3.ZERO
	await _esperar(7)
	var quedan_ondas: bool = not agua._estelas.is_empty() and not agua._emisores.has(id)
	var sin_anillos: bool = agua._indice == anillos
	caja.queue_free()
	await _esperar(155)
	var se_disipa: bool = agua._estelas.is_empty()
	print("ESTELA presión=", presion, " rumbo=", sigue_el_giro, " huella=", ancho, " se_frena=", quedan_ondas,
		" sin_anillos=", sin_anillos, " se_disipa=", se_disipa)
	return presion and sigue_el_giro and ancho and quedan_ondas and sin_anillos and se_disipa


func _probar_salto(j: Jugador, agua: Node, fondo: Vector3) -> bool:
	j.teletransportar(fondo, 0.0)
	j.set_stance(0)
	for i in 32:
		await physics_frame
		if j.en_suelo:
			break
	var origen: int = agua._indice
	j.jump_or_vault()
	var arriba := false
	for i in 75:
		arriba = arriba or j.global_position.y - j.center_cur > agua.altura_en(j.global_position) + 0.18
		await physics_frame
	var cantidad := posmod(agua._indice - origen, agua.RASTROS)
	var impacto: Vector4 = agua._rastros[posmod(agua._indice - 1, agua.RASTROS)]
	await _esperar(15)
	var sin_repetir: bool = cantidad == 1 and posmod(agua._indice - origen, agua.RASTROS) == 1
	print("SALTO_AGUA emergio=", arriba, " impacto=", impacto.w, " contactos=", cantidad)
	return arriba and sin_repetir and absf(impacto.w) > 0.35


func _probar_gotas(agua: Node) -> bool:
	var gotas := preload("res://scripts/nivel/gotas_canal.gd").new()
	current_scene.add_child(gotas)
	var punto := Vector3(112, -3.22, 83)
	punto.y = agua.altura_en(punto)
	gotas.emitir(punto, Vector3(0, -10.5, 0), 0.72, 0.65)
	var cantidad := gotas._gotas.size()
	gotas.dibujar(1.0)
	var ocultas := gotas.multimesh.visible_instance_count == 0 and not gotas.visible
	gotas.dibujar(0.0)
	var visibles := gotas.multimesh.visible_instance_count == cantidad and gotas.visible
	var pico := 0.0
	for i in 80:
		gotas.avanzar(1.0 / 60.0, agua)
		for gota in gotas._gotas:
			pico = maxf(pico, gota.posicion.y - punto.y)
	var retorna := gotas._gotas.is_empty()
	gotas.queue_free()
	print("GOTAS_AGUA cantidad=", cantidad, " pico=", snappedf(pico, 0.001), " retorna=", retorna, " vista_sumergida=", ocultas, " vista_exterior=", visibles)
	return cantidad >= 40 and pico >= 0.65 and retorna and ocultas and visibles


func probar() -> void:
	seed(33)
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	var agua := current_scene.get_node("Canal/Agua")
	var j := current_scene.get_node("Jugador") as Jugador
	var fondo := Vector3(112, -4.65, 58)
	j.invencible = true
	var salto_ok := await _probar_salto(j, agua, fondo)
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

	# Un casquillo se expulsa por la ruta real. Debe frenarse aun cuando su capa
	# no se use para las colisiones del jugador.
	Efectos.casquillo(j, Vector3(115, -2.75, 67), Vector3.RIGHT)
	var casquillo: RigidBody3D = Efectos._casquillos.back()
	var inicial := casquillo.linear_velocity.x
	await _esperar(33)
	var casquillo_ok := absf(casquillo.linear_velocity.x) < inicial * 0.46 and casquillo.global_position.y < -3.22
	var a := Vector3(115, 5, 74)
	var b := Vector3(115, -80, 74)
	var cruce: float = agua.entrada_gota(a, b)
	var punto := a.lerp(b, cruce)
	var cruce_ok: bool = cruce > 0.0 and absf(punto.y - agua.altura_en(punto)) < 0.02
	cruce_ok = cruce_ok and agua.entrada_gota(Vector3(110, -3.5, 0), Vector3(115, -3.5, 0)) == 0.0 \
		and agua.entrada_gota(Vector3(95, -3.5, 0), Vector3(139, -3.5, 0)) > 0.0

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
	# Dos gotas caen juntas. La segunda debe aumentar el área de la primera.
	var soporte := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(3.0, 0.3, 3.0)
	col.shape = caja
	soporte.add_child(col)
	current_scene.add_child(soporte)
	soporte.global_position = Vector3(12, 30, 74)
	var cantidades: Array[float] = []
	var celdas: Array[int] = []
	for i in 2:
		var gota := Efectos.GotaSangre.new()
		gota.diametro = 0.13
		current_scene.add_child(gota)
		gota.global_position = soporte.global_position + Vector3.UP
		await _esperar(34)
		cantidades.append(_masa_charco(soporte))
		celdas.append(_celdas_charco(soporte))
	var capas := _capas_en(soporte).size()
	var manchas_ok := cantidades[0] > 0.0 and cantidades[1] > cantidades[0] \
		and celdas[0] > 0 and celdas[1] >= celdas[0] \
		and capas == 1 and _marcas_ajenas(soporte) == 0
	var sangre_ok := disuelta and sin_manchas_en_fondo and se_diluye and manchas_ok
	print("CONTACTO_AGUA casquillo=", casquillo_ok, " cruce=", cruce_ok, " manchas=", cantidades, " celdas=", celdas, " capas=", capas)
	print("SANGRE_AGUA disuelta=", disuelta, " sin_manchas=", sin_manchas_en_fondo, " se_diluye=", se_diluye)
	var estela_ok := await _probar_estela(agua)
	var gotas_ok := _probar_gotas(agua)
	var disparo_ok := await _probar_disparo()
	print("ALCANCE_SUMERGIDO ok=", disparo_ok)
	var ok := _probar_nivel_local(agua) and gotas_ok and salto_ok and estela_ok and disparo_ok and cambian_olas and andar_ok and moto_ok and flota and sangre_ok and casquillo_ok and cruce_ok
	print("AGUA_CANAL jugador=", velocidad_mojado, "/", velocidad_seco, " profundidad=", profundidad,
		" moto=", v_mojada, "/", v_seca, " profundidad moto=", moto_mojada,
		" sale=", salio, " flota=", flota, " olas=", cambian_olas, " fallos=", int(not ok))
	_cerrar(ok)
