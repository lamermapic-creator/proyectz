extends MultiMeshInstance3D
## Una sola tanda de dibujo por moto. Se conservan los últimos segmentos
## en el mundo, incluso cuando la moto se levanta o gira sobre sí misma.
const MAX_TRAMOS := 160
var _ultimo := Vector3.INF
var _normal := Vector3.UP
var _indice := 0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/vehiculos/huella_frenada.gdshader")
	plano.material = mat
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_colors = true
	lote.mesh = plano
	lote.instance_count = MAX_TRAMOS
	lote.visible_instance_count = 0
	multimesh = lote


func cortar() -> void:
	_ultimo = Vector3.INF


func contacto(punto: Vector3, normal: Vector3, intensidad: float) -> void:
	if normal.y < 0.66 or intensidad <= 0.04:
		cortar()
		return
	if _ultimo.is_finite():
		var delta := punto - _ultimo
		var longitud := delta.length()
		if longitud < 0.18:
			return
		# En un bordillo o al cambiar de plano no unir puntos por el aire.
		if longitud < 3.5 and normal.dot(_normal) > 0.997 and absf(normal.dot(delta)) < 0.025:
			var eje := delta.slide(normal).normalized()
			var ancho := 0.23 + intensidad * 0.1
			var base := Basis(normal.cross(eje) * ancho, normal, eje * (longitud + 0.012))
			var centro := (punto + _ultimo) * 0.5 + normal * 0.009
			multimesh.set_instance_transform(_indice, Transform3D(base, centro))
			multimesh.set_instance_color(_indice, Color(1, 1, 1, intensidad))
			_indice = (_indice + 1) % MAX_TRAMOS
			if multimesh.visible_instance_count < MAX_TRAMOS:
				multimesh.visible_instance_count += 1
	_ultimo = punto
	_normal = normal
