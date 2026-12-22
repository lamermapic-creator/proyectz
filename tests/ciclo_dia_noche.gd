extends SceneTree
## Ciclo día/noche del Barrio del Canal: reloj, sol, luna, F1 y ausencia fuera del barrio.

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, texto: String) -> void:
	comprobaciones += 1
	if not ok:
		fallos += 1
		printerr("MAL ciclo: ", texto)


func esperar(cuadros: int) -> void:
	for i in cuadros:
		await process_frame


func cargar(ruta: String) -> void:
	change_scene_to_file(ruta)
	await scene_changed
	await esperar(10)


func ciclo() -> CicloDiaNoche:
	if current_scene == null:
		return null
	return current_scene.get_node_or_null("CicloDiaNoche") as CicloDiaNoche


func finito(v: float) -> bool:
	return not is_nan(v) and not is_inf(v)


func finito3(v: Vector3) -> bool:
	return finito(v.x) and finito(v.y) and finito(v.z)


func _barrer_transicion(c: CicloDiaNoche, sol: DirectionalLight3D, luna_luz: DirectionalLight3D) -> void:
	for fase in 8:
		c.poner_indice_fase(fase)
		_barrer_tramo(c, sol, luna_luz, 17.20, 19.60, "ocaso", fase)
		_barrer_tramo(c, sol, luna_luz, 4.60, 7.20, "amanecer", fase)


func _barrer_tramo(c: CicloDiaNoche, sol: DirectionalLight3D, luna_luz: DirectionalLight3D, desde: float, hasta: float, tramo: String, fase: int) -> void:
	var hora := desde
	var sol_e := -1.0
	var luna_e := -1.0
	var sol_d := Vector3.ZERO
	var luna_d := Vector3.ZERO
	var sol_s := -1.0
	var luna_s := -1.0
	var saltos := 0
	var sombras := 0
	while hora <= hasta + 0.0001:
		c.poner_hora(hora)
		var dir_sol := sol.global_transform.basis.z
		var dir_luna := luna_luz.global_transform.basis.z
		var sombra_sol := sol.shadow_opacity if sol.shadow_enabled else 0.0
		var sombra_luna := luna_luz.shadow_opacity if luna_luz.shadow_enabled else 0.0
		if not finito(sol.light_energy) or sol.light_energy < 0.0 or not finito(luna_luz.light_energy) or luna_luz.light_energy < 0.0:
			saltos += 1
		if not finito3(dir_sol) or not finito3(dir_luna) or not finito(sombra_sol) or not finito(sombra_luna):
			saltos += 1
		if sol_e >= 0.0:
			if absf(sol.light_energy - sol_e) > 0.045 or absf(luna_luz.light_energy - luna_e) > 0.045:
				saltos += 1
			if sol.light_energy > 0.04 and sol_e > 0.04 and sol_d.dot(dir_sol) < 0.992:
				sombras += 1
			if luna_luz.light_energy > 0.04 and luna_e > 0.04 and luna_d.dot(dir_luna) < 0.992:
				sombras += 1
			if absf(sombra_sol - sol_s) > 0.28 or absf(sombra_luna - luna_s) > 0.28:
				sombras += 1
			if sombra_sol > 0.18 and sol_s > 0.18 and sol_d.dot(dir_sol) < 0.992:
				sombras += 1
			if sombra_luna > 0.18 and luna_s > 0.18 and luna_d.dot(dir_luna) < 0.992:
				sombras += 1
		sol_e = sol.light_energy
		luna_e = luna_luz.light_energy
		sol_d = dir_sol
		luna_d = dir_luna
		sol_s = sombra_sol
		luna_s = sombra_luna
		hora += 0.02
	comprobar(saltos == 0, "sin saltos de energía en el %s de la fase %d" % [tramo, fase])
	comprobar(sombras == 0, "sin cambio brusco de sombra con luz activa en el %s de la fase %d" % [tramo, fase])


