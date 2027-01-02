extends RefCounted
## Campo local de altura y velocidad superficial, en coordenadas del mundo.
## Las celdas intercambian presión con sus vecinas. Los muros reflejan y el
## límite artificial del campo absorbe para que no aparezcan reflejos falsos.
const CELDAS := 64
const PASO := 0.46
const INTERVALO := 1.0 / 30.0
const ALCANCE := PASO * CELDAS

var origen := Vector2.ZERO
var textura: ImageTexture
var textura_anterior: ImageTexture
var altura_maxima := 0.0
var revision := 0

var _altura := PackedFloat32Array()
var _siguiente := PackedFloat32Array()
var _velocidad := PackedFloat32Array()
var _atenuacion := PackedFloat32Array()
var _vecinas := PackedInt32Array()
var _pesos := PackedVector2Array()
var _agua := PackedByteArray()
var _primera_celda := Vector2i.ZERO
var _ultima_celda := Vector2i.ZERO
var _minimo := Vector2.ZERO
var _maximo := Vector2.ZERO
var _corriente := Vector2.ZERO
var _imagen: Image
var _origen_publicado := Vector2.INF
var _restante := 0.0
var _reloj := 0.0


func preparar(centro: Vector2, tamano: Vector2, corriente: Vector2) -> void:
	_minimo = centro - tamano * 0.5
	_maximo = centro + tamano * 0.5
	_corriente = corriente
	var cantidad := CELDAS * CELDAS
	_altura.resize(cantidad)
	_siguiente.resize(cantidad)
	_velocidad.resize(cantidad)
	_atenuacion.resize(cantidad)
	_vecinas.resize(cantidad * 4)
	_agua.resize(cantidad)
	_pesos.resize(cantidad)
	origen = _centrar(centro)
	_calcular_bordes()


func _centrar(punto: Vector2) -> Vector2:
	var mitad := Vector2.ONE * ALCANCE * 0.5
	var centro_campo := Vector2(
		clampf(punto.x, _minimo.x + mitad.x, _maximo.x - mitad.x) if _maximo.x - _minimo.x > ALCANCE else (_minimo.x + _maximo.x) * 0.5,
		clampf(punto.y, _minimo.y + mitad.y, _maximo.y - mitad.y) if _maximo.y - _minimo.y > ALCANCE else (_minimo.y + _maximo.y) * 0.5)
	return ((centro_campo - mitad) / PASO).round() * PASO + Vector2.ONE * PASO * 0.5


func enfocar(punto: Vector2) -> void:
	var nuevo := _centrar(punto)
	if nuevo.distance_squared_to(origen) < 3.0 * 3.0:
		return
	var desplazamiento := Vector2i(((nuevo - origen) / PASO).round())
	var anterior := _altura.duplicate()
	var velocidad := _velocidad.duplicate()
	var coincide := absi(desplazamiento.x) < CELDAS and absi(desplazamiento.y) < CELDAS
	for y in CELDAS:
		for x in CELDAS:
			var i := y * CELDAS + x
			var u := x + desplazamiento.x
			var v := y + desplazamiento.y
			if coincide and u >= 0 and u < CELDAS and v >= 0 and v < CELDAS:
				var j := v * CELDAS + u
				_altura[i] = anterior[j]
				_velocidad[i] = velocidad[j]
			else:
				_altura[i] = 0.0
				_velocidad[i] = 0.0
	if not coincide:
		_restante = 0.0
		altura_maxima = 0.0
	origen = nuevo
	_calcular_bordes()
	revision += 1


