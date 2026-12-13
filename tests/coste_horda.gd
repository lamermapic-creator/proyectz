extends SceneTree
## godot --headless --fixed-fps 60 -s tests/coste_horda.gd
## Tiempo de simulación por cuadro. No mide renderizado ni espera a la pantalla.
func _initialize() -> void:
	_medir.call_deferred()


func _medir() -> void:
	var nivel := (load("res://escenas/pruebas_movimiento.tscn") as PackedScene).instantiate()
	nivel.set_meta("sin_zombis", true)
	root.add_child(nivel)
	current_scene = nivel
	var jugador := nivel.get_node("Jugador") as Jugador
	var director := nivel.get_node("Zombis") as DirectorZombis
	jugador.teletransportar(Vector3(-100, 0, 130), 0)
	jugador.invencible = true
	seed(720)
	# Tres filas en campo abierto con los mismos modelos y rutas.
	for i in 45:
		var pies := Vector3(-100 + (i % 15 - 7) * 6, 0, 110 - floori(i / 15.0) * 42)
		var z := director.crear_zombi(pies, 180.0)
		z._rng.seed = 720 + i
		z._var = TAU * i / 45.0
		z._gemido_t = 30
		z._vista_t = (i % 6) / 60.0
		z._pausa_hasta = 0.5
	for i in 120:
		await process_frame
	var tiempos := PackedFloat64Array()
	var previo := Time.get_ticks_usec()
	for i in 480:
		await process_frame
		var ahora := Time.get_ticks_usec()
		tiempos.append((ahora - previo) / 1000.0)
		previo = ahora
	tiempos.sort()
	print("HORDA zombis=%d cuadros=%d p50=%.3f ms p95=%.3f ms p99=%.3f ms" % [
		director.zombis().size(), tiempos.size(), tiempos[239], tiempos[455], tiempos[475]])
	quit(0 if director.zombis().size() == 45 else 1)
