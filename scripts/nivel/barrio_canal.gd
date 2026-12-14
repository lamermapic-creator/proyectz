extends "res://scripts/nivel/mapa_libre.gd"
## Mapa de pruebas libre. Ninguna casa activa una misión ni emite ruido al entrar.
const RONDAS := [
	Vector3(-6, 0, 3), Vector3(9, 0, -12), Vector3(-30, 0, 0),
	Vector3(49, 0, 4), Vector3(-4, 0, -62), Vector3(8, 0, -90),
	Vector3(-52, 0, 108), Vector3(45, 0, 111), Vector3(-82, 0, 53),
	Vector3(84, 0, -65), Vector3(-38, 0, -112), Vector3(30, 0, -107)
]
const EQUIPO_CASAS := ["Revolver", "Subfusil", "Escopeta", "Francotirador"]


func _ready() -> void:
	_zona_obras()
	_agrupar_detalles(self, ["Paso", "Marca", "Reflectante", "Nervio", "Fleje", "Cierre"])
	for i in 4:
		_agrupar_detalles(get_node("Bloque%d" % i), ["Cristal", "Montante"])
	for i in 4:
		var casa := get_node("Casa%d" % i) as Node3D
		var luz := casa.get_node("LuzInterior") as OmniLight3D
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 60.0
		luz.distance_fade_shadow = 38.0
		luz.distance_fade_length = 16.0
	preparar_mapa(RONDAS, [Vector3(7, 0, 80), Vector3(-8, 0, -131)])
	for i in 4:
		var casa := get_node("Casa%d" % i) as Node3D
		dejar_equipo(EQUIPO_CASAS[i], casa.to_global(Vector3(1, 0.30, 5)), casa.rotation.y + 0.45)
	dejar_equipo("Hacha", Vector3(9, 0, 51), 0.65)
	dejar_equipo("Palanca", Vector3(-10, 0, 62), -0.5)


## Un carril despejado en el centro permite circular en ambos sentidos.
func _zona_obras() -> void:
	var hormigon := Color("817f73")
	var chapa := Color("405c64")
	var borde := Color("263a41")
	var aviso := Color("eca641")
	_bloque("Barrera", Vector3(-10, 1.55, 57), Vector3(9, 3.1, 1.4), hormigon)
	_bloque("Pretil", Vector3(-10, 1.8, 39), Vector3(9, 3.6, 1.4), hormigon)
	for z in [57, 39]:
		for x in [-13, -10, -7]:
			_bloque("Reflectante", Vector3(x, 2.45, z + 0.71), Vector3(1.5, 0.5, 0.04), aviso, false)
	_bloque("Contenedor", Vector3(10, 4, 34), Vector3(9, 8, 16), chapa, true, "Metal")
	for i in 10:
		_bloque("Nervio", Vector3(5.48, 4, 27 + i * 1.55), Vector3(0.15, 7.7, 0.24), borde, false)
	for x in [6, 9.9, 14]:
		_bloque("Cierre", Vector3(x, 4, 42.05), Vector3(0.15, 7.9, 0.15), borde, false)
	_bloque("Caja", Vector3(12, 1.4, 47), Vector3(4, 2.8, 4), Color("957352"), true, "Wood")
	for x in [10.6, 13.4]:
		_bloque("Fleje", Vector3(x, 1.4, 47), Vector3(0.19, 2.84, 4.05), borde, false)


var _mallas := {}


func _bloque(id: String, pos: Vector3, tam: Vector3, color: Color, solido := true, material := "Concrete") -> void:
	var pieza := MeshInstance3D.new()
	pieza.name = id
	pieza.position = pos
	if not _mallas.has(id):
		var caja := BoxMesh.new()
		caja.size = tam
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.82
		caja.material = mat
		_mallas[id] = caja
	pieza.mesh = _mallas[id]
	add_child(pieza)
	if solido:
		var cuerpo := StaticBody3D.new()
		cuerpo.set_meta("superficie_audio", material)
		pieza.add_child(cuerpo)
		var col := CollisionShape3D.new()
		var forma := BoxShape3D.new()
		forma.size = tam
		col.shape = forma
		cuerpo.add_child(col)
	else:
		pieza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Agrupar por fachada conserva el descarte por visibilidad de cada edificio.
## Son piezas repetidas de decoración, sin colisiones ni hijos.
func _agrupar_detalles(padre: Node3D, prefijos: Array) -> void:
	var grupos := {}
	for hijo in padre.get_children():
		if not hijo is MeshInstance3D or hijo.get_child_count() != 0:
			continue
		for prefijo in prefijos:
			if String(hijo.name).begins_with(prefijo):
				if not grupos.has(hijo.mesh):
					grupos[hijo.mesh] = []
				grupos[hijo.mesh].append(hijo)
				break
	for malla in grupos:
		var piezas: Array = grupos[malla]
		var lote := MultiMesh.new()
		lote.transform_format = MultiMesh.TRANSFORM_3D
		lote.mesh = malla
		lote.instance_count = piezas.size()
		for i in piezas.size():
			lote.set_instance_transform(i, piezas[i].transform)
			piezas[i].queue_free()
		var detalle := MultiMeshInstance3D.new()
		detalle.multimesh = lote
		detalle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		padre.add_child(detalle)
