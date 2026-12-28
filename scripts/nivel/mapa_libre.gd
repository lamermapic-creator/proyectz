extends Node3D
## Servicios compartidos de un mapa libre. Primero se crea la geometría estática.
## Las posiciones de población y vehículos son locales al mapa, en studs.
@onready var jugador: Jugador = $Jugador


func preparar_mapa(poblacion: Array, motos: Array, nav: NavigationMesh = null) -> void:
	var director := DirectorZombis.new()
	director.name = "Zombis"
	director.reaparecer = false
	add_child(director)
	if nav != null:
		director.instalar_navegacion(nav)
	else:
		director.preparar(self)
	# Durante _ready la región aún no está sincronizada. Usar los puntos de autor.
	for i in poblacion.size():
		director.crear_zombi(to_global(poblacion[i]), fmod(i * 137.5, 360.0))
	for punto in motos:
		var moto := Moto.new()
		moto.name = "Moto%d" % get_child_count()
		moto.position = punto
		add_child(moto)
	Opciones.aplicar_calidad(get_tree())


func dejar_equipo(nombre: String, punto: Vector3, giro: float) -> void:
	var datos: Dictionary = Armas.WEAPONS[nombre]
	var item := {"name": nombre, "mag": datos.get("Mag", 0), "reserve": datos.get("StartReserve", 0)}
	jugador.arsenal.soltar_en_suelo(item, punto, giro)
