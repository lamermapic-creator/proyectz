class_name MedidorRuido
extends Node
## Estado de sigilo que lee el HUD. El alcance se mide en studs.
## Marcas sobre la cabeza: «?» si sospecha, «!» si te ha visto. Perseguir solo por ruido no pone «!».
## Las marcas viven en su propia capa; el panel compacto sigue leyendo ruido() y visto.
## No cambian la detección.

const ESCALA := 40.0
const C = preload("res://scripts/config/zconfig.gd")
const VisualHUD := preload("res://scripts/ui/hud_visual.gd")

var _nivel := 0.0
var visto := 0.0
var _capa: CanvasLayer
var _marcas: Control
var _marcas_por_zombi := {}


func _ready() -> void:
	add_to_group(Ruido.GRUPO)
	_capa = CanvasLayer.new()
	_capa.layer = 5
	_capa.name = "MarcasSigilo"
	add_child(_capa)
	_marcas = Control.new()
	_marcas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marcas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_marcas)


func oir(ev: Ruido.Evento) -> void:
	if ev.fuente == get_parent():
		_nivel = maxf(_nivel, ev.radio)


func ruido() -> float:
	return clampf(_nivel / ESCALA, 0.0, 1.0)


## «!» solo si te ha visto: sospecha llena, o sigue persiguiendo/atacando por esa vista.
## PERSEGUIR o ATACAR por ruido, con sospecha baja, no cuenta.
func _te_ha_visto(z: Zombi) -> bool:
	if z.sospecha >= 1.0 or z._visto:
		return true
	if z.estado != Zombi.Estado.PERSEGUIR and z.estado != Zombi.Estado.ATACAR:
		return false
	return z.reloj - z._ultima_vista_t <= float(C.ZOMBI.PerseguirMemoria)


func texto_marca(z: Zombi) -> String:
	if z == null or not is_instance_valid(z) or not z.vivo():
		return ""
	if _te_ha_visto(z):
		return "!"
	if z.sospecha >= float(C.ZOMBI.VistaSospecha):
		return "?"
	return ""


func marca_visible(z: Zombi) -> bool:
	if z == null or not _marcas_por_zombi.has(z.get_instance_id()):
		return false
	var marca: Label = _marcas_por_zombi[z.get_instance_id()]
	return marca != null and is_instance_valid(marca) and marca.visible


func _cabeza(z: Zombi) -> Vector3:
	if z.rig != null and z.rig.P.has("Head"):
		return (z.rig.P.Head as Node3D).global_position + Vector3(0, 0.55, 0)
	return z.global_position + Vector3(0, 2.7, 0)


func _tapado(cam: Camera3D, punto: Vector3) -> bool:
	if cam == null or not cam.is_inside_tree() or cam.get_world_3d() == null:
		return true
	var desde := cam.global_position
	var hacia := punto - desde
	var dist := hacia.length()
	if dist < 0.05:
		return true
	var consulta := PhysicsRayQueryParameters3D.create(desde, punto, 1)
	var golpe := cam.get_world_3d().direct_space_state.intersect_ray(consulta)
	if golpe.is_empty():
		return false
	return desde.distance_to(golpe.position) < dist - 0.35


func _actualizar_marcas() -> void:
	var jugador := get_parent() as Jugador
	var vivos := {}
	if jugador == null or jugador.camara == null or not jugador.camara.is_inside_tree() or jugador.health <= 0.0:
		for id in _marcas_por_zombi:
			(_marcas_por_zombi[id] as Label).visible = false
		return
	var cam := jugador.camara
	var tam := _marcas.size
	if tam.x < 8.0 or tam.y < 8.0:
		tam = get_viewport().get_visible_rect().size
	for z in get_tree().get_nodes_in_group("zombis"):
		var zombi := z as Zombi
		if zombi == null:
			continue
		var id := zombi.get_instance_id()
		vivos[id] = true
		var marca: Label = _marcas_por_zombi.get(id)
		if marca == null or not is_instance_valid(marca):
			marca = Label.new()
			marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
			marca.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			marca.add_theme_font_override("font", VisualHUD.CONDENSADA)
			marca.add_theme_font_size_override("font_size", 18)
			marca.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			marca.add_theme_constant_override("outline_size", 6)
			marca.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
			marca.add_theme_constant_override("shadow_offset_x", 1)
			marca.add_theme_constant_override("shadow_offset_y", 1)
			_marcas.add_child(marca)
			_marcas_por_zombi[id] = marca
		var texto := texto_marca(zombi)
		if texto.is_empty():
			marca.visible = false
			continue
		var cabeza := _cabeza(zombi)
		if cam.is_position_behind(cabeza) or _tapado(cam, cabeza):
			marca.visible = false
			continue
		var p := cam.unproject_position(cabeza)
		if p.x < 8.0 or p.y < 8.0 or p.x > tam.x - 8.0 or p.y > tam.y - 8.0:
			marca.visible = false
			continue
		marca.text = texto
		marca.add_theme_color_override("font_color", VisualHUD.ALERTA if texto == "!" else VisualHUD.OCRE)
		marca.reset_size()
		marca.position = p - Vector2(marca.size.x * 0.5, marca.size.y + 2.0)
		marca.visible = true
	var sobran: Array = []
	for id in _marcas_por_zombi:
		if not vivos.has(id):
			sobran.append(id)
	for id in sobran:
		var vieja: Label = _marcas_por_zombi[id]
		if vieja != null and is_instance_valid(vieja):
			vieja.queue_free()
		_marcas_por_zombi.erase(id)


func _process(dt: float) -> void:
	_nivel = maxf(0.0, _nivel - dt * maxf(12.0, _nivel * 1.5))
	var sospecha := 0.0
	for z in get_tree().get_nodes_in_group("zombis"):
		if z.vivo():
			sospecha = maxf(sospecha, float(z.sospecha))
	visto = clampf(sospecha, 0.0, 1.0)
	_actualizar_marcas()
