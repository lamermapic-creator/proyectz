class_name MuerteMapaLibre
extends Node
## Muerte en el Mapa libre del Barrio del Canal: HAS MUERTO, resumen y Reintentar / Menú.
## Sobrevivir no crea este nodo: su resumen sigue en SobrevivirBarrio.

const ESPERA_RESUMEN := 4.0

var barrio: Node3D
var jugador: Jugador
var eliminados := 0
var tiempo := 0.0
var _muerte_vista := -1.0
var _resumen_nodo: ResumenPartida


func iniciar(mapa: Node3D) -> void:
	barrio = mapa
	jugador = mapa.get_node("Jugador") as Jugador
	_contar_zombis()


func resumen_visible() -> bool:
	return _resumen_nodo != null and _resumen_nodo.visible


func texto_titulo() -> String:
	return _resumen_nodo.titulo.text if _resumen_nodo != null and _resumen_nodo.titulo != null else ""


func texto_cuerpo() -> String:
	return _resumen_nodo.cuerpo.text if _resumen_nodo != null and _resumen_nodo.cuerpo != null else ""


func _contar_zombis() -> void:
	var director := barrio.get_node_or_null("Zombis") as DirectorZombis
	if director == null:
		return
	for z in director.zombis():
		_seguir_zombi(z)
	if not director.zombi_creado.is_connected(_seguir_zombi):
		director.zombi_creado.connect(_seguir_zombi)


func _seguir_zombi(z: Zombi) -> void:
	if z != null and not z.murio.is_connected(_al_eliminar):
		z.murio.connect(_al_eliminar)


func _al_eliminar(_z: Zombi) -> void:
	if _muerte_vista < 0.0:
		eliminados += 1


func _physics_process(dt: float) -> void:
	if jugador == null or not is_instance_valid(jugador):
		return
	if jugador.health > 0.0:
		tiempo += dt
		return
	if _muerte_vista < 0.0:
		_muerte_vista = jugador.reloj
	elif jugador.reloj - _muerte_vista >= ESPERA_RESUMEN:
		_mostrar_resumen()


func _texto_tiempo() -> String:
	var s := int(tiempo)
	return "%d:%02d" % [s / 60, s % 60]


func _mostrar_resumen() -> void:
	if _resumen_nodo != null:
		_resumen_nodo.visible = true
		return
	_resumen_nodo = ResumenPartida.new()
	_resumen_nodo.name = "ResumenPartida"
	add_child(_resumen_nodo)
	_resumen_nodo.mostrar(
		"Resumen de la partida",
		"Tiempo  %s\nZombis eliminados  %d" % [_texto_tiempo(), eliminados],
		false,
		_reintentar,
		_al_menu)


func _reintentar() -> void:
	get_tree().paused = false
	ModoBarrio.sobrevivir = false
	get_tree().reload_current_scene()


func _al_menu() -> void:
	ModoBarrio.sobrevivir = false
	PantallaCarga.ir_a(get_tree(), "res://escenas/menu_principal.tscn")
