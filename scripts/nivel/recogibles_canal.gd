class_name RecogiblesCanal
extends Node
## Botiquines y cajas de munición del Barrio del Canal.
## Aparecen en Mapa libre y en Sobrevivir. No cuentan como suministros.

const CURA := 40.0
## Casas: 0 mercado, 1 clínica, 2 taller, 3 vivienda. Coordenadas locales, en studs.
const PUNTOS := [
	{"casa": 0, "local": Vector3(-5.0, 0.32, -9.5), "tipo": "botiquin"},
	{"casa": 1, "local": Vector3(-6.4, 0.32, 6.2), "tipo": "botiquin"},
	{"casa": 1, "local": Vector3(5.8, 0.32, -6.8), "tipo": "botiquin"},
	{"casa": 3, "local": Vector3(10.2, 0.32, -9.6), "tipo": "botiquin"},
	{"casa": 0, "local": Vector3(10.0, 0.32, 7.4), "tipo": "municion"},
	{"casa": 1, "local": Vector3(1.8, 0.32, -9.6), "tipo": "municion"},
	{"casa": 2, "local": Vector3(6.0, 0.32, 8.4), "tipo": "municion"},
	{"casa": 2, "local": Vector3(-9.6, 7.55, -5.4), "tipo": "municion"},
	{"casa": 3, "local": Vector3(-5.4, 0.32, -8.2), "tipo": "municion"},
	{"casa": 3, "local": Vector3(7.2, 0.32, 7.6), "tipo": "municion"},
]

var barrio: Node3D
var jugador: Jugador
var _items: Array = []


func iniciar(mapa: Node3D) -> void:
	barrio = mapa
	jugador = mapa.get_node("Jugador") as Jugador
	_crear_objetos()


func contar(tipo: String) -> int:
	var n := 0
	for item in _items:
		if not item.cogido and item.tipo == tipo:
			n += 1
	return n


func _crear_objetos() -> void:
	var n_bot := 0
	var n_mun := 0
	for punto in PUNTOS:
		var casa := barrio.get_node("Casa%d" % int(punto.casa)) as Node3D
		var pos: Vector3 = casa.to_global(punto.local)
		var tipo: String = punto.tipo
		var botiquin := tipo == "botiquin"
		var nodo: ObjetoDinamico
		if botiquin:
			nodo = ObjetoDinamico.crear(_modelo_botiquin(), 0.65, "Rubber", 1.48)
			nodo.name = "Botiquin%d" % n_bot
			n_bot += 1
		else:
			nodo = ObjetoDinamico.crear(_modelo_municion(), 2.4, "Metal", 0.36)
			nodo.name = "Municion%d" % n_mun
			n_mun += 1
		nodo.transform = casa.transform * Transform3D(Basis.IDENTITY, punto.local + Vector3.UP * nodo.semiejes.y)
		barrio.add_child(nodo)
		nodo.add_collision_exception_with(jugador)
		var et := Label3D.new()
		et.text = "F · Botiquín" if tipo == "botiquin" else "F · Munición"
		jugador.arsenal._estilo_aviso_recogida(et)
		barrio.add_child(et)
		et.global_position = pos + Vector3(0, 0.62, 0)
		var item := {"nodo": nodo, "etiqueta": et, "tipo": tipo, "cogido": false}
		_items.append(item)
		jugador.arsenal.registrar_recogible(item, _recoger)


func _caja(padre: Node3D, tam: Vector3, pos: Vector3, color: Color, rug := 0.78) -> void:
	var mi := MeshInstance3D.new()
	var malla := BoxMesh.new()
	malla.size = tam
	mi.mesh = malla
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rug
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)


func _modelo_botiquin() -> Node3D:
	# Parte del botiquín del cinturón: bolsa caqui y cruz roja, a escala de suelo.
	var raiz := Node3D.new()
	var tela := Color8(176, 156, 112)
	var tela_osc := Color8(132, 112, 78)
	var rojo := Color8(176, 42, 36)
	var blanco := Color8(232, 226, 210)
	_caja(raiz, Vector3(1.18, 0.46, 0.82), Vector3(0, 0.23, 0), tela, 0.86)
	_caja(raiz, Vector3(1.24, 0.10, 0.88), Vector3(0, 0.48, 0), tela_osc, 0.82)
	_caja(raiz, Vector3(0.52, 0.34, 0.04), Vector3(0, 0.26, 0.43), blanco, 0.6)
	_caja(raiz, Vector3(0.14, 0.30, 0.05), Vector3(0, 0.26, 0.45), rojo, 0.5)
	_caja(raiz, Vector3(0.38, 0.12, 0.05), Vector3(0, 0.26, 0.45), rojo, 0.5)
	_caja(raiz, Vector3(0.46, 0.04, 0.46), Vector3(0, 0.55, 0), blanco, 0.6)
	_caja(raiz, Vector3(0.14, 0.05, 0.36), Vector3(0, 0.57, 0), rojo, 0.5)
	_caja(raiz, Vector3(0.36, 0.05, 0.14), Vector3(0, 0.57, 0), rojo, 0.5)
	_caja(raiz, Vector3(0.28, 0.07, 0.12), Vector3(0, 0.60, 0), tela_osc, 0.8)
	return raiz


func _modelo_municion() -> Node3D:
	var raiz := Node3D.new()
	var oliva := Color("6a7c4c")
	var oliva_osc := Color("3f4c2e")
	var laton := Color("e0bc55")
	_caja(raiz, Vector3(1.28, 0.56, 0.78), Vector3(0, 0.28, 0), oliva, 0.62)
	_caja(raiz, Vector3(1.34, 0.10, 0.84), Vector3(0, 0.58, 0), oliva_osc, 0.55)
	_caja(raiz, Vector3(1.32, 0.09, 0.82), Vector3(0, 0.30, 0), laton, 0.4)
	for x in [-0.34, 0.0, 0.34]:
		_caja(raiz, Vector3(0.16, 0.22, 0.16), Vector3(x, 0.72, 0), laton, 0.35)
	return raiz


func _intentar_botiquin() -> bool:
	if jugador.health >= jugador.max_health:
		jugador.notify("Vida al máximo")
		return false
	var antes := jugador.health
	jugador.health = minf(jugador.max_health, antes + CURA)
	jugador.notify("+%s vida" % String.num(jugador.health - antes, 2).trim_suffix(".0"))
	return true


func _intentar_municion() -> bool:
	var armas := 0
	var dadas := 0
	for hueco in jugador.arsenal.inventario:
		var datos: Dictionary = jugador.arsenal.inventario[hueco]
		var arma: Dictionary = Armas.WEAPONS[datos.name]
		if str(arma.get("Kind", "")) != "Gun":
			continue
		armas += 1
		var maximo := int(arma.get("MaxReserve", arma.get("StartReserve", 0)))
		var antes := int(datos.reserve)
		datos.reserve = mini(maximo, antes + int(arma.Mag))
		if int(datos.reserve) > antes:
			dadas += 1
	if armas == 0:
		jugador.notify("No llevas armas de fuego")
		return false
	if dadas == 0:
		jugador.notify("Munición al máximo")
		return false
	jugador.notify("+munición")
	return true


func _recoger(item: Dictionary) -> void:
	if item.is_empty() or item.cogido:
		return
	var usado := _intentar_botiquin() if item.tipo == "botiquin" else _intentar_municion()
	if not usado:
		return
	item.cogido = true
	(item.etiqueta as Node3D).visible = false
	(item.nodo as Node3D).queue_free()
	Efectos.sonido(jugador, "PickupGear", jugador.global_position, 0.58)
