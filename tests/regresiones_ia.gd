extends SceneTree
## Godot 4.7.2 --headless --fixed-fps 60 -s res://tests/regresiones_ia.gd

var nivel: Node3D
var j: Jugador
var dz: DirectorZombis
var fallos := 0
var pruebas := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, caso: String) -> void:
	pruebas += 1
	if not ok:
		fallos += 1
	print("OK " if ok else "MAL ", caso)


func esperar(n: int) -> void:
	for i in n:
		await process_frame


func preparar() -> void:
	if is_instance_valid(nivel):
		nivel.queue_free()
		await esperar(3)
	Zombi.sordos = false
	Zombi.ciegos = false
	nivel = load("res://escenas/pruebas_movimiento.tscn").instantiate()
	nivel.set_meta("sin_zombis", true)
	root.add_child(nivel)
	current_scene = nivel
	await esperar(36)
	j = nivel.get_node("Jugador")
	dz = nivel.get_node("Zombis")
	j.invencible = true
	j.teletransportar(Vector3(-100, 0, 130), 0)
	await esperar(18)


func grupo(n: int, x: float, paso: float) -> Array[Zombi]:
	var lista: Array[Zombi] = []
	for i in n:
		var z := dz.crear_zombi(Vector3(x, 0, 130 + (i - (n - 1) * 0.5) * paso), 90, false)
		z.oido = 1.0
		lista.append(z)
	return lista


func probar() -> void:
	await solo_oido()
	await separados()
	await perdida_simultanea()
	await estimulos()
	await reservas()
	await herida()
	await luz()
	print("REGRESIONES_IA comprobaciones=%d fallos=%d" % [pruebas, fallos])
	quit(1 if fallos else 0)


func solo_oido() -> void:
	await preparar()
	Zombi.ciegos = true
	var lista := grupo(5, -115, 5.0)
	await esperar(8)
	var foco := j.global_position
	Ruido.emitir(j, foco, 32, Ruido.PASO, j)
	comprobar(lista.all(func(z): return z.pista != null and z.pista.del_jugador), "cinco oyen los pasos")
	# Alcanzan la pista acústica sin haber adquirido visión.
	for z in lista:
		z._cambiar(Zombi.Estado.BUSCAR)
	await esperar(2)
	comprobar(lista.all(func(z): return not z.rol_vigia and z.pista.pos.distance_to(foco) < 2), "el oído solo no crea vigías")


func separados() -> void:
	await preparar()
	var lista := grupo(6, -121, 5.0)
	await esperar(6)
	var foco := j.global_position
	Ruido.emitir(j, foco, 32, Ruido.PASO, j)
	j.teletransportar(Vector3(-100, 0, 0), 0)
	await esperar(9)
	var testigo := dz.crear_zombi(Vector3(-114, 0, 0), -90, false)
	for i in 240:
		if testigo._visto:
			break
		await process_frame
	comprobar(testigo._visto, "el testigo lejano confirma al jugador")
	j.teletransportar(Vector3(100, 0, 0), 0)
	await esperar(39)
	comprobar(not testigo._visto and lista.all(func(z): return z._jauria_gen == 0), "pierde la vista sin avisar al grupo remoto")
	comprobar(lista.all(func(z): return not z.rol_vigia and z.pista != null and z.pista.pos.distance_to(foco) < 2), "sin aviso no se comparte el destino")


func perdida_simultanea() -> void:
	await preparar()
	var lista := grupo(4, -116, 5.0)
	await esperar(9)
	# Los cuatro confirman la misma observación. Al perderla en un solo paso,
	# los avisos posteriores sustituyen la pista del primer testigo.
	for z in lista:
		z._visto = true
		z._ultima_vista_pos = j.global_position
		z._ultima_vista_t = z.reloj
		z._percibir(j.global_position, 1.0, true)
	for z in lista:
		z._emitir_vista_jauria(true)
		z._perder_vista()
	j.teletransportar(Vector3(80, 0, 0), 0)
	await esperar(6)
	var vigias := lista.filter(func(z): return z.rol_vigia)
	comprobar(vigias.size() == 1, "una pérdida simultánea mantiene un vigía local")


func estimulos() -> void:
	await preparar()
	Zombi.ciegos = true
	var lista := grupo(5, -122, 5.0)
	await esperar(10)
	Ruido.emitir(j, j.global_position + Vector3(-27, -2, 0), 34, Ruido.DISTRACCION)
	Ruido.emitir(j, j.global_position, 140, Ruido.DISPARO, j)
	comprobar(lista.all(func(z): return z.pista.del_jugador), "el disparo sustituye al señuelo")
	await esperar(3)
	comprobar(lista.all(func(z): return z.pista.del_jugador and z.estado == Zombi.Estado.PERSEGUIR), "la coordinación diferida respeta el disparo posterior")


func reservas() -> void:
	await preparar()
	var lista := grupo(12, -122, 2.0)
	await esperar(12)
	var puntos: Array[Vector3] = []
	var repetidos := 0
	for z in lista:
		z.pista = Zombi.Pista.new(j.global_position, z.reloj, 0.4, true)
		z._busqueda_dir = Vector3.RIGHT
		z._cambiar(Zombi.Estado.BUSCAR)
		for p in z._busqueda:
			if p in puntos:
				repetidos += 1
			puntos.append(p)
	var total := dz.puntos_reclamados().size()
	comprobar(total > 0 and total == puntos.size() and repetidos == 0,
		"reservas %d, destinos %d, repetidos %d" % [total, puntos.size(), repetidos])
	for z in lista:
		z._cambiar(Zombi.Estado.DEAMBULAR)
	comprobar(dz.puntos_reclamados().is_empty(), "se liberan las reservas")


func herida() -> void:
	await preparar()
	var z := dz.crear_zombi(Vector3(-120, 0, 130), -90, false)
	for i in 240:
		if z._visto:
			break
		await process_frame
	var ultima := z._ultima_vista_pos
	var muro := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(1, 12, 45)
	cs.shape = caja
	muro.add_child(cs)
	nivel.add_child(muro)
	muro.global_position = Vector3(-106, 5, 130)
	j.teletransportar(Vector3(-100, 0, 141), 0)
	await esperar(7)
	comprobar(z._visto and z._cuanto_ve() == 0.0, "visión en gracia con pared opaca")
	z.recibir_danio(1, "UpperTorso", Vector3.LEFT * 5)
	comprobar(z.pista.pos.distance_to(ultima) < 1 and z.pista.pos.distance_to(j.global_position) > 8, "un golpe no revela la posición oculta")


func luz() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	await esperar(20)
	var c := current_scene.get_node("CicloDiaNoche") as CicloDiaNoche
	c.pausar_ciclo()
	c.poner_indice_fase(6)
	c.poner_hora(17.85)
	comprobar(c._luna_luz.light_energy == 0 and c.energia_luz() > 0.08, "sol activo y luna apagada")
	comprobar(ExposicionLuz.direccion_astro(c) != c.direccion_luna(), "la luna apagada no proyecta sombra")
	c.poner_hora(22.5)
	c.poner_indice_fase(0)
	comprobar(ExposicionLuz.direccion_astro(c).is_equal_approx(c.direccion_luna()), "la luna llena activa conserva su sombra")
