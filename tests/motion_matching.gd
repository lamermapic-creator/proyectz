extends SceneTree
const MM := preload("res://scripts/jugador/motion_matching.gd")
var fallos := 0


func comprobar(ok: bool, detalle: String) -> void:
	if not ok:
		printerr("MAL ", detalle)
		fallos += 1


func _initialize() -> void:
	var mm := MM.new()
	var t := Time.get_ticks_usec()
	var pruebas := 0
	for clip in MM.clips:
		for eje in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3(-1, 0, -1).normalized()]:
			for i in [0, 9, 24, 33]:
				var j: int = (i + MM.N / 2) % MM.N
				var izq: Vector3 = eje * clip.pie[i].x + Vector3.UP * clip.pie[i].y
				var der: Vector3 = eje * clip.pie[j].x + Vector3.UP * clip.pie[j].y
				var vl: Vector3 = eje * clip.velocidad[i].x + Vector3.UP * clip.velocidad[i].y
				var vr: Vector3 = eje * clip.velocidad[j].x + Vector3.UP * clip.velocidad[j].y
				var contacto := int(i < MM.N * (1.0 - clip.fr)) + 2 * int(j < MM.N * (1.0 - clip.fr))
				var fase := fposmod(0.25 + float(i) / MM.N, 1.0)
				mm.reiniciar()
				mm.buscar(izq, der, vl, vr, eje * clip.rapidez * 0.15, eje * clip.rapidez * 0.4,
					fase, contacto, clip.tipo == "agachado", true)
				comprobar(mm.seleccionado == clip and mm.direccion.dot(eje) > 0.99, "trayectoria " + clip.tipo)
				comprobar(absf(mm.fase - fase) < 0.001, "pose " + clip.tipo)
				pruebas += 1
	var media := (Time.get_ticks_usec() - t) / float(pruebas)
	for desfase in [-0.45, 0.45]:
		mm.ajuste = desfase
		var incremento := mm.avanzar(0.02, 0.016)
		comprobar(incremento > 0.016 and incremento < 0.024, "continuidad")
	# Misma trayectoria y mismo reloj. La pose observada decide qué pie va delante.
	for lado in [-1, 1]:
		var pie: Vector3 = Vector3.FORWARD * lado * 0.93
		mm.buscar(pie, -pie, Vector3.BACK * 5, Vector3.BACK * 5,
			Vector3.FORWARD * 0.765, Vector3.FORWARD * 2.04, 0.0, 3, false, true)
		comprobar(mm.guia_izquierda(0.0, lado * 1.86, 1.0) == (lado > 0), "batida simétrica")
		comprobar(absf(wrapf(mm.fase - (0.25 if lado > 0 else 0.75), -0.5, 0.5)) < 0.13, "apoyo según pose")
	print("MOTION_MATCHING poses=", pruebas, " media_us=", media, " fallos=", fallos)
	quit(fallos)
