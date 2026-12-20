class_name MedidorRuido
extends Node
## Estado de sigilo que lee el HUD. El alcance se mide en studs.
const ESCALA := 40.0
var _nivel := 0.0
var visto := 0.0


func _ready() -> void:
	add_to_group(Ruido.GRUPO)


func oir(ev: Ruido.Evento) -> void:
	if ev.fuente == get_parent():
		_nivel = maxf(_nivel, ev.radio)


func ruido() -> float:
	return clampf(_nivel / ESCALA, 0.0, 1.0)


func _process(dt: float) -> void:
	_nivel = maxf(0.0, _nivel - dt * maxf(12.0, _nivel * 1.5))
	var sospecha := 0.0
	for z in get_tree().get_nodes_in_group("zombis"):
		if z.vivo():
			sospecha = maxf(sospecha, float(z.sospecha))
	visto = clampf(sospecha, 0.0, 1.0)
