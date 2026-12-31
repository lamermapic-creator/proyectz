extends CanvasLayer
var activa: Camera3D
var anterior: Environment
var agua: Environment

func _ready():
	layer = -2
	var velo := ColorRect.new()
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vision_sumergida.gdshader")
	velo.material = mat
	add_child(velo)
	hide()
	agua = Environment.new()
	agua.background_mode = Environment.BG_COLOR
	agua.background_color = Color("08211f")
	agua.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	agua.ambient_light_color = Color("597771")
	agua.fog_enabled = true
	agua.fog_light_color = Color("123932")
	agua.fog_density = .56
	agua.fog_sky_affect = 1.

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if is_instance_valid(activa) and (cam != activa or activa.global_position.y >= 0.0):
		activa.environment = anterior
		activa = null
		hide()
	if not is_instance_valid(activa):
		hide()
		if cam and cam.global_position.y < 0.0:
			activa = cam
			anterior = cam.environment
			activa.environment = agua
			show()
