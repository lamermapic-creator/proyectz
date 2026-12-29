extends SceneTree
## Una gota física aporta masa. Las partículas visuales no añaden más sangre.
const Agua := preload("res://scripts/nivel/agua_canal.gd")
const Gotas := preload("res://scripts/nivel/gotas_canal.gd")
const FX := preload("res://scripts/fisica/particulas_liquidas.gd")
var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	probar.call_deferred()


func verificar(ok: bool, que: String) -> void:
	comprobaciones += 1
	if not ok:
		print("MAL ", que)
		fallos += 1


func probar() -> void:
	seed(32)
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var cam := Camera3D.new()
	mundo.add_child(cam)
	cam.position = Vector3(0, 3, 7)
	cam.make_current()
	var agua := Agua.new()
	agua.amplitud_agua = 0.0
	agua.ancho_agua = 18.0
	agua.largo_agua = 32.0
	mundo.add_child(agua)
	if agua._gotas == null:
		# En headless el mapa omite la capa de dibujo.
		agua._gotas = Gotas.new()
		agua.add_child(agua._gotas)
	var anterior := Opciones.calidad
	var punto := Vector3.ZERO
	var pos := Vector3.UP * 1.1
	Efectos._crear_gota(mundo, pos, Vector3.DOWN * 8, 0.16, agua)
	await create_timer(0.23).timeout
	verificar(agua._tintes.size() == 1 and Efectos.GotaSangre.activas == 0, "disolución al tocar")
	verificar(get_node_count_in_group(FX.GRUPO_AGUA) == 1, "rocío de retorno")
	await create_timer(0.65).timeout
	var masa := pow(0.16, 3) * 13.0
	verificar(agua._masas_tinte.size() == 1 and is_equal_approx(agua._masas_tinte[0], masa), "masa sin duplicar")
	Efectos.blood_at(mundo, Vector3(2, -0.5, 0), Vector3.UP)
	verificar(get_node_count_in_group(FX.GRUPO_AGUA) == 0 and get_node_count_in_group(FX.GRUPO) == 0, "sin aerosol bajo el agua")
	agua.disolver_sangre(punto, 1.6)
	agua.impacto_agua(punto, Vector3(2, -13, 1), 1.0, 0.65)
	var menor := 1.0
	var mayor := 0.0
	for gota in agua._gotas._gotas:
		menor = minf(menor, gota.tinte)
		mayor = maxf(mayor, gota.tinte)
	verificar(mayor > 0.45 and mayor - menor > 0.15, "el pigmento varía dentro de la salpicadura")
	verificar(agua.concentracion_en(Vector3.RIGHT * 5) < 0.001, "el agua limpia no se tiñe")
	agua._gotas.dibujar()
	verificar(agua._gotas.multimesh.visible_instance_count > 0, "lote de gotas físicas")
	agua._mezcla_sumergida = 1.0
	var rocio := get_first_node_in_group(FX.GRUPO_AGUA) as ParticulasLiquidas
	if rocio != null:
		rocio._process(0.01)
	verificar(rocio != null and not rocio.visible, "ocultar el rocío al sumergirse")
	agua._mezcla_sumergida = 0.0
	for calidad in 3:
		Opciones.calidad = calidad
		Efectos._abanico(mundo, pos, Vector3.UP, 1.0, 1.0, 1.0)
		FX.salpicar(agua, punto, Vector3.DOWN * 10, 1, 0.4, 0)
		var sangre := get_nodes_in_group(FX.GRUPO).back() as ParticulasLiquidas
		var agua_fina := get_nodes_in_group(FX.GRUPO_AGUA).back() as ParticulasLiquidas
		verificar(sangre.multimesh.instance_count == FX.NIVELES_SANGRE[calidad], "calidad de sangre %d" % calidad)
		verificar(agua_fina.multimesh.instance_count == FX.NIVELES_AGUA[calidad], "calidad de agua %d" % calidad)
	for i in 30:
		FX.salpicar(agua, punto, Vector3.RIGHT, 1.0, 0.3, 0.0)
		Efectos._abanico(mundo, pos, Vector3.UP, 1.0, 1.0, 1.0)
	verificar(get_node_count_in_group(FX.GRUPO) == FX.MAXIMOS and get_node_count_in_group(FX.GRUPO_AGUA) == FX.MAX_AGUA, "límites independientes")
	var lote := (get_first_node_in_group(FX.GRUPO_AGUA) as ParticulasLiquidas).multimesh
	for nube in get_nodes_in_group(FX.GRUPO_AGUA):
		verificar(nube.multimesh == lote and nube.visible and nube.edad == 0, "reiniciar lote y compartir malla")
	await create_timer(0.8).timeout
	verificar(get_node_count_in_group(FX.GRUPO) == 0 and get_node_count_in_group(FX.GRUPO_AGUA) == 0, "fin de ráfaga")
	cam.position = Vector3.BACK * 90
	FX.salpicar(agua, punto, Vector3.UP, 1.0, 0.3, 0.0)
	Efectos._abanico(mundo, pos, Vector3.UP, 1.0, 1.0, 1.0)
	verificar(get_node_count_in_group(FX.GRUPO) == 0 and get_node_count_in_group(FX.GRUPO_AGUA) == 0, "descartar a distancia")
	Opciones.calidad = anterior
	print("PARTICULAS_LIQUIDAS comprobaciones=", comprobaciones, " fallos=", fallos)
	quit(int(fallos != 0))