func _calcular_bordes() -> void:
	_primera_celda = Vector2i(CELDAS,CELDAS)
	_ultima_celda = Vector2i.ZERO
	for y in CELDAS:
		for x in CELDAS:
			var i := y * CELDAS + x
			var p := origen + Vector2(x, y) * PASO
			_agua[i] = int(p.x >= _minimo.x and p.x <= _maximo.x and p.y >= _minimo.y and p.y <= _maximo.y)
			if _agua[i]:
				_primera_celda = _primera_celda.min(Vector2i(x,y))
				_ultima_celda = _ultima_celda.max(Vector2i(x+1,y+1))
			else:
				# Los dos buffers deben quedar a cero al alternar el paso.
				_siguiente[i] = 0.0
				_altura[i] = 0.0
			var distancia := minf(minf(p.x - _minimo.x, _maximo.x - p.x), minf(p.y - _minimo.y, _maximo.y - p.y))
			var borde := mini(mini(x, CELDAS - 1 - x), mini(y, CELDAS - 1 - y))
			# La franja absorbente solo existe si el campo acaba antes que el agua.
			var absorcion := (1.0 - smoothstep(0.0, 6.0, borde)) * smoothstep(0.08, 1.7, distancia)
			_atenuacion[i] = lerpf(0.985, 0.76, absorcion)
	for y in CELDAS:
		for x in CELDAS:
			var i := y * CELDAS + x
			var izquierda := maxi(0, x - 1) + y * CELDAS
			var derecha := mini(CELDAS - 1, x + 1) + y * CELDAS
			var arriba := maxi(0, y - 1) * CELDAS + x
			var abajo := mini(CELDAS - 1, y + 1) * CELDAS + x
			_vecinas[i * 4] = izquierda if _agua[izquierda] else i
			_vecinas[i * 4 + 1] = derecha if _agua[derecha] else i
			_vecinas[i * 4 + 2] = arriba if _agua[arriba] else i
			_vecinas[i * 4 + 3] = abajo if _agua[abajo] else i


## El pie hunde el agua en su apoyo y la empuja por delante y hacia los lados.
## El signo y la posición de esa presión entran en el mismo campo que las ondas anteriores.
func empujar(punto: Vector2, direccion: Vector2, radio: float, fuerza: float) -> void:
	if absf(fuerza) < 0.001:
		return
	var centro := (punto - origen) / PASO
	var ancho := maxf(0.51, radio)
	var margen := ceili(ancho * 2.9 / PASO)
	var cx := roundi(centro.x)
	var cy := roundi(centro.y)
	var desde_x := maxi(0, cx - margen)
	var hasta_x := mini(CELDAS, cx + margen + 1)
	var desde_y := maxi(0, cy - margen)
	var hasta_y := mini(CELDAS, cy + margen + 1)
	if desde_x >= hasta_x or desde_y >= hasta_y:
		return
	var eje := direccion.normalized()
	var frente := eje * 0.72
	var hundida := 0.0
	var elevada := 0.0
	for y in range(desde_y, hasta_y):
		for x in range(desde_x, hasta_x):
			var i := y * CELDAS + x
			if _agua[i] == 0:
				continue
			var delta := (Vector2(x, y) - centro) * PASO / ancho
			var d := delta - frente
			var avance := d.dot(eje)
			var presion := exp(-delta.length_squared() * 2.7)
			var desplazada := exp(-d.length_squared() * 0.78 - avance * avance * 0.52) * 0.35
			_pesos[i] = Vector2(presion, desplazada)
			hundida += presion
			elevada += desplazada
	# Incluso junto al muro debe subir el mismo volumen que baja. Limitar
	# ambas partes si apenas queda espacio para formar la cresta.
	if minf(hundida, elevada) < 0.0001:
		return
	var volumen := minf(hundida, elevada * 1.6) * fuerza
	var escala := Vector2(-volumen / hundida, volumen / elevada)
	for y in range(desde_y, hasta_y):
		for x in range(desde_x, hasta_x):
			var i := y * CELDAS + x
			if _agua[i]:
				_velocidad[i] += _pesos[i].dot(escala)
	_restante = 3.0


func avanzar(dt: float) -> void:
	if _restante <= 0.0:
		return
	_reloj += dt
	while _reloj + 0.000001 >= INTERVALO and _restante > 0.0:
		_reloj = maxf(0.0, _reloj - INTERVALO)
		_resolver()
		_restante -= INTERVALO
		revision += 1
		if _restante <= 0.0:
			_altura.fill(0.0)
			_velocidad.fill(0.0)
			altura_maxima = 0.0
			_reloj = 0.0


