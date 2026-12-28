extends MultiMeshInstance3D
## Un solo lote para el polvo suspendido de cada mapa. El shader calcula el
## movimiento a partir de semillas fijas, incluso al teletransportar la cámara.
const CANTIDADES := [0, 240, 540]


func configurar(calidad: int, agua: Node3D) -> void:
	visible = calidad > 0
	if not visible:
		return
	if multimesh == null:
		var material := ShaderMaterial.new()
		material.shader = preload("res://scripts/nivel/motas_aire.gdshader")
		var plano := QuadMesh.new()
		plano.material = material
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		extra_cull_margin = 1500.0
		var lote := MultiMesh.new()
		lote.transform_format = MultiMesh.TRANSFORM_3D
		lote.use_custom_data = true
		lote.mesh = plano
		lote.instance_count = CANTIDADES.back()
		var rng := RandomNumberGenerator.new()
		rng.seed = 1559
		for i in lote.instance_count:
			var origen := Vector3(rng.randf(), rng.randf(), rng.randf()) * 28.0
			lote.set_instance_transform(i, Transform3D(Basis.IDENTITY, origen))
			lote.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 1))
		multimesh = lote
	# El jugador aplica la calidad una vez antes de que exista el canal.
	if agua:
		var mapa := multimesh.mesh.material as ShaderMaterial
		mapa.set_shader_parameter("centro_agua", agua.global_position)
		mapa.set_shader_parameter("radio_agua", Vector2(agua.ancho_agua, agua.largo_agua) * 0.5)
	multimesh.visible_instance_count = CANTIDADES[calidad]
