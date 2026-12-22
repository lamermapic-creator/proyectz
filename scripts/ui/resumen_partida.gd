class_name ResumenPartida
extends CanvasLayer
## Resumen de fin de partida: mismo aspecto en Mapa libre y en Sobrevivir.
## Pausa el juego, deja el ratón visible y ofrece Reintentar y Menú.

const GRUPO := "resumen_partida"

var raiz: Control
var titulo: Label
var cuerpo: Label
var _saliendo := false


static func hay_visible(nodo: Node) -> bool:
	if nodo == null or not nodo.is_inside_tree():
		return false
	for n in nodo.get_tree().get_nodes_in_group(GRUPO):
		if n is CanvasLayer and (n as CanvasLayer).visible:
			return true
		if n is CanvasItem and (n as CanvasItem).visible:
			return true
	return false


func _rotulo(tam: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func mostrar(texto_titulo: String, texto_cuerpo: String, victoria: bool, al_reintentar: Callable, al_menu: Callable) -> void:
	if raiz != null:
		visible = true
		raiz.visible = true
		return
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GRUPO)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	raiz = ColorRect.new()
	(raiz as ColorRect).color = Color(0.03, 0.03, 0.03, 0.94)
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(raiz)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.process_mode = Node.PROCESS_MODE_ALWAYS
	raiz.add_child(centro)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	caja.process_mode = Node.PROCESS_MODE_ALWAYS
	centro.add_child(caja)
	titulo = _rotulo(48, Color8(214, 168, 78) if victoria else Color8(220, 70, 55))
	titulo.text = texto_titulo
	caja.add_child(titulo)
	cuerpo = _rotulo(20, Color8(230, 225, 212))
	cuerpo.text = texto_cuerpo
	caja.add_child(cuerpo)
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, 8)
	caja.add_child(hueco)
	var reintentar := EstiloUI.boton("Reintentar", _elegir.bind(al_reintentar))
	reintentar.process_mode = Node.PROCESS_MODE_ALWAYS
	var menu := EstiloUI.boton("Menú", _elegir.bind(al_menu))
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	caja.add_child(reintentar)
	caja.add_child(menu)
	reintentar.grab_focus()
	raiz.theme = EstiloUI.tema()


func _elegir(accion: Callable) -> void:
	if _saliendo:
		return
	_saliendo = true
	for boton in raiz.find_children("*", "Button", true, false):
		(boton as Button).disabled = true
	accion.call()
