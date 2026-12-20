extends RefCounted
## Tipografía y colores del HUD de partida.
const NORMAL := preload("res://assets/fuentes/OpenSans-Regular.ttf")
const CONDENSADA := preload("res://assets/fuentes/OpenSans-CondBold.ttf")
const TINTA := Color("#f4eee0")
const SUAVE := Color("#bcb7a8")
const OCRE := Color("#dfb774")
const ALERTA := Color("#f08c77")
const PANEL := Color(0.068, 0.077, 0.077, 0.94)
const BORDE := Color("#3d413b")
const RIEL := Color("#333733")
const ESCALA := 0.81


static func placa(acento: Color = OCRE) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = PANEL
	estilo.border_color = Color(acento, 0.49)
	estilo.set_border_width_all(1)
	estilo.border_width_top = 2
	estilo.set_corner_radius_all(3)
	estilo.shadow_color = Color(0, 0, 0, 0.34)
	estilo.shadow_size = 6
	estilo.shadow_offset = Vector2(0, 3)
	estilo.set_content_margin_all(13)
	return estilo


static func texto(tam: int, color: Color = TINTA, display := false) -> Label:
	var etiqueta := Label.new()
	etiqueta.add_theme_font_override("font", CONDENSADA if display else NORMAL)
	etiqueta.add_theme_font_size_override("font_size", tam)
	etiqueta.add_theme_color_override("font_color", color)
	return etiqueta


## Reduce el panel alrededor del borde que comparte con la pantalla.
static func compactar(control: Control, pivote: Vector2) -> void:
	control.scale = Vector2.ONE * ESCALA
	control.pivot_offset = control.size * pivote
	control.resized.connect(func(): control.pivot_offset = control.size * pivote)
