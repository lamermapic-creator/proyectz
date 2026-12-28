extends SceneTree
## Desde la raíz del juego, godot --headless -s herramientas/hornear_canal.gd

func _initialize() -> void:
	hornear.call_deferred()


func hornear() -> void:
	var barrio := preload("res://escenas/barrio_canal.tscn").instantiate()
	barrio.generar_rutas = true
	root.add_child(barrio)
	var director := DirectorZombis.new()
	barrio.add_child(director)
	director.preparar(barrio)
	var nav := director.region.navigation_mesh
	if nav.get_polygon_count() == 0:
		printerr("La navegación del Canal está vacía")
		quit(1)
		return
	nav.set_meta("firma", barrio.firma_geometria)
	# Publicar el archivo completo de una vez. Así una partida en el editor
	# puede seguir abriendo el recurso anterior mientras se escribe el nuevo.
	var carpeta := ProjectSettings.globalize_path(barrio.RUTAS.get_base_dir())
	var temporal := carpeta.path_join(".horneando_%d.res" % OS.get_process_id())
	var error := ResourceSaver.save(nav, temporal, ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		error = DirAccess.rename_absolute(temporal, ProjectSettings.globalize_path(barrio.RUTAS))
	if error != OK and FileAccess.file_exists(temporal):
		DirAccess.remove_absolute(temporal)
	print("CANAL polígonos=", nav.get_polygon_count(), " horneado_ms=", director.tiempo_horneado_ms, " error=", error)
	quit(int(error != OK))
