extends Control
## Orientación del personaje respecto a la cámara y al norte del mapa.
const V := preload("res://scripts/ui/hud_visual.gd")
const CENTRO := Vector2(31, 31)
var _norte := INF
var _jugador := INF


func actualizar(norte: float, rumbo: float) -> void:
	if is_equal_approx(_norte, norte) and is_equal_approx(_jugador, rumbo):
		return
	_norte = norte
	_jugador = rumbo
	queue_redraw()


func _draw() -> void:
	draw_circle(CENTRO + Vector2(0, 2), 30, Color(0, 0, 0, 0.32), true, -1, true)
	draw_circle(CENTRO, 29, V.PANEL, true, -1, true)
	draw_arc(CENTRO, 28, 0, TAU, 48, V.BORDE, 1.5, true)
	if not is_finite(_norte):
		return
	var norte := CENTRO + Vector2(0, -19).rotated(_norte)
	draw_string(V.CONDENSADA, norte + Vector2(-8, 4), "N", HORIZONTAL_ALIGNMENT_CENTER, 16, 12, V.OCRE)
	var flecha := PackedVector2Array()
	for p in [Vector2(0, -9), Vector2(7, 7), Vector2(0, 4), Vector2(-7, 7)]:
		flecha.append(CENTRO + p.rotated(_jugador))
	draw_colored_polygon(flecha, V.TINTA)
