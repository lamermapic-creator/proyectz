extends SceneTree
const Pelicula := preload("res://scripts/fisica/pelicula_sangre.gd")
const Rastro := preload("res://scripts/fisica/rastro_sangre.gd")
const Agua := preload("res://scripts/nivel/agua_canal.gd")
var fallos := 0
var pruebas := 0


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--carga"):
		medir_carga.call_deferred()
	else:
		probar.call_deferred()


func verificar(ok: bool, mensaje: String) -> void:
	pruebas += 1
	if not ok:
		fallos += 1
		printerr("MAL sangre: ", mensaje)


func esperar(n: int) -> void:
	for i in n:
		await physics_frame


func bloque(p: Vector3, tam: Vector3) -> StaticBody3D:
	var suelo := StaticBody3D.new()
	suelo.position = p
	var caja := BoxShape3D.new()
	caja.size = tam
	var forma := CollisionShape3D.new()
	forma.shape = caja
	suelo.add_child(forma)
	current_scene.add_child(suelo)
	return suelo


func volumen(capa: Pelicula) -> float:
	var total := 0.0
	for v in capa.masa:
		total += v
	return total


func probar() -> void:
	seed(53)
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var suelo := bloque(Vector3(-3, -0.5, 0), Vector3(6, 1, 12))
	var mesa := bloque(Vector3(3, 1, 0), Vector3(2, 2, 3))
	var actor := CharacterBody3D.new()
	actor.position = Vector3(-5, 3, 0)
	mundo.add_child(actor)
	await esperar(2)
	var a := Efectos.GotaSangre.new()
	var b := Efectos.GotaSangre.new()
	mundo.add_child(a)
	mundo.add_child(b)
	a.position = Vector3(0, 3, 0)
	b.position = a.position + Vector3.RIGHT * 0.14
	a.velocidad = Vector3.UP
	b.velocidad = Vector3.DOWN
	Efectos._par_gotas(a, b, 1.0 / 60.0)
	verificar(a.velocidad.x > 0 and b.velocidad.x < 0 and a.velocidad.y < 1.0, "cohesión y viscosidad")
	verificar((a.velocidad + b.velocidad).length() < 0.001, "conserva el momento")
	b.position = a.position + Vector3.RIGHT * 0.03
	b.velocidad = a.velocidad
	Efectos._par_gotas(a, b, 1.0 / 60.0)
	verificar(b.is_queued_for_deletion() and absf(pow(a.diametro, 3) - 0.002) < 0.000001, "fusión sin perder volumen")
	a.queue_free()
	var punto := Vector3(-0.16, 0, 0)
	for i in 3:
		Efectos._crear_gota(mundo, punto + Vector3.UP * 0.36, Vector3.DOWN * 2, 0.16, null)
	await esperar(54)
	var capas := get_nodes_in_group(Pelicula.GRUPO)
	verificar(capas.size() == 1, "tres impactos forman un solo charco")
	if not capas.is_empty():
		var capa := capas[0] as Pelicula
		var antes := volumen(capa)
		verificar(absf(antes - 3 * pow(0.16, 3)) < 0.00001, "conservación de volumen al extenderse")
		var activas := 0
		var en_aire := false
		for i in capa.masa.size():
			if capa.masa[i] > 0:
				activas += 1
				en_aire = en_aire or (i % Pelicula.LADO) > Pelicula.MEDIO + 1
		verificar(activas > 7 and not en_aire, "expansión limitada por el borde")
		var pie := Rastro.new()
		pie.contacto(actor, punto, Vector3.LEFT, false)
		verificar(pie.carga > 0 and absf(volumen(capa) + pie.carga - antes) < 0.000001, "la suela extrae volumen")
		pie.contacto(actor, Vector3(-2, 0, 0), Vector3.LEFT, false)
		verificar(get_node_count_in_group(Rastro.GRUPO) == 1, "pisada en seco")
		var rueda := Rastro.new(true)
		rueda.contacto(actor, punto, Vector3.LEFT, false)
		rueda.contacto(actor, Vector3(-2, 0, 1), Vector3.LEFT, false)
		verificar(get_node_count_in_group(Rastro.GRUPO) == 2, "transferencia al neumático")
		var agua := Agua.new()
		agua.position = Vector3(20, 0, 0)
		agua.ancho_agua = 8
		mundo.add_child(agua)
		var resto := rueda.carga
		rueda.contacto(actor, agua.position, Vector3.LEFT, true)
		verificar(rueda.carga == 0 and agua._masas_tinte.size() == 1 and absf(agua._masas_tinte[0] - resto * 13) < 0.000001, "lavado y transferencia al canal")
		var objeto := ObjetoDinamico.caja(Vector3.ONE, null, 1.0, "Wood", 1.2)
		objeto.freeze = true
		objeto.position = agua.position - Vector3.UP * 0.8
		mundo.add_child(objeto)
		Efectos.splat(mundo, objeto.position + Vector3.UP * 0.5, Vector3.UP, Color.RED, 0.24, 44.0, objeto, true)
		verificar(objeto.has_meta("manchas_lavables"), "la mancha viaja con el objeto")
		await esperar(10)
		verificar(not objeto.has_meta("manchas_lavables") and agua.concentracion_en(objeto.position) > 0, "el agua lava el objeto sumergido")
		capa._secar(1.0)
		verificar(capa.recoger(punto) == 0, "la sangre seca no mancha")
	Efectos._crear_gota(mundo, Vector3(1.7, 1.8, 0), Vector3.RIGHT * 6.0, 0.18, null)
	await esperar(32)
	var baja := false
	for r in get_nodes_in_group(Efectos.RegueroSangre.RASTROS):
		baja = baja or (r.suelo == mesa and r.punta.y < 1.25 and absf(r.punta.x - 2.0) < 0.01)
	verificar(baja, "el reguero sigue la pared vertical")
	var pista := bloque(Vector3(80, -0.5, 0), Vector3(120, 1, 20))
	await esperar(2)
	var inicio := Vector3(30, 0, 0)
	Pelicula.verter(pista, inicio, Vector3.UP, 0.001, null)
	var borde := inicio + Vector3.RIGHT * Pelicula.PASO * 11
	Pelicula.verter(pista, borde, Vector3.UP, 0.04, null)
	await esperar(30)
	var izq := Pelicula._parcela(pista, inicio, Vector3.UP, null, false)
	var der := Pelicula._parcela(pista, borde + Vector3.RIGHT * Pelicula.PASO, Vector3.UP, null, false)
	verificar(der != null and der != izq and volumen(der) > 0, "el flujo atraviesa la unión")
	if der != null:
		verificar(absf(volumen(der) + volumen(izq) - 0.041) < 0.000001, "el margen no duplica el líquido")
		verificar(der._imagen.get_pixel(0, 12).r > 0, "espesor compartido en la unión")
		var previo := volumen(der)
		Pelicula.verter(pista, borde, Vector3.UP, 0.01, null, Vector3.RIGHT * 10)
		verificar(volumen(der) > previo and absf(volumen(der) + volumen(izq) - 0.051) < 0.000001, "impacto rasante entre parcelas")
	for i in 30:
		Pelicula.verter(pista, Vector3(35 + i * 3, 0, 4), Vector3.UP, 0.003, null)
	verificar(get_node_count_in_group(Pelicula.GRUPO) == Pelicula.MAXIMAS, "presupuesto de charcos")
	var rig := RigPersonaje.new()
	mundo.add_child(rig)
	var tronco := Node3D.new()
	rig.add_child(tronco)
	var brazo := Node3D.new()
	tronco.add_child(brazo)
	tronco.position = Vector3(0, 7, 0)
	Efectos.chorro(brazo, Vector3.ZERO, Vector3.UP, 1.0, 0.5, 0.1)
	await esperar(5)
	verificar(tronco.get_meta("reserva_sangre", 1.0) < 1.0, "el chorro consume la reserva del cuerpo")
	tronco.set_meta("reserva_sangre", 0.0)
	Efectos.chorro(tronco, Vector3.ZERO, Vector3.UP, 1.0, 0.5, 0.1)
	await esperar(10)
	verificar(not tronco.has_node("ChorroSangre") and not brazo.has_node("ChorroSangre"), "dos heridas dejan de emitir al agotarse la reserva")
	mundo.free()
	await probar_zombi()
	print("SANGRE_FLUIDA comprobaciones=", pruebas, " fallos=", fallos)
	quit(int(fallos > 0))


