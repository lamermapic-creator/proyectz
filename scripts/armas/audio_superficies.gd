extends RefCounted
## Material acústico compartido por huellas e impactos.
const SUPERFICIES := ["Concrete", "Asphalt", "Brick", "Tile", "Wood", "Dirt", "Metal", "Plastic", "Glass", "Rubber"]
const ACABADOS := {0: "Concrete", 1: "Brick", 2: "Tile", 3: "Wood", 4: "Asphalt", 5: "Concrete", 6: "Brick"}
const PASOS_ANTERIORES := {"FootGrass": "Dirt", "FootMetal": "Metal", "FootWood": "Wood"}


static func material(contacto: Object, forma := -1) -> String:
	var cuerpo := contacto as Node3D
	if cuerpo == null:
		return "Concrete"
	if forma >= 0 and cuerpo is CollisionObject3D:
		var id := (cuerpo as CollisionObject3D).shape_find_owner(forma)
		var soporte := (cuerpo as CollisionObject3D).shape_owner_get_owner(id) if id >= 0 else null
		if soporte != null and soporte.has_meta("superficie_audio"):
			return _etiqueta(soporte)
	if cuerpo.has_meta("superficie_audio") or cuerpo.has_meta("audio_paso"):
		return _etiqueta(cuerpo)
	var visual := cuerpo.get_parent() as MeshInstance3D
	if visual == null:
		for hijo in cuerpo.get_children():
			if hijo is MeshInstance3D:
				visual = hijo
				break
	if visual == null or visual.mesh == null:
		return "Concrete"
	var acabado := visual.get_active_material(0)
	if acabado is ShaderMaterial:
		var indice = acabado.get_shader_parameter("acabado")
		return ACABADOS.get(indice, "Concrete")
	if acabado is BaseMaterial3D:
		if acabado.metallic > 0.48:
			return "Metal"
		if acabado.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and acabado.albedo_color.a < 0.65:
			return "Glass"
	return "Concrete"


static func _etiqueta(nodo: Object) -> String:
	var nombre := str(nodo.get_meta("superficie_audio", ""))
	if nombre in SUPERFICIES:
		return nombre
	return PASOS_ANTERIORES.get(nodo.get_meta("audio_paso", ""), "Concrete")


static func pisada(superficie: String, esfuerzo: float) -> String:
	return "Paso" + superficie + ("Firme" if esfuerzo >= 0.55 else "Suave")


static func impacto(superficie: String, energia: float, incidencia: float) -> String:
	return "Bala" + superficie + ("Fuerte" if energia * lerpf(0.45, 1.0, clampf(incidencia, 0.0, 1.0)) >= 0.75 else "Leve")
