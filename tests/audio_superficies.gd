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
	var ambiente := load("res://sonidos/BarrioExterior.ogg") as AudioStreamOggVorbis
	comprobar(ambiente != null and ambiente.get_length() >= 30.0, "carga el ambiente exterior")
	for tipo in ["Punch", "Kick", "Stomp", "Block", "Blade", "BatHit", "BulletBody", "BulletSurface",
			"Crash", "BikeClunk", "Blunt", "BodyFall", "Flesh", "Sever", "Land"]:
		comprobar_familia(tipo, 2)
	comprobar_familia("Ricochet", 5)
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
	current_scene.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await comprobar_horda()
	print("AUDIO_SUPERFICIES clips=", clips, " fallos=", fallos)
	quit(fallos)


## Ejecutar con --audio-driver Dummy y pantalla para activar AudioStreamPlayer3D.
func comprobar_horda() -> void:
	var sala := Node3D.new()
	root.add_child(sala)
	var cam := Camera3D.new()
	sala.add_child(cam)
	cam.current = true
	var grupo: Array[Zombi] = []
	for i in 12:
		var z := Zombi.new()
		sala.add_child(z)
		z.position = Vector3.FORWARD * (13 - i) * 3.0
		z.set_physics_process(false)
		z.set_process(false)
		grupo.append(z)
	for z in grupo:
		z._vocalizar("ZReposo", -7.0)
	comprobar(get_node_count_in_group(Zombi.GRUPO_VOCES) == 4, "reserva de voces")
	for z in grupo:
		z._vocalizar("ZAlerta", 2.0)
	comprobar(get_node_count_in_group(Zombi.GRUPO_VOCES) == 8, "máximo de voces")
	comprobar(not is_instance_valid(grupo.front()._voz), "cede el zombi más lejano")
	var cercano := grupo.back() as Zombi
	cercano._vocalizar("ZAtaque", -2.0)
	var ataque := cercano._voz
	cercano._vocalizar("ZBusca", -7.0)
	comprobar(cercano._voz == ataque, "la búsqueda respeta el ataque")
	cercano._vocalizar("ZCaida", -3.0)
	comprobar(cercano._voz != ataque, "la caída interrumpe el ataque")
	var limite := Time.get_ticks_msec() + 4000
	while get_node_count_in_group(Zombi.GRUPO_VOCES) > 0 and Time.get_ticks_msec() < limite:
		await process_frame
	comprobar(get_node_count_in_group(Zombi.GRUPO_VOCES) == 0, "liberar voces al terminar")
	sala.queue_free()
	await process_frame
