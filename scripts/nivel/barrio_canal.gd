extends Node3D
## Patrulla del Canal. La misión es opcional y se reinicia con la escena.
const RONDAS := [
	Vector3(-6, 0, 3), Vector3(9, 0, -12), Vector3(-30, 0, 0),
	Vector3(49, 0, 4), Vector3(-4, 0, -62), Vector3(8, 0, -90),
	Vector3(-52, 0, 108), Vector3(45, 0, 111), Vector3(-82, 0, 53),
	Vector3(84, 0, -65), Vector3(-38, 0, -112), Vector3(30, 0, -107)
]
const SALIDA := Vector3(0, 0, -140)
@onready var jugador: Jugador = $Jugador
var pendientes: Array[Node3D] = []
var completada := false
var _aviso := Label.new()
var _marca := Label.new()
var _siguiente := 0.0
var _objetivo := Vector3.ZERO
var _metros := 0


func _ready() -> void:
	_agrupar_detalles(self, ["Paso", "Marca"])
	for i in 4:
		_agrupar_detalles(get_node("Bloque%d" % i), ["Cristal", "Montante"])
	var director := DirectorZombis.new()
	director.name = "Zombis"
	director.reaparecer = false
	add_child(director)
	director.preparar(self)
	# Los puntos están en el asfalto. El servidor aún no tiene la región
	# sincronizada en _ready, por lo que consultarla aquí devuelve el origen.
	for i in RONDAS.size():
		director.crear_zombi(RONDAS[i], fmod(i * 137.5, 360.0))
	var moto := Moto.new()
	moto.position = Vector3(7, 0, 80)
	add_child(moto)
	for i in 4:
		var casa := get_node("Casa%d" % i) as Node3D
		pendientes.append(casa)
		var luz := casa.get_node("LuzInterior") as OmniLight3D
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 60.0
		luz.distance_fade_shadow = 38.0
		luz.distance_fade_length = 16.0
	Opciones.aplicar_calidad(get_tree())
	var capa := CanvasLayer.new()
	add_child(capa)
	capa.add_child(_aviso)
	_aviso.position = Vector2(24, 70)
	_aviso.add_theme_font_size_override("font_size", 15)
	Jugador._contorno(_aviso, 4)
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marca.add_theme_font_size_override("font_size", 15)
	Jugador._contorno(_marca, 4)
	_marca.modulate = Color("ffdc91")
	capa.add_child(_marca)


func _physics_process(dt: float) -> void:
	if completada or jugador.health <= 0:
		return
	_siguiente -= dt
	if _siguiente > 0:
		return
	_siguiente = 0.1
	var posicion := jugador.global_position
	var destino := SALIDA
	var distancia := INF
	for casa in pendientes:
		var local := casa.to_local(posicion)
		if absf(local.x) < 13 and absf(local.z) < 9 and local.y > 0 and local.y < 8:
			pendientes.erase(casa)
			Efectos.sonido(self, "PickupGear", posicion, 0.55)
			Ruido.emitir(self, posicion, 38.0, Ruido.IMPACTO, jugador)
			break
	for casa in pendientes:
		var entrada := casa.to_global(Vector3(0, 0, 8))
		if posicion.distance_squared_to(entrada) < distancia:
			distancia = posicion.distance_squared_to(entrada)
			destino = entrada
	_metros = ceili(Rbx.flat(destino - posicion).length() * 0.31)
	_objetivo = destino + Vector3.UP * 5.5
	if not pendientes.is_empty():
		_aviso.text = "CANAL   ·   Registra las casas   %d/4" % (4 - pendientes.size())
	elif posicion.distance_to(SALIDA) > 7:
		_aviso.text = "CANAL   ·   Llega a la salida norte"
	else:
		completada = true
		_marca.visible = false
		_aviso.text = "CANAL   ·   Patrulla completada"
		Efectos.sonido(self, "UiOpen", null, 0.65)


## Agrupar por fachada conserva el descarte por visibilidad de cada edificio.
## Son piezas repetidas de decoración, sin colisiones ni hijos.
func _agrupar_detalles(padre: Node3D, prefijos: Array) -> void:
	var grupos := {}
	for hijo in padre.get_children():
		if not hijo is MeshInstance3D or hijo.get_child_count() != 0:
			continue
		for prefijo in prefijos:
			if String(hijo.name).begins_with(prefijo):
				if not grupos.has(hijo.mesh):
					grupos[hijo.mesh] = []
				grupos[hijo.mesh].append(hijo)
				break
	for malla in grupos:
		var piezas: Array = grupos[malla]
		var lote := MultiMesh.new()
		lote.transform_format = MultiMesh.TRANSFORM_3D
		lote.mesh = malla
		lote.instance_count = piezas.size()
		for i in piezas.size():
			lote.set_instance_transform(i, piezas[i].transform)
			piezas[i].queue_free()
		var detalle := MultiMeshInstance3D.new()
		detalle.multimesh = lote
		detalle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		padre.add_child(detalle)


func _process(_dt: float) -> void:
	_marca.visible = not completada and _metros > 2 and jugador.health > 0 and not jugador.arsenal.interfaz.abierto()
	_aviso.visible = jugador.health > 0 and not jugador.arsenal.interfaz.abierto()
	if not _marca.visible:
		return
	var cam := jugador.camara
	var pantalla := get_viewport().get_visible_rect().size
	var punto := cam.unproject_position(_objetivo)
	if cam.is_position_behind(_objetivo):
		var derecha := cam.to_local(_objetivo).x > 0
		punto = Vector2(pantalla.x if derecha else 0.0, pantalla.y * 0.5)
	var margen := Vector2(52, 42)
	var centro := punto.clamp(margen, pantalla - margen)
	var icono := "◆"
	if punto.x < margen.x:
		icono = "◀"
	elif punto.x > pantalla.x - margen.x:
		icono = "▶"
	_marca.text = "%s  %d m" % [icono, _metros]
	_marca.reset_size()
	_marca.position = (centro - _marca.size * 0.5).round()
