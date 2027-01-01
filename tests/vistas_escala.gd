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
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var ruta := "user://escala-"+nombre+".png"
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
	if "--calles" in OS.get_cmdline_user_args():
		await foto("calle",Vector3(469,12,83),Vector3(457,16,52),64)
		await foto("barrio",Vector3(-634,14,431),Vector3(-638,9,392),57)
		quit(int(errores>0))
		return
	if "--extras" in OS.get_cmdline_user_args():
		await foto("refugio",Vector3(-141,188,-604),Vector3(-150,184,-627),47)
		await foto("muelle",Vector3(496,9,564),Vector3(490,8,551),54)
		await foto("curva",Vector3(-117,146,-393),Vector3(-133,104,-434),63)
		await foto("litoral",Vector3(973,27,-367),Vector3(919,9,-325),50)
		quit(int(errores>0))
		return
	await foto("prologo",Vector3(-611,11.8,634),Vector3(-608.2,9.8,617),49,Vector3(-605.2,6.12,617.6),Vector3(-612,6,621.6))
	if "--casa" in OS.get_cmdline_user_args():
		quit(int(errores>0))
		return
	await foto("taller",Vector3(-557,13,45),Vector3(-564,12,18),43,Vector3(-561,6.55,19.3),Vector3(-572.5,6,24.5))
	if "--porche" in OS.get_cmdline_user_args():
		await foto("litoral",Vector3(973,27,-367),Vector3(919,9,-325),50)
		await foto("costa",Vector3(949,46,-264),Vector3(835,6,-345),49)
		quit(int(errores>0))
		return
	await foto("centro",Vector3(512,12,39),Vector3(504,11.7,21),47,Vector3(508.8,6,22.5),Vector3(499,6,24))
	await foto("carga",Vector3(501,14,570),Vector3(491,9,542),48)
	await foto("casa",Vector3(669,16,39),Vector3(657,12,15),45)
	await foto("montana",Vector3(82,226,-366),Vector3(-110,117,-495),57)
	await foto("costa",Vector3(949,46,-264),Vector3(835,6,-345),49)
	await foto("calle",Vector3(469,12,83),Vector3(457,16,52),64)
	await foto("barrio",Vector3(-634,14,431),Vector3(-638,9,392),57)
	quit(int(errores>0))
