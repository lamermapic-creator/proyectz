class_name MedidorRuido
extends CanvasLayer
## Medidores de sigilo del HUD (debajo de la estamina). Guía: docs/RUIDO_Y_ZOMBIS.md.
## · RUIDO: hasta dónde se oye lo que acabas de hacer. Es un oyente más del sistema Ruido y solo cuenta los
##   ruidos del jugador. Verde = sigiloso · amarillo = te oyen cerca · rojo = te oyen lejos.
## · VISTO: la sospecha del zombi que más te está viendo (0..1). Blanco = le pareces algo · naranja = va a
##   mirar · rojo = te ha visto. Solo aparece cuando algún zombi te está viendo.

const ESCALA := 40.0   # radio (studs) que llena la barra de ruido: correr ~32, andar ~13, agachado ~5
const ANCHO := 260.0
const C = preload("res://scripts/config/zconfig.gd")

var _nivel := 0.0       # radio mostrado (sube al instante y baja despacio)
var visto := 0.0        # sospecha mostrada (la máxima de los zombis vivos)
var _barra: ColorRect
var _fondo: ColorRect
var _barra_v: ColorRect
var _fondo_v: ColorRect
var _etiqueta_v: Label
var _estado_sigilo: Label


func _ready() -> void:
	add_to_group(Ruido.GRUPO)
	_fondo = _fila(62, "ruido")
	_barra = _fondo.get_child(0) as ColorRect
	_fondo_v = _fila(74, "visto")
	_barra_v = _fondo_v.get_child(0) as ColorRect
	_etiqueta_v = _fondo_v.get_meta("etiqueta")
	Arsenal._ignorar_raton(self)
	_crear_alertas()


## una barra fina con su nombre a la derecha
func _fila(y: float, nombre: String) -> ColorRect:
	var fondo := ColorRect.new()
	fondo.position = Vector2(24, y)
	fondo.size = Vector2(ANCHO, 6)
	fondo.color = Color(0, 0, 0, 0.45)
	add_child(fondo)
	var barra := ColorRect.new()
	barra.size = Vector2(0, 6)
	fondo.add_child(barra)
	var etiqueta := Label.new()
	etiqueta.text = nombre
	etiqueta.add_theme_font_size_override("font_size", 11)
	etiqueta.modulate = Color(1, 1, 1, 0.6)
	etiqueta.position = Vector2(24 + ANCHO + 8, y - 7)
	add_child(etiqueta)
	fondo.set_meta("etiqueta", etiqueta)
	return fondo


func oir(ev: Ruido.Evento) -> void:
	if ev.fuente == get_parent():
		_nivel = maxf(_nivel, ev.radio)


func _process(dt: float) -> void:
	if _estado_sigilo != null:
		var postura: int = get_parent().stance
		_estado_sigilo.text = "TUMBADO" if postura == 2 else ("AGACHADO" if postura == 1 else "DE PIE")
		_estado_sigilo.modulate = Color(0.66, 0.87, 0.75) if postura > 0 else Color(0.75, 0.72, 0.62)
	_nivel = maxf(0.0, _nivel - dt * maxf(12.0, _nivel * 1.5))
	var f := clampf(_nivel / ESCALA, 0.0, 1.0)
	_barra.size.x = ANCHO * f
	_barra.color = Color8(120, 190, 110) if f < 0.25 else (Color8(225, 190, 70) if f < 0.6 else Color8(215, 70, 50))
	# visto: la sospecha más alta de los zombis vivos
	var s := 0.0
	for z in get_tree().get_nodes_in_group("zombis"):
		if z.vivo():
			s = maxf(s, float(z.sospecha))
	visto = s
	var mostrar := s > 0.01
	_fondo_v.visible = mostrar
	_etiqueta_v.visible = mostrar
	_barra_v.size.x = ANCHO * s
	_barra_v.color = Color8(230, 60, 45) if s >= 1.0 else (Color8(235, 150, 60) if s >= float(C.ZOMBI.VistaSospecha) else Color8(225, 225, 215))
