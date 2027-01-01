extends SceneTree
## Revisión visual de la isla. Requiere Forward+ y una pantalla activa.
const DESTINO := "user://capturas_isla/"
var camara: Camera3D
var errores := 0

func _initialize():
	inicio.call_deferred()

func foto(nombre: String, origen: Vector3, destino: Vector3, fov: float):
	camara.position = origen
	camara.look_at(destino)
	camara.fov = fov
	# Cargar los subsectores de hierba después de cambiar de ubicación.
	for j in 9:
		current_scene.get_node("VegetacionMundo")._process(0.)
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var ruta := DESTINO + "isla-revision-" + nombre + ".png"
	var imagen := root.get_texture().get_image()
	if not imagen or imagen.save_png(ruta) != OK:
		push_error("No se pudo guardar " + ruta)
		errores += 1

func inicio():
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("Estas capturas requieren una ventana con Forward+.")
		quit(1)
		return
	var carpeta := ProjectSettings.globalize_path(DESTINO)
	if DirAccess.make_dir_recursive_absolute(carpeta) != OK:
		push_error("No se pudo crear " + carpeta)
		quit(1)
		return
	var isla: Node3D = load("res://escenas/mundo/isla_principal.tscn").instantiate()
	root.add_child(isla)
	current_scene = isla
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_F7
	tecla.pressed = true
	isla._input(tecla)
	camara = isla.get_node("Inspeccion")
	camara.near = .65
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://recursos/terrain_data/isla_meta.json"))
	var t = meta.torres[1]
	var p := Vector3(t[0],t[1],t[2])
	await foto("patio",Vector3(-865,100,123),Vector3(-739,6,36),55)
	await foto("torre",p+Vector3(59,51,75),p+Vector3.UP*40,56)
	await foto("suelo",Vector3(-546,55,483),Vector3(-627,5,410),56)
	await foto("cantera",Vector3(-375,322,-252),Vector3(-371,0,-323),56)
	await foto("portal",Vector3(-442,16,-162),Vector3(-400,11,-178),44)
	await foto("centro",Vector3(287,248,427),Vector3(507,27,141),57)
	await foto("calle",Vector3(471,10.4,78),Vector3(466,11,58),68)
	print("Capturas en ",carpeta,". Errores ",errores)
	quit(int(errores>0))
