extends Node3D

@onready var libre: Camera3D = $Inspeccion
@onready var jugador: CharacterBody3D = $Jugador

var capas: Array[CanvasLayer] = []

func _ready() -> void:
	# Las regiones se cargan al entrar en el árbol, antes del primer paso Jolt.
	if $Terrain3D.data.get_region_count() == 64:
		$Respaldo.free()
	else:
		$Terrain3D.free()
		$Respaldo.show()
	libre.set_as_top_level(true)
	libre.environment = $Ambiente.environment.duplicate()
	libre.environment.fog_density = 0.000065
	libre.environment.fog_height_density = 0.0
	libre.environment.volumetric_fog_enabled = false
	set_process(false)

func _input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode in [KEY_F7,KEY_F8]:
		if libre.current:
			jugador.process_mode = Node.PROCESS_MODE_INHERIT
			jugador.camara.make_current()
			for capa in capas:
				if is_instance_valid(capa):
					capa.show()
			capas.clear()
		else:
			jugador.process_mode = Node.PROCESS_MODE_DISABLED
			for capa in jugador.find_children("*", "CanvasLayer", true, false):
				if capa.visible:
					capas.append(capa)
					capa.hide()
			libre.make_current()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		set_process(libre.current)
		get_viewport().set_input_as_handled()
	elif libre.current and evento is InputEventMouseMotion:
		libre.rotation.y -= evento.relative.x * 0.002
		libre.rotation.x = clampf(libre.rotation.x - evento.relative.y * 0.002, -1.56, 1.56)

func _process(dt: float) -> void:
	var eje := Vector3(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), 0,
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var dir := libre.basis * eje
	dir.y += float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
	libre.position += dir.limit_length() * dt * (360.0 if Input.is_key_pressed(KEY_SHIFT) else 75.0)