func _crear_alertas() -> void:
	var panel = Panel.new()
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.offset_left = -230
	panel.offset_top = -145
	panel.offset_right = -20
	panel.offset_bottom = -20
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo = StyleBoxFlat.new()
	estilo.bg_color = Color(0, 0, 0, 0)
	estilo.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", estilo)
	var fondo_chip = StyleBoxFlat.new()
	fondo_chip.bg_color = Color(0.035, 0.055, 0.055, 0.9)
	fondo_chip.border_color = Color(0.27, 0.34, 0.30, 0.65)
	fondo_chip.set_border_width_all(1)
	fondo_chip.set_corner_radius_all(7)
	for i in range(3):
		var chip = Panel.new()
		panel.add_child(chip)
		chip.position = Vector2(0, i * 40)
		chip.size = Vector2(210, 34)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", fondo_chip)
	var etiqueta = _fondo.get_meta("etiqueta") as Label
	_fondo.reparent(panel, false)
	_fondo_v.reparent(panel, false)
	etiqueta.reparent(panel, false)
	_etiqueta_v.reparent(panel, false)
	etiqueta.modulate.a = 0.0
	_etiqueta_v.modulate.a = 0.0
	_fondo.position = Vector2(45, 105)
	_fondo_v.position = Vector2(45, 69)
	_fondo.scale = Vector2(0.55, 1)
	_fondo_v.scale = Vector2(0.55, 1)
	_rotulo(panel, "SIGILO", Vector2(45, 10))
	_rotulo(panel, "VISION", Vector2(45, 46))
	_rotulo(panel, "RUIDO", Vector2(45, 82))
	_trazo(panel, [Vector2(19, 10), Vector2(23, 14), Vector2(19, 18), Vector2(15, 14), Vector2(19, 10)])
	_trazo(panel, [Vector2(18, 19), Vector2(24, 23), Vector2(30, 24), Vector2(25, 27), Vector2(19, 24), Vector2(13, 30), Vector2(8, 30)])
	_trazo(panel, [Vector2(8, 59), Vector2(13, 54), Vector2(20, 52), Vector2(27, 54), Vector2(32, 59), Vector2(27, 64), Vector2(20, 66), Vector2(13, 64), Vector2(8, 59)])
	_trazo(panel, [Vector2(20, 55), Vector2(24, 59), Vector2(20, 63), Vector2(16, 59), Vector2(20, 55)])
	_trazo(panel, [Vector2(9, 91), Vector2(14, 91), Vector2(21, 85), Vector2(21, 104), Vector2(14, 98), Vector2(9, 98), Vector2(9, 91)])
	_trazo(panel, [Vector2(25, 90), Vector2(28, 94), Vector2(25, 99)])
	_trazo(panel, [Vector2(29, 87), Vector2(33, 94), Vector2(29, 102)])
	_estado_sigilo = Label.new()
	_estado_sigilo.position = Vector2(125, 10)
	_estado_sigilo.add_theme_font_size_override("font_size", 12)
	_estado_sigilo.text = "DE PIE"
	panel.add_child(_estado_sigilo)
func _rotulo(padre: Control, titulo: String, pos: Vector2) -> void:
	var etiqueta = Label.new()
	etiqueta.text = titulo
	etiqueta.position = pos
	
	etiqueta.add_theme_font_size_override("font_size", 13)
	etiqueta.add_theme_color_override("font_color", Color(0.84, 0.91, 0.84))
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(etiqueta)
func _trazo(padre: Control, puntos: Array) -> void:
	var linea = Line2D.new()
	linea.points = PackedVector2Array(puntos)
	linea.width = 2.0
	linea.default_color = Color(0.84, 0.72, 0.50) if puntos[0].y < 40 else (Color(0.60, 0.82, 0.74) if puntos[0].y < 80 else Color(0.79, 0.72, 0.60))
	linea.antialiased = true
	padre.add_child(linea)