func _comprobar_luna_tras_horizonte(c: CicloDiaNoche, luna_luz: DirectionalLight3D) -> void:
	for fase in 8:
		c.poner_indice_fase(fase)
		var hora := 0.0
		var adelantos := 0
		while hora < 24.0:
			c.poner_hora(hora)
			if c.direccion_sol().y > 0.0 and (luna_luz.light_energy > 0.0 or luna_luz.shadow_enabled):
				adelantos += 1
			hora += 0.02
		comprobar(adelantos == 0, "la luna no ilumina ni proyecta sombra con el sol sobre el horizonte en la fase %d" % fase)


## Ocho días consecutivos, sin saltar la medianoche ni el cambio de fase.
## --barrido-60 usa el paso de un fotograma a 60 FPS en vez de acelerar el barrido.
func _barrer_ciclo(c: CicloDiaNoche, sol: DirectionalLight3D, luna: DirectionalLight3D) -> void:
	var fps := 60 if "--barrido-60" in OS.get_cmdline_user_args() else 4
	var dt := 1.0 / fps
	var pasos := int(CicloDiaNoche.SEGUNDOS_CICLO) * fps
	var agua := current_scene.get_node("Canal/Agua").get("_material") as ShaderMaterial
	var cielo := c._cielo
	c.numero_dia = 1
	c.desfase_fase = 0
	c.poner_hora(9.75)
	comprobar(is_equal_approx(agua.get_shader_parameter("fuerza_destello"), 0.22), "destello al entrar en el barrio")
	for fase in 8:
		var salto_astro := 0.0
		var salto_luz := 0.0
		var salto_energia := 0.0
		var salto_sombra := 0.0
		var salto_agua := 0.0
		var adelantos := 0
		var dia_ok := true
		var noche_ok := true
		var vio_noche := false
		for i in pasos:
			var disco: Vector3 = cielo.get_shader_parameter("dir_luna")
			var astro: Vector3 = cielo.get_shader_parameter("dir_sol")
			var ds := sol.global_basis.z
			var dl := luna.global_basis.z
			var dominante := c.energia_luz()
			var reflejo: Vector3 = agua.get_shader_parameter("dir_luz")
			var es := sol.light_energy
			var el := luna.light_energy
			var ss := sol.shadow_opacity if sol.shadow_enabled else 0.0
			var sl := luna.shadow_opacity if luna.shadow_enabled else 0.0
			var agua_antes: float = agua.get_shader_parameter("fuerza_destello")
			c._avanzar(dt)
			var nueva_luna: Vector3 = cielo.get_shader_parameter("dir_luna")
			var nuevo_sol: Vector3 = cielo.get_shader_parameter("dir_sol")
			var destello: float = agua.get_shader_parameter("fuerza_destello")
			salto_astro = maxf(salto_astro, maxf(disco.angle_to(nueva_luna), astro.angle_to(nuevo_sol)))
			salto_luz = maxf(salto_luz, maxf(ds.angle_to(sol.global_basis.z), dl.angle_to(luna.global_basis.z)))
			salto_luz = maxf(salto_luz, reflejo.angle_to(agua.get_shader_parameter("dir_luz")))
			salto_energia = maxf(salto_energia, absf(dominante - c.energia_luz()))
			salto_energia = maxf(salto_energia, maxf(absf(es - sol.light_energy), absf(el - luna.light_energy)))
			var sombra_sol := sol.shadow_opacity if sol.shadow_enabled else 0.0
			var sombra_luna := luna.shadow_opacity if luna.shadow_enabled else 0.0
			salto_sombra = maxf(salto_sombra, maxf(absf(ss - sombra_sol), absf(sl - sombra_luna)))
			salto_agua = maxf(salto_agua, absf(agua_antes - destello))
			if nuevo_sol.y > 0.0 and (luna.light_energy > 0.0 or luna.shadow_enabled):
				adelantos += 1
			if c.fraccion_noche() == 0.0:
				dia_ok = dia_ok and is_equal_approx(destello, 0.22)
			if c.fraccion_noche() == 1.0:
				vio_noche = true
				noche_ok = noche_ok and c.indice_fase() == fase and is_equal_approx(c.fase_lunar(), float(CicloDiaNoche.FASES[fase].fase))
				noche_ok = noche_ok and is_equal_approx(destello, lerpf(0.08, 0.20, c.iluminacion_lunar()))
		print("BARRIDO fase=%d fps=%d pasos=%d grados_astro=%.6f grados_luz=%.6f energia=%.6f opacidad=%.6f agua=%.6f adelantos=%d" % [
			fase, fps, pasos, rad_to_deg(salto_astro), rad_to_deg(salto_luz), salto_energia, salto_sombra, salto_agua, adelantos])
		comprobar(salto_astro < 0.006 * dt, "posición continua de los discos en la fase %d" % fase)
		comprobar(salto_luz < 0.5 * dt, "orientación continua de las luces en la fase %d" % fase)
		comprobar(salto_energia < 0.10 * dt, "energía continua en la fase %d" % fase)
		comprobar(salto_sombra < 0.5 * dt, "opacidad continua en la fase %d" % fase)
		comprobar(adelantos == 0, "la luna espera al ocaso en la fase %d" % fase)
		comprobar(dia_ok and salto_agua < 0.02 * dt, "destello diurno y transición del agua en la fase %d" % fase)
		comprobar(vio_noche and noche_ok, "fase y destello nocturnos %d" % fase)
	comprobar(c.numero_dia == 9 and c.indice_fase() == 0 and is_equal_approx(c.hora, 9.75), "tras ocho días vuelve la fase inicial")
	c.numero_dia = 1
	c.poner_hora(9.75)


