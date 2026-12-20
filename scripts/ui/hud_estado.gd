extends Control
## Panel compacto. Números y cambios de estado se leen incluso sobre un fondo claro.
const V := preload("res://scripts/ui/hud_visual.gd")
var _estilo := V.placa()
var _vida := 1.0
var _estamina := 1.0
var _residuo := 1.0
var _ruido := 0.0
var _visto := 0.0
var _salud := 100
var _agotado := false
var _postura := 0


func actualizar(dt: float, salud: int, vida: float, estamina: float, ruido: float, visto: float, agotado: bool, postura: int) -> void:
	var residuo := move_toward(maxf(_residuo, vida), vida, dt * 0.43)
	if _salud == salud and is_equal_approx(_vida, vida) and is_equal_approx(_residuo, residuo) \
			and is_equal_approx(_estamina, estamina) and is_equal_approx(_ruido, ruido) \
			and is_equal_approx(_visto, visto) and _agotado == agotado and _postura == postura:
		return
	_salud = salud
	_vida = vida
	_residuo = residuo
	_estamina = estamina
	_ruido = ruido
	_visto = visto
	_agotado = agotado
	_postura = postura
	queue_redraw()


func _draw() -> void:
	const ANCHO := 214.0
	var alerta := _visto > 0.01
	var fondo := Rect2(0, 0, ANCHO, 121 if alerta else 97)
	draw_style_box(_estilo, fondo)
	var salud_color := V.ALERTA if _vida <= 0.34 else Color("#d97062")
	# Cruz y pulso. Ambos mantienen el mismo ancho de lectura.
	draw_rect(Rect2(16, 15, 3, 11), salud_color)
	draw_rect(Rect2(12, 19, 11, 3), salud_color)
	draw_string(V.CONDENSADA, Vector2(30, 25), "SALUD", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, V.TINTA)
	var postura := "TUMBADO" if _postura == 2 else ("AGACHADO" if _postura == 1 else "DE PIE")
	draw_string(V.CONDENSADA, Vector2(85, 25), postura, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, V.SUAVE)
	draw_string(V.CONDENSADA, Vector2(140, 29), "%d" % _salud, HORIZONTAL_ALIGNMENT_RIGHT, 60, 24, V.TINTA)
	_barra(Rect2(13, 36, 188, 7), _vida, salud_color, _residuo)
	draw_string(V.NORMAL, Vector2(13, 63), "Estamina", HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
		V.ALERTA if _agotado else V.SUAVE)
	_barra(Rect2(91, 55, 110, 5), _estamina, V.ALERTA if _agotado else V.OCRE)
	draw_line(Vector2(13, 71), Vector2(201, 71), V.RIEL)
	draw_string(V.NORMAL, Vector2(13, 87), "Ruido", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, V.SUAVE)
	var sonido := Color("#abc6a5") if _ruido < 0.25 else (V.OCRE if _ruido < 0.6 else V.ALERTA)
	for i in 10:
		var bloque := Rect2(91 + i * 11, 80, 8, 5)
		draw_rect(bloque, V.RIEL)
		var lleno := clampf(_ruido * 10 - i, 0.0, 1.0)
		if lleno > 0.0:
			bloque.size.x *= lleno
			draw_rect(bloque, sonido)
	if alerta:
		var color := V.ALERTA if _visto >= 0.99 else V.OCRE
		var estado := "Detectado" if _visto >= 0.99 else "Sospecha"
		draw_string(V.CONDENSADA, Vector2(13, 110), estado, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
		_barra(Rect2(91, 102, 110, 5), _visto, color)


func _barra(rect: Rect2, valor: float, color: Color, atraso := 0.0) -> void:
	draw_rect(rect, V.RIEL)
	if atraso > valor:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * atraso, rect.size.y)), Color("#88514a"))
	if valor > 0.0:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * valor, rect.size.y)), color)
