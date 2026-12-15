extends Control
## El origen del control coincide con el centro de la pantalla. Los indicadores
## de impacto y bloqueo se superponen como hijos, también al cambiar de diseño.

const TINTA := Color8(14, 13, 10, 195)
const MARFIL := Color8(255, 251, 238, 245)
const OCRE := Color8(246, 197, 102)
const BLOQUEO := Color8(255, 85, 65, 185)

var modelo := ""
var apertura := 0.0
var escala := 1.0
var bloqueada := false


func actualizar(nombre: String, distancia: float, factor: float, bloqueo: bool) -> void:
	if modelo == nombre and is_equal_approx(apertura, distancia) and is_equal_approx(escala, factor) and bloqueada == bloqueo:
		return
	modelo = nombre
	apertura = distancia
	escala = factor
	bloqueada = bloqueo
	queue_redraw()


func _draw() -> void:
	# Contorno oscuro para mantener el contraste a pleno sol.
	_trazos(TINTA, TINTA, 1.8)
	_trazos(BLOQUEO if bloqueada else MARFIL, BLOQUEO if bloqueada else OCRE, 0.0)
	draw_circle(Vector2.ZERO, 2.45, TINTA, true, -1.0, true)
	draw_circle(Vector2.ZERO, 1.5, MARFIL, true, -1.0, true)


func _trazos(color: Color, acento: Color, borde: float) -> void:
	var r := apertura + 4.0 * escala
	var ancho := 1.8 + borde
	match modelo:
		"Pistola":
			# Tres postes, con la parte superior abierta.
			for eje in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
				draw_line(eje * r, eje * (r + 7.0 * escala), color, ancho, true)
				draw_circle(eje * r, 1.5 + borde * 0.5, acento, true, -1.0, true)
		"Rifle":
			for eje in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(eje * r, eje * (r + 10.0 * escala), color, ancho, true)
				draw_line(eje * (r + 7.0 * escala), eje * (r + 10.0 * escala), color, ancho + 1.4, true)
		"Revolver":
			# Seis segmentos rectos dejan las esquinas abiertas.
			for i in 6:
				var eje := Vector2.UP.rotated(i * TAU / 6.0)
				var lado := eje.orthogonal() * 4.5 * escala
				draw_line(eje * r - lado, eje * r + lado, acento if i == 3 else color, ancho, true)
		"Subfusil":
			for x in [-1, 1]:
				for y in [-1, 1]:
					var p := Vector2(x, y) * r * 0.7071
					_angulo(p + Vector2(-x, 0) * 6.0 * escala, p, p + Vector2(0, -y) * 6.0 * escala, color, ancho)
		"Escopeta":
			for i in 4:
				var a := i * PI * 0.5
				draw_arc(Vector2.ZERO, r, a + 0.17, a + PI * 0.5 - 0.17, 16, color, ancho, true)
				var eje := Vector2.RIGHT.rotated(a)
				draw_line(eje * (r + escala), eje * (r + 5.0 * escala), acento, ancho, true)
		"Francotirador":
			for eje in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var p: Vector2 = eje * (r + 8.0 * escala)
				var lado: Vector2 = eje.orthogonal() * 3.0 * escala
				draw_line(eje * r, p, color, 1.25 + borde, true)
				draw_line(p - lado, p + lado, color, ancho, true)
		"Cuchillo":
			_angulo(Vector2(-5, 10), Vector2(0, 5), Vector2(5, 10), color, ancho)
		"Machete":
			draw_arc(Vector2.ZERO, 10, 0.15, 2.45, 24, color, ancho, true)
			draw_arc(Vector2.ZERO, 14, 0.15, 1.1, 12, acento, ancho, true)
		"Bate":
			for a in [0.0, PI]:
				draw_arc(Vector2.ZERO, 10, a - 0.65, a + 0.65, 14, color, ancho + 0.8, true)
		"Hacha":
			for x in [-1, 1]:
				_angulo(Vector2(10 * x, -6), Vector2(6 * x, 0), Vector2(10 * x, 6), color, ancho)
			draw_line(Vector2(0, 7), Vector2(0, 11), acento, ancho, true)
		"Palanca":
			draw_polyline(PackedVector2Array([Vector2(-8, 1), Vector2(-8, 6), Vector2(-5, 9), Vector2(5, 9), Vector2(8, 6), Vector2(8, 1)]), color, ancho, true)
			draw_line(Vector2(0, -6), Vector2(0, -9), acento, ancho, true)


func _angulo(a: Vector2, b: Vector2, c: Vector2, color: Color, ancho: float) -> void:
	draw_polyline(PackedVector2Array([a, b, c]), color, ancho, true)