func _comprobar_medianoche(c: CicloDiaNoche, trucos: MenuTrucos) -> void:
	var botones := {}
	for b in trucos._raiz.find_children("*", "Button", true, false):
		botones[(b as Button).text] = b
	c.desfase_fase = 0
	for dia in [1, 8, 9]:
		c.numero_dia = dia
		c.poner_hora(23.25)
		var fase := c.indice_fase()
		botones["Una hora adelante"].pressed.emit()
		comprobar(c.numero_dia == dia + 1 and c.hora == 0.25 and c.indice_fase() == fase, "F1 avanza la fecha desde el día %d" % dia)
		c.numero_dia = dia + 1
		c.poner_hora(0.25)
		botones["Una hora atrás"].pressed.emit()
		comprobar(c.numero_dia == dia and c.hora == 23.25 and c.indice_fase() == fase, "F1 retrocede al día %d sin cambiar la luna" % dia)
	c.numero_dia = 1
	c.poner_hora(0.25)
	botones["Una hora atrás"].pressed.emit()
	comprobar(c.numero_dia == 1 and c.hora == 0.0, "el reloj se detiene al principio del día 1")
	c.poner_hora(9.75)


func probar() -> void:
	comprobar(CicloDiaNoche.SEGUNDOS_DIA == 900.0, "el día dura 15 minutos reales")
	comprobar(CicloDiaNoche.SEGUNDOS_NOCHE == 900.0, "la noche dura 15 minutos reales")
	comprobar(CicloDiaNoche.SEGUNDOS_CICLO == 1800.0, "24 horas de juego duran 30 minutos reales")
	comprobar(is_equal_approx(CicloDiaNoche.HORAS_POR_SEGUNDO * 900.0, 12.0), "12 horas de juego caben en 15 minutos")

	var shader := load("res://scripts/nivel/cielo_exterior.gdshader") as Shader
	comprobar(shader != null, "el shader del cielo carga")
	if shader != null:
		var codigo := shader.code
		comprobar(codigo.contains("disco_lunar") and codigo.contains("campo_estelar"), "el shader incluye luna y estrellas")
		comprobar(codigo.contains("RENDERER_COMPATIBILITY") and codigo.contains("HALF_RES"), "el shader cubre Compatibility y Forward+")
		var material := ShaderMaterial.new()
		material.shader = shader
		comprobar(material.shader != null, "el material del cielo acepta el shader")
		comprobar(shader.code.find("return;") < 0, "el shader del cielo no usa return")

	await cargar("res://escenas/pruebas_movimiento.tscn")
	comprobar(ciclo() == null, "la Zona de pruebas no tiene ciclo día/noche")
	if ResourceLoader.exists("res://escenas/zona_pruebas.tscn"):
		var zona := load("res://escenas/zona_pruebas.tscn") as PackedScene
		var zona_instancia := zona.instantiate() if zona != null else null
		comprobar(zona_instancia == null or zona_instancia.get_node_or_null("CicloDiaNoche") == null,
			"zona_pruebas.tscn, si existe, no tiene ciclo")
		if zona_instancia != null:
			zona_instancia.free()
	else:
		comprobar(true, "esta base no incluye zona_pruebas.tscn")

	ModoBarrio.sobrevivir = false
	await cargar("res://escenas/barrio_canal.tscn")
	var c := ciclo()
	comprobar(c != null, "el Barrio del Canal crea CicloDiaNoche")
	if c == null:
		print("CICLO_DIA_NOCHE comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
		quit(1)
		return
	comprobar(c.hora >= 9.5 and c.hora <= 10.0, "la partida arranca entre las 09:30 y las 10:00")
	comprobar(c.numero_dia == 1, "el primer día es el día 1")
	comprobar(c.nombre_fase() == "Luna llena", "la noche 1 empieza en luna llena")
	comprobar(is_equal_approx(c.fase_lunar(), 0.5), "la fase de la noche 1 es 0.5")

	var sol := current_scene.get_node("Sol") as DirectionalLight3D
	var luna_luz := current_scene.get_node_or_null("Luna") as DirectionalLight3D
	comprobar(luna_luz != null, "el barrio crea una luz lunar propia")
	var ambiente := current_scene.get_node("Ambiente") as WorldEnvironment
	var dir0 := c.direccion_sol()
	comprobar(finito3(dir0) and dir0.y > 0.35, "a media mañana el sol está sobre el horizonte")
	comprobar(sol.light_energy > 0.7, "a media mañana el sol ilumina el barrio")
	var hacia_luz := sol.global_transform.basis.z
	comprobar(hacia_luz.dot(dir0) > 0.98, "Sol apunta hacia la dirección solar")

	c.poner_hora(6.0)
	c.pausar_ciclo(false)
	c.poner_velocidad(1.0)
	c._avanzar(CicloDiaNoche.SEGUNDOS_DIA)
	comprobar(absf(c.hora - 18.0) < 0.02, "15 minutos de día avanzan de las 06:00 a las 18:00")
	c._avanzar(CicloDiaNoche.SEGUNDOS_NOCHE)
	comprobar(absf(c.hora - 6.0) < 0.02, "15 minutos de noche avanzan de las 18:00 a las 06:00")
	comprobar(c.numero_dia == 2, "al cerrar el ciclo avanza el número de día")

	c.numero_dia = 1
	c.desfase_fase = 0
	var nombres: Array[String] = []
	var energias_noche: Array[float] = []
	for i in 8:
		c.poner_indice_fase(i)
		c.poner_hora(22.5)
		nombres.append(c.nombre_fase())
		var energia_fase := luna_luz.light_energy if luna_luz.light_energy > sol.light_energy else sol.light_energy
		energias_noche.append(energia_fase)
		comprobar(finito(sol.light_energy) and sol.light_energy >= 0.0 and finito(luna_luz.light_energy) and luna_luz.light_energy >= 0.0,
			"energía lunar válida en fase %d" % i)
		comprobar(finito(ambiente.environment.ambient_light_energy) and ambiente.environment.ambient_light_energy >= 0.46,
			"la noche sigue legible en fase %d" % i)
		comprobar(finito3(c.direccion_luna()), "dirección lunar finita en fase %d" % i)
	comprobar(nombres[0] == "Luna llena" and nombres[4] == "Luna nueva", "la secuencia determinista empieza en llena y pasa por nueva")
	comprobar(nombres[1] == "Gibosa menguante" and nombres[7] == "Gibosa creciente", "las gibosas ocupan su lugar en el ciclo de 8 noches")
	comprobar(energias_noche[0] > energias_noche[4] + 0.04, "la luna llena ilumina más que la luna nueva")
	c.poner_indice_fase(0)
	c.poner_hora(22.5)
	comprobar(c.direccion_luna().y > 0.1 and luna_luz.global_transform.basis.z.y > 0.1 and luna_luz.light_energy > 0.2,
		"con luna llena la luz nocturna viene de la luna, por encima del horizonte")
	comprobar(sol.light_energy <= 0.001, "con luna llena de noche el sol ya no ilumina")
	c.poner_indice_fase(4)
	c.poner_hora(22.5)
	comprobar(c.direccion_luna().y < 0.0, "en luna nueva de noche la luna está bajo el horizonte")
	comprobar(sol.global_transform.basis.z.y >= 0.0, "aunque la luna esté bajo el horizonte, la luz no llega desde el suelo")
	comprobar(luna_luz.light_energy <= 0.001, "en luna nueva la luz lunar no ilumina desde debajo del horizonte")
	comprobar(ambiente.environment.ambient_light_energy >= 0.46, "la luna nueva deja la calle legible con ambiente")
	c.poner_indice_fase(0)
	var fase_a := c.fase_lunar()
	c.poner_indice_fase(0)
	comprobar(is_equal_approx(c.fase_lunar(), fase_a), "la fase lunar es repetible")

	var horas := [6.2, 9.75, 12.0, 17.8, 18.3, 19.4, 22.5, 3.0, 5.8]
	var previa := Vector3.ZERO
	for h in horas:
		c.poner_hora(h)
		var dir := c.direccion_sol()
		comprobar(finito3(dir) and is_equal_approx(dir.length(), 1.0), "dirección solar unitaria a las %.2f" % h)
		comprobar(finito(sol.light_energy) and sol.light_energy >= 0.0 and finito(luna_luz.light_energy) and luna_luz.light_energy >= 0.0,
			"energía de luz no negativa a las %.2f" % h)
		comprobar(finito(ambiente.environment.ambient_light_energy) and ambiente.environment.ambient_light_energy > 0.0,
			"ambiente positivo a las %.2f" % h)
		comprobar(finito(ambiente.environment.fog_density) and ambiente.environment.fog_density > 0.0, "niebla válida a las %.2f" % h)
		if previa != Vector3.ZERO:
			comprobar(previa.distance_to(dir) > 0.01, "el sol se mueve entre las %.2f y la hora anterior" % h)
		previa = dir
	c.poner_hora(7.0)
	var este := c.direccion_sol()
	c.poner_hora(17.0)
	var oeste := c.direccion_sol()
	comprobar(este.x < oeste.x, "el sol recorre el cielo de este a oeste")
	c.poner_hora(12.0)
	comprobar(c.direccion_sol().y > 0.45 and c.fraccion_dia() > 0.9, "a mediodía el sol está alto y es de día")
	c.poner_hora(23.0)
	comprobar(c.fraccion_noche() > 0.9, "a las 23:00 es de noche")
	var energia_previa := -1.0
	var dir_previa := Vector3.ZERO
	for h in [17.4, 17.8, 18.05, 18.35, 18.8, 19.3]:
		c.poner_hora(h)
		comprobar(finito(sol.light_energy) and sol.light_energy >= 0.0, "luz finita al cruzar el ocaso a las %.2f" % h)
		if energia_previa >= 0.0:
			comprobar(absf(sol.light_energy - energia_previa) < 0.55, "la energía no salta al cruzar el ocaso a las %.2f" % h)
			if sol.light_energy > 0.08 and energia_previa > 0.08:
				comprobar(dir_previa.dot(sol.global_transform.basis.z) > 0.15, "las sombras no cambian de golpe con luz visible a las %.2f" % h)
		energia_previa = sol.light_energy
		dir_previa = sol.global_transform.basis.z
	_barrer_transicion(c, sol, luna_luz)
	_barrer_ciclo(c, sol, luna_luz)
	_comprobar_luna_tras_horizonte(c, luna_luz)

	c.poner_hora(10.0)
	var hora_antes := c.hora
	paused = true
	await esperar(12)
	comprobar(is_equal_approx(c.hora, hora_antes), "la pausa del árbol detiene el reloj")
	paused = false
	c.pausar_ciclo(true)
	c._process(30.0)
	comprobar(is_equal_approx(c.hora, hora_antes), "pausar el ciclo detiene el reloj")
	c.pausar_ciclo(false)

	var jugador := current_scene.get_node("Jugador") as Jugador
	var trucos := jugador.get_node_or_null("MenuTrucos") as MenuTrucos
	comprobar(trucos != null, "en desarrollo existe el menú de trucos")
	if trucos != null:
		_comprobar_medianoche(c, trucos)
		var textos: Array[String] = []
		for b in trucos._raiz.find_children("*", "Button", true, false):
			textos.append((b as Button).text)
		comprobar(textos.has("Amanecer") and textos.has("Mediodía") and textos.has("Atardecer") and textos.has("Noche"),
			"F1 ofrece horas rápidas")
		comprobar(textos.has("Ciclo 1x") and textos.has("Ciclo 60x") and textos.has("Ciclo 300x") and textos.has("Pausar ciclo"),
			"F1 ofrece velocidades y pausa")
		comprobar(textos.has("Siguiente fase lunar"), "F1 permite avanzar la fase lunar")
		c.poner_hora(9.75)
		for b in trucos._raiz.find_children("*", "Button", true, false):
			if (b as Button).text == "Noche":
				(b as Button).pressed.emit()
		comprobar(c.hora > 21.0, "el botón Noche de F1 lleva el reloj a la noche")
		for b in trucos._raiz.find_children("*", "Button", true, false):
			if (b as Button).text == "Ciclo 60x":
				(b as Button).pressed.emit()
		comprobar(is_equal_approx(c.velocidad, 60.0), "el botón 60x cambia la velocidad")
		for b in trucos._raiz.find_children("*", "Button", true, false):
			if (b as Button).text == "Pausar ciclo":
				(b as Button).pressed.emit()
		comprobar(c.pausado, "el botón Pausar ciclo detiene el reloj")
		var fase_antes := c.indice_fase()
		for b in trucos._raiz.find_children("*", "Button", true, false):
			if (b as Button).text == "Siguiente fase lunar":
				(b as Button).pressed.emit()
		comprobar(c.indice_fase() == posmod(fase_antes + 1, 8), "F1 avanza la fase lunar")
		c.poner_velocidad(1.0)
		c.pausar_ciclo(false)

	ModoBarrio.sobrevivir = true
	await cargar("res://escenas/barrio_canal.tscn")
	comprobar(ciclo() != null, "Sobrevivir también usa el ciclo del barrio")
	comprobar(ciclo().hora >= 9.5 and ciclo().hora <= 10.0, "Sobrevivir reinicia el reloj a la mañana")
	comprobar(ciclo().numero_dia == 1 and ciclo().nombre_fase() == "Luna llena", "al recargar vuelve la noche 1 en luna llena")
	comprobar(current_scene.get_node_or_null("Luna") != null, "Sobrevivir también crea la luz lunar")

	ModoBarrio.sobrevivir = false
	print("CICLO_DIA_NOCHE comprobaciones=%d fallos=%d" % [comprobaciones, fallos])
	quit(1 if fallos else 0)
