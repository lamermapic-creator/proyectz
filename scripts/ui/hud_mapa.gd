extends Control
var jugador
const CENTRO = Vector2(116, 116)
const RADIO = 75.0
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	if not is_instance_valid(jugador):
		return
	var c = CENTRO
	var vida = clampf(jugador.health / jugador.max_health, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.6, 0.6))
	var energia = clampf(jugador._hud["estamina"].size.x / 260.0, 0.0, 1.0)
	draw_circle(c + Vector2(2, 4), 108, Color(0, 0, 0, 0.35))
	draw_circle(c, 105, Color(0.045, 0.06, 0.065, 0.94))
	draw_circle(c, RADIO, Color(0.12, 0.17, 0.17, 1.0))
	draw_arc(c, 75, 0, TAU, 96, Color(0.55, 0.58, 0.49, 0.7), 1.5, true)
	draw_arc(c, 86, deg_to_rad(140), deg_to_rad(400), 96, Color(0.25, 0.19, 0.18), 6, true)
	draw_arc(c, 86, deg_to_rad(140), deg_to_rad(140 + 260 * vida), 96, Color(0.85, 0.34, 0.25), 6, true)
	draw_arc(c, 97, deg_to_rad(140), deg_to_rad(400), 96, Color(0.17, 0.24, 0.23), 5, true)
	draw_arc(c, 97, deg_to_rad(140), deg_to_rad(140 + 260 * energia), 96, Color(0.48, 0.73, 0.64), 5, true)
	var angulo = -jugador.global_rotation.y + jugador.camara.global_rotation.y
	var punta = Vector2(0, -14).rotated(angulo)
	var ala1 = Vector2(-9, 10).rotated(angulo)
	var ala2 = Vector2(9, 10).rotated(angulo)
	draw_colored_polygon(PackedVector2Array([c + punta, c + ala1, c + ala2]), Color(0.94, 0.85, 0.65))
	draw_circle(c, 3, Color(0.85, 0.34, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var fuente = ThemeDB.fallback_font
	var giro: float = jugador.camara.global_rotation.y
	var punto_norte: Vector2 = c * 0.6 + Vector2(0, -34).rotated(giro)
	draw_circle(punto_norte, 2.5, Color(0.93, 0.90, 0.76))
	var etiqueta_norte: Vector2 = c * 0.6 + Vector2(0, -24).rotated(giro)
	draw_string(fuente, etiqueta_norte + Vector2(-18, 3), "N", HORIZONTAL_ALIGNMENT_CENTER, 36, 10, Color(0.93, 0.90, 0.76))
	draw_colored_polygon(PackedVector2Array([Vector2(66, 23), Vector2(73, 23), Vector2(69.5, 28)]), Color(0.90, 0.72, 0.46))
