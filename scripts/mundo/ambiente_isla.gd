extends Node
## Viento continuo, agua ganando presencia en la ribera y maquinaria localizada.
var viento := AudioStreamPlayer.new()
var agua := AudioStreamPlayer.new()
var reloj := 0.

func _ready():
	viento.stream = preload("res://sonidos/mundo/viento.ogg")
	agua.stream = preload("res://sonidos/mundo/oleaje.ogg")
	for voz in [viento,agua]:
		voz.volume_db = -60.
		add_child(voz)
		voz.play()
	for p in [Vector3(-402,11,-188),Vector3(-764,9,43),Vector3(-564,11,6)]:
		var motor := AudioStreamPlayer3D.new()
		motor.stream = preload("res://sonidos/mundo/bombeo.ogg")
		motor.volume_db = -16.
		motor.unit_size = 14.
		motor.max_distance = 105.
		motor.position = p
		add_child(motor)
		motor.play(fposmod(p.x,27.))

func _process(delta: float):
	reloj -= delta
	if reloj>0.:
		return
	reloj = .12
	var cam := get_viewport().get_camera_3d()
	var terreno := get_node_or_null("../Terrain3D") as Terrain3D
	if not cam or not terreno:
		return
	var p := cam.global_position
	var nivel := terreno.data.get_height(p)
	var costa := 0.
	if is_finite(nivel):
		costa = (1.-smoothstep(0.,6.,nivel))*(1.-smoothstep(8.,35.,p.y))
	if p.y<0.:
		costa = .08
	viento.volume_db = lerpf(viento.volume_db,-36. if p.y<0. else -18.,.16)
	agua.volume_db = lerpf(agua.volume_db,linear_to_db(.001+.16*costa),.18)
