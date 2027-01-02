extends SceneTree
## Ejecutar con Forward+ y --fixed-fps 60. La cámara libre encuadra el juego sin interfaz.
var c: Camera3D
var j: Jugador
var moto: Moto
var errores := 0

func _initialize():
	inicio.call_deferred()

func foto(nombre: String, origen: Vector3, destino: Vector3, fov: float, pie := Vector3.ZERO, aparcar := Vector3.ZERO):
	c.position = origen
	c.look_at(destino)
	c.fov = fov
	if pie != Vector3.ZERO:
		j.teletransportar(pie,-.32)
		j.position.y -= .1
		moto.global_position = aparcar
		moto.rumbo = 1.32
		moto.rotation.y = moto.rumbo
		moto.reset_physics_interpolation()
	for k in 16:
		current_scene.get_node("VegetacionMundo")._process(0.)
	current_scene.get_node("Distrito").actualizar(origen,500)
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var ruta := "user://densidad-"+nombre+".png"
	if root.get_texture().get_image().save_png(ruta)!=OK:
		errores += 1
	print(ProjectSettings.globalize_path(ruta))

func inicio():
	var m: Node3D = load("res://escenas/mundo/isla_principal.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	j = m.get_node("Jugador")
	moto = get_first_node_in_group(Moto.GRUPO)
	for i in 6:
		await physics_frame
	var e := InputEventKey.new()
	e.keycode = KEY_F7
	e.pressed = true
	m._input(e)
	c = m.get_node("Inspeccion")
	c.near = .3
	c.environment = m.get_node("Ambiente").environment
	var distrito := m.get_node("Distrito")
	var vistas := {}
	for ed in distrito.edificios:
		var id: String = ed.tipo
		if ed.tema=="saqueado" and not id.begins_with("Casa") and ed.medidas.w>=18 and ed.medidas.plantas==1:
			id = "saqueada"
		if id not in ["Prologo","TallerElena","clinica","saqueada"] or vistas.has(id):
			continue
		vistas[id] = true
		var a: Vector3 = ed.base
		var ancho: float = ed.medidas.w*.5
		var fondo: float = ed.medidas.d*.5
		var ojo := Vector3(0,5.099,0)
		if id=="Prologo":
			j.teletransportar(Vector3(-604,6.14,618),0)
		var cam := Vector3(.63,0,fondo-1.5)
		var destino := Vector3(-ancho*.68,3.,fondo*.22)
		if id=="Prologo":
			cam = Vector3(-4.5,0,2.7)
			destino = Vector3(6.3,3.32,4.7)
		elif id=="TallerElena":
			cam = Vector3(1.8,0,fondo-1.54)
			destino = Vector3(-ancho*.58,3.45,1.65)
		elif id=="clinica":
			cam = Vector3(1.4,0,-fondo+2)
			destino = Vector3(-ancho*.72,3.,-3.)
		elif id=="saqueada":
			cam = Vector3(1.,0,-fondo+1.9)
			destino = Vector3(-ancho*.63,2.83,-fondo*.32)
		await foto(id,a+ojo+cam,a+destino,68.)
		if "--refugio" in OS.get_cmdline_user_args():
			quit(errores)
			return
	await foto("casas",Vector3(-661,13,577),Vector3(-667,10.6,552),58)
	await foto("naves",Vector3(-693,42,39),Vector3(-707,17,-23),55)
	await foto("centro",Vector3(462,12,43),Vector3(469,15,8),68)
	await foto("barrio",Vector3(-628,13,588),Vector3(-663,11,559),59)
	await foto("carros",Vector3(-699,14,57),Vector3(-707,8,32),49,Vector3(-713,6.12,37),Vector3(-706,6,38))
	quit(int(errores>0 or vistas.size()!=4))