func _resolver() -> void:
	const PRESION := 1.0 / (PASO * PASO) * 35.0 * 0.94 * INTERVALO
	var maximo := 0.0
	var arrastre := _corriente * (INTERVALO / PASO)
	# El canal y la piscina delimitan rectángulos. Recorrer únicamente sus filas mojadas.
	for y in range(_primera_celda.y, _ultima_celda.y):
		var fila := y * CELDAS
		for i in range(fila + _primera_celda.x, fila + _ultima_celda.x):
			var indice := i * 4
			var h := _altura[i]
			var izq := _altura[_vecinas[indice]]
			var der := _altura[_vecinas[indice + 1]]
			var arriba := _altura[_vecinas[indice + 2]]
			var abajo := _altura[_vecinas[indice + 3]]
			var laplaciano := izq + der + arriba + abajo - 4.0 * h
			var atenuacion := _atenuacion[i]
			var v := (_velocidad[i] + laplaciano * PRESION) * atenuacion * 0.952
			_velocidad[i] = v
			var conv := (h - izq if arrastre.x > 0.0 else der - h) * arrastre.x
			conv += (h - arriba if arrastre.y > 0.0 else abajo - h) * arrastre.y
			var nivel := (h + v * INTERVALO - conv) * atenuacion
			_siguiente[i] = nivel
			maximo = maxf(maximo, absf(nivel))
	var tmp := _altura
	_altura = _siguiente
	_siguiente = tmp
	altura_maxima = maximo


func abarca(punto: Vector2) -> bool:
	var xy := punto - origen
	return xy.x >= 0.0 and xy.y >= 0.0 and xy.x < ALCANCE and xy.y < ALCANCE


func muestra(punto: Vector2) -> float:
	if _restante <= 0.0 or punto.x < _minimo.x or punto.x > _maximo.x or punto.y < _minimo.y or punto.y > _maximo.y:
		return 0.0
	# Igual que el filtro lineal del material, con origen en el centro del texel.
	var xy := (punto - origen) / PASO
	var borde := minf(minf(xy.x, xy.y), CELDAS - 1.0 - maxf(xy.x, xy.y))
	if borde <= -0.5:
		return 0.0
	var x := clampi(floori(xy.x), 0, CELDAS - 2)
	var y := clampi(floori(xy.y), 0, CELDAS - 2)
	var i := x + y * CELDAS
	var u := clampf(xy.x - x, 0.0, 1.0)
	var a := lerpf(_altura[i], _altura[i + 1], u)
	var b := lerpf(_altura[i + CELDAS], _altura[i + CELDAS + 1], u)
	return lerpf(a, b, clampf(xy.y - y, 0.0, 1.0)) * smoothstep(0.0, 0.036, (borde + 0.5) / CELDAS)


func fraccion(subcuadro: float) -> float:
	if _restante <= 0.0:
		return 1.0
	return clampf((_reloj + subcuadro) / INTERVALO, 0.0, 1.0)


func publicar() -> void:
	var bytes := _altura.to_byte_array()
	if textura == null:
		_imagen = Image.create_from_data(CELDAS, CELDAS, false, Image.FORMAT_RF, bytes)
		textura = ImageTexture.create_from_image(_imagen)
		textura_anterior = ImageTexture.create_from_image(_imagen)
	else:
		_imagen.set_data(CELDAS, CELDAS, false, Image.FORMAT_RF, bytes)
		if _origen_publicado == origen:
			var libre := textura_anterior
			textura_anterior = textura
			textura = libre
			textura.update(_imagen)
		else:
			# Las dos muestras deben usar el mismo origen tras desplazar la cuadrícula.
			textura.update(_imagen)
			textura_anterior.update(_imagen)
	_origen_publicado = origen