## Medida comparativa local, sin objetivo de FPS. Ejecutar con --fixed-fps 60.
func medir_carga() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	bloque(Vector3(0, -0.5, 0), Vector3(100, 1, 100))
	await esperar(3)
	var tiempos := PackedFloat64Array()
	for i in 540:
		var inicio := Time.get_ticks_usec()
		if i % 6 == 0:
			seed(255 + i)
			for j in 3:
				Efectos.blood_at(mundo, Vector3(j * 2, 1.5, 0), Vector3.UP, 1.3)
		await physics_frame
		if i > 60:
			tiempos.append((Time.get_ticks_usec() - inicio) * 0.001)
	tiempos.sort()
	print("CARGA_SANGRE mediana_ms=", tiempos[239], " p95_ms=", tiempos[455], " nodos=", get_node_count())
	quit()


func probar_zombi() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := bloque(Vector3(0, -0.5, 0), Vector3(48, 1, 48))
	var z := Zombi.new()
	z.variante_visual = "civil"
	z.position = Vector3.UP * Zombi.CENTRO
	z.deambula = false
	mundo.add_child(z)
	z.set_physics_process(false)
	z.set_process(false)
	var observador := Node3D.new()
	mundo.add_child(observador)
	observador.add_to_group("jugador")
	await esperar(3)
	var pecho: Node3D = z.rig.P.UpperTorso
	z.recibir_disparo(22.0, "UpperTorso", Vector3.FORWARD, pecho.global_position + Vector3.BACK * 0.4)
	var nubes := get_nodes_in_group(Efectos.Abanico.GRUPO)
	verificar(nubes.size() == 1 and nubes[0].patron == Efectos.Patron.BALA, "el zombi emite una sola vez al recibir el disparo")
	var emisor := pecho.get_node_or_null("ChorroSangre") as Efectos.ChorroSangre
	verificar(emisor != null and emisor.restantes > 0 and pecho.has_node("Heridas/Perforacion"), "perforación y goteo residual anclados al modelo")
	await esperar(98)
	verificar(get_node_count_in_group(Pelicula.GRUPO) > 0, "la sangre de un zombi real llega al suelo")
	verificar(z.rig.P.HumanoidRootPart.get_meta("reserva_sangre", 1.0) < 1.0, "el zombi consume su reserva")
	# Repetir la misma fase de apoyo sobre sangre fresca y después sobre suelo limpio.
	z.position.x = 12.0
	z.velocity = Vector3.FORWARD * 4.0
	z._fase = PI * 0.5 - 0.01
	z._process(0.016)
	var pie: Node3D = z.rig.P.LeftFoot
	var planta := pie.global_position
	planta.y = 0.0
	planta.x += 3.0
	z.position.x += 3.0
	verificar(Pelicula.verter(piso, planta, Vector3.UP, 0.02, null), "el charco de prueba tiene apoyo")
	z._fase = PI * 0.5 - 0.01
	z._process(0.016)
	verificar(z._suelas[1].carga > 0, "el pie del zombi recoge sangre")
	z.position.z -= 2.0
	z._fase = PI * 0.5 - 0.01
	z._process(0.016)
	verificar(get_node_count_in_group(Rastro.GRUPO) > 0, "el zombi deja huella en el apoyo siguiente")
	z.recibir_danio(12.0, "RightUpperArm", Vector3.LEFT)
	verificar(z.rig.P.RightUpperArm.has_node("ChorroSangre"), "un golpe físico directo también sangra")
	var entrada := pecho.global_position + Vector3.BACK * 0.4
	var variantes := {}
	for i in 3:
		z.recibir_disparo(8.0, "UpperTorso", Vector3.FORWARD, entrada)
		var ultimo := pecho.get_node("ChorroSangre") as Efectos.ChorroSangre
		variantes[Vector3(ultimo.torsion, ultimo.apertura, ultimo.presion)] = true
	verificar(variantes.size() == 3, "cada impacto repetido cambia el chorro sobre el mismo zombi")
	var centro := Vector3(-16, 0, 0)
	var capa := Pelicula.new()
	piso.add_child(capa)
	capa._preparar(centro, Vector3.UP, null)
	capa._depositar(centro, 0.01, Vector3(9, -4, 0))
	var derecha := capa._indice(Vector3.RIGHT * Pelicula.PASO)
	var izquierda := capa._indice(Vector3.LEFT * Pelicula.PASO)
	verificar(capa.masa[derecha] > capa.masa[izquierda] and absf(volumen(capa) - 0.01) < 0.000001,
		"el impacto oblicuo alarga la mancha hacia la salida sin crear líquido")
