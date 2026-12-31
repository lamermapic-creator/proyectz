extends SceneTree
## Ejecutar tras regenerar el terreno, con el editor cerrado.
func _initialize():
	hornear.call_deferred()

func hornear():
	var t := Terrain3D.new()
	root.add_child(Camera3D.new())
	t.free_editor_textures = false
	t.collision_mode = 0
	root.add_child(t)
	await process_frame
	var alturas := Image.new()
	if alturas.load_exr_from_buffer(FileAccess.get_file_as_bytes("res://texturas/mundo/isla_heightmap.exr")) != OK:
		quit(1)
		return
	var color := Image.new()
	if color.load_png_from_buffer(FileAccess.get_file_as_bytes("res://texturas/mundo/suelo.png")) != OK:
		quit(1)
		return
	if color.get_size() != alturas.get_size() or alturas.get_size() != Vector2i(2048,2048):
		quit(1)
		return
	alturas.convert(Image.FORMAT_RF)
	color.convert(Image.FORMAT_RGBA8)
	var mapas: Array[Image] = [alturas,null,color]
	t.data.import_images(mapas,Vector3(-1024,0,-1024),0.0,1.0)
	print("Regiones ",t.data.get_region_count()," altura ",t.data.get_height(Vector3(-637,0,576)))
	if t.data.get_region_count()!=64 or not is_equal_approx(t.data.get_height(Vector3(-637,0,576)),6.0):
		quit(1)
		return
	t.data.save_directory("res://recursos/terrain_data")
	quit()
