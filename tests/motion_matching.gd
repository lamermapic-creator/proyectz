extends SceneTree
const MM := preload("res://scripts/jugador/motion_matching.gd")
var fallos := 0


func comprobar(ok: bool, detalle: String) -> void:
	if not ok:
		printerr("MAL ", detalle)
		fallos += 1


func probar_enlaces() -> void:
	var enlace := MM.Enlace.new()
	for ruta in MM.Enlace.rutas:
		for lado in [-1.0, 1.0]:
			var meta: Vector3 = ruta.fin * Vector3(lado, 1, 1)
			var origen := ruta.inicio.rotated(Vector3.UP, 0.62)
			meta = meta.rotated(Vector3.UP, 0.62)
			comprobar(enlace.buscar(origen, meta) == ruta.nombre, "recorrido " + ruta.nombre)
			for hz in [30, 60, 120]:
				var dt: float = 1.0 / hz
				enlace.reiniciar()
				var maximo := 0.0
				var anterior := Vector4.ZERO
				for i in hz:
					enlace.actualizar(dt, origen, meta, lado, 1.0)
					var pose := enlace.cuerpo
					maximo = maxf(maximo, pose.length())
					comprobar(pose.is_finite() and enlace.paso.is_finite(), "pose finita")
					comprobar(pose.distance_to(anterior) < 3.7 * dt, "salto en " + ruta.nombre)
					anterior = pose
				comprobar(maximo > 0.02 and enlace.cuerpo.is_zero_approx() and enlace.paso.is_zero_approx(), "recuperar " + ruta.nombre)
	# Interrumpir la carga a mitad de la curva sin que el torso vuelva a cero.
	enlace.reiniciar()
	for i in 10:
		enlace.actualizar(1.0 / 60.0, Vector3.FORWARD * 14.9, Vector3.RIGHT * 14.9, 1.0, 1.0)
	var antes := enlace.cuerpo
	enlace.actualizar(1.0 / 60.0, Vector3.RIGHT * 10.0, Vector3.ZERO, -1.0, 1.0)
	comprobar(antes.distance_to(enlace.cuerpo) < 0.06, "interrupción sin salto")
	# Alternar izquierda y derecha antes de acabar de cargar la pierna.
	for i in 120:
		var meta := Vector3.LEFT if i % 4 < 2 else Vector3.RIGHT
		enlace.actualizar(1.0 / 60.0, Vector3.FORWARD * 14.9, meta * 14.9, 1.0, 1.0)
		comprobar(enlace.cuerpo.x <= 0.24 and absf(enlace.cuerpo.z) <= 0.31, "acumulación al interrumpir")
	print("ENLACES recorridos=", MM.Enlace.rutas.size(), " frecuencias=3 lados=2")


func _initialize() -> void:
	probar_enlaces()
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
	# Cambiar postura entre dos consultas sin cambiar de dirección.
	for agachado in [false, true, false]:
		mm.actualizar(1.0 / 120, Vector3.FORWARD * 3, Vector3.FORWARD * 3, 0.0, agachado,
			Vector3.ZERO, Vector3.ZERO, 0.5, 3, false)
		comprobar((mm.seleccionado.tipo == "agachado") == agachado, "cambio inmediato de postura")
	print("MOTION_MATCHING poses=", pruebas, " media_us=", media, " fallos=", fallos)
	quit(fallos)
