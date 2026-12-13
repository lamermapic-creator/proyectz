extends SceneTree

const Superficies := preload("res://scripts/armas/audio_superficies.gd")

var fallos := 0
var clips := 0


func _initialize() -> void:
	probar.call_deferred()


func comprobar(ok: bool, descripcion: String) -> void:
	if not ok:
		fallos += 1
		printerr("MAL audio: ", descripcion)


func comprobar_familia(tipo: String, cantidad: int) -> void:
	var variantes := Efectos._grabados(tipo)
	comprobar(variantes.size() == cantidad, tipo + " tiene todas las variantes")
	clips += variantes.size()
	for stream in variantes:
		comprobar(stream is AudioStream and stream.get_length() > 0.09, tipo + " se puede cargar")
	var usados := {}
	var anterior: AudioStream
	for i in cantidad + 1:
		var actual: AudioStream = Efectos._stream(tipo)[0]
		comprobar(actual != anterior, tipo + " evita repetir el clip anterior")
		if i < cantidad:
			usados[actual] = true
		anterior = actual
	comprobar(usados.size() == cantidad, tipo + " usa todas las variantes antes de reiniciar")


func probar() -> void:
	for tipo in Efectos.VOCES:
		comprobar_familia(tipo, 8)
	for tipo in Efectos.MOVIMIENTO:
		comprobar_familia(tipo, 6)
	for material in Superficies.SUPERFICIES:
		comprobar_familia(Superficies.pisada(material, 0.35), 5)
		comprobar_familia(Superficies.pisada(material, 0.85), 5)
		comprobar_familia(Superficies.impacto(material, 1.0, 0.2), 4)
		comprobar_familia(Superficies.impacto(material, 1.2, 1.0), 4)
	change_scene_to_file("res://escenas/pruebas_movimiento.tscn")
	await scene_changed
	var geometria := current_scene.get_node("Geometria")
	var materiales := {"Bloque_20cm": "Plastic", "Mesa_80cm": "Wood", "Barrera_tiro": "Metal", "PanelVidrio": "Glass"}
	for contacto in materiales:
		comprobar(Superficies.material(geometria.get_node(contacto), 0) == materiales[contacto], contacto + " usa su material")
	var moto := get_first_node_in_group(Moto.GRUPO) as Moto
	comprobar(moto != null and Superficies.material(moto, 0) == "Metal", "chasis metálico")
	comprobar(moto != null and Superficies.material(moto, 1) == "Rubber", "neumático de goma")
	print("AUDIO_SUPERFICIES clips=", clips, " fallos=", fallos)
	quit(fallos)
