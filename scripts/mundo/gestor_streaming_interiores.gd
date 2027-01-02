@tool
extends "res://scripts/mundo/acabados.gd"
const Generador := preload("res://scripts/mundo/generador_interiores.gd")
const MAPA = preload("res://recursos/parcelas.json")
const CARCASAS := {
	"apartamentos": preload("res://modelos/mundo/arquitectura/cascarones/apartamentos.glb"),
	"banco": preload("res://modelos/mundo/arquitectura/cascarones/banco.glb"),
	"bombeo": preload("res://modelos/mundo/arquitectura/cascarones/bombeo.glb"),
	"cabana": preload("res://modelos/mundo/arquitectura/cascarones/cabana.glb"),
	"central": preload("res://modelos/mundo/arquitectura/cascarones/central.glb"),
	"clinica": preload("res://modelos/mundo/arquitectura/cascarones/clinica.glb"),
	"control": preload("res://modelos/mundo/arquitectura/cascarones/control.glb"),
	"diner": preload("res://modelos/mundo/arquitectura/cascarones/diner.glb"),
	"escuela": preload("res://modelos/mundo/arquitectura/cascarones/escuela.glb"),
	"estuco": preload("res://modelos/mundo/arquitectura/cascarones/estuco.glb"),
	"garaje": preload("res://modelos/mundo/arquitectura/cascarones/garaje.glb"),
	"gasolinera": preload("res://modelos/mundo/arquitectura/cascarones/gasolinera.glb"),
	"granja": preload("res://modelos/mundo/arquitectura/cascarones/granja.glb"),
	"hangares": preload("res://modelos/mundo/arquitectura/cascarones/hangares.glb"),
	"ladrillo": preload("res://modelos/mundo/arquitectura/cascarones/ladrillo.glb"),
	"nave": preload("res://modelos/mundo/arquitectura/cascarones/nave.glb"),
	"oficinas": preload("res://modelos/mundo/arquitectura/cascarones/oficinas.glb"),
	"pareada": preload("res://modelos/mundo/arquitectura/cascarones/pareada.glb"),
	"taller": preload("res://modelos/mundo/arquitectura/cascarones/taller.glb"),
	"tienda": preload("res://modelos/mundo/arquitectura/cascarones/tienda.glb"),
}
const LETREROS := {
	"diner":["CAFÉ CENTRAL","LA ESTACIÓN","COMEDOR"], "tienda":["ALMACÉN","VÍVERES","ABASTOS"],
	"escuela":["ESCUELA"], "garaje":["TALLER","MOTOR","REPUESTOS"], "gasolinera":["GASOLINA"]
}
var generador := Generador.new()
var edificios: Array[Dictionary] = []
var pendientes: Array[Dictionary] = []
var anterior := Vector2.INF
var metro: float = MAPA.data.metro

func _ready() -> void:
	var plano: Dictionary = MAPA.data
	for fijo in $"../Interiores".get_children():
		var taller: bool = fijo.name=="TallerElena"
		var m: Dictionary = plano.tipos["nave" if taller else "estuco"].duplicate()
		m.w = 40 if taller else 20
		m.d = 25 if taller else 19
		var pie: Vector3 = fijo.position+Vector3.UP*(.6 if taller else .12)
		edificios.append(generador.asignar(fijo.name,pie,"especial",m))
	for solar in plano.parcelas:
		var pieza: Node3D = CARCASAS[solar.tipo].instantiate()
		var lugar := Vector3(solar.x,solar.y,solar.z)
		var m: Dictionary = plano.tipos[solar.tipo]
		var datos := generador.asignar(solar.tipo,lugar,solar.barrio,m)
		pieza.name = datos.id
		pieza.position = lugar
		if LETREROS.has(solar.tipo):
			var cartel := Label3D.new()
			var nombres: Array = LETREROS[solar.tipo]
			cartel.text = nombres[datos.semilla%nombres.size()]
			cartel.font_size = 56
			cartel.pixel_size = .022
			cartel.outline_size = 0
			cartel.modulate = Color("bfaf89")
			cartel.shaded = true
			cartel.double_sided = false
			cartel.visibility_range_end = 154.
			cartel.position = Vector3(0,7.75+1.97+(.407 if solar.tipo=="garaje" else 0.),m.d*.5+.44)
			pieza.add_child(cartel)
		for malla in pieza.find_children("*","MeshInstance3D",true,false):
			malla.visibility_range_end = 1850. if m.plantas>1 else 1024.
			malla.visibility_range_end_margin = 40.
		if m.plantas>1:
			# Ocluir únicamente el antepecho continuo de cada planta, sin cerrar los cristales.
			for k in int(m.plantas):
				var instancia := OccluderInstance3D.new()
				var caja := BoxOccluder3D.new()
				caja.size = Vector3(m.w-.4,plano.h*.47,.38)
				instancia.occluder = caja
				instancia.position = Vector3(0,k*m.alto+plano.h*.24,-m.d*.5+.34)
				pieza.add_child(instancia)
		add_child(pieza)
		edificios.append(datos)
	super()
	if not Engine.is_editor_hint():
		get_viewport().use_occlusion_culling = true
	actualizar($"../Jugador".position,4)

func _process(_delta: float):
	var cam := get_viewport().get_camera_3d()
	if cam:
		actualizar(cam.global_position,2)

func actualizar(foco: Vector3, presupuesto: int):
	var punto := Vector2(foco.x,foco.z)
	if punto.distance_squared_to(anterior)>16.:
		anterior = punto
		pendientes.clear()
		for datos in edificios:
			var distancia := punto.distance_squared_to(Vector2(datos.base.x,datos.base.z))
			var cerca := (136. if datos.nivel==2 else 130.) * metro
			var medio := (226. if datos.nivel>=1 else 220.) * metro
			datos.objetivo = 2 if distancia<=cerca*cerca else (1 if distancia<=medio*medio else 0)
			if datos.nivel!=datos.objetivo:
				datos.distancia = distancia
				pendientes.append(datos)
		pendientes.sort_custom(func(a,b): return a.distancia>b.distancia)
	for i in mini(presupuesto,pendientes.size()):
		var datos: Dictionary = pendientes.pop_back()
		datos.nivel = datos.objetivo
		if datos.nivel==0:
			datos.grupo.free()
			datos.grupo = null
		elif datos.grupo:
			generador.amueblar(datos.grupo,datos,datos.nivel==2)
		else:
			datos.grupo = generador.montar(datos,datos.nivel==2)
			add_child(datos.grupo,true)
