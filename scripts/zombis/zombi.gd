class_name Zombi
extends CharacterBody3D
## ZOMBI (guía completa en docs/RUIDO_Y_ZOMBIS.md). OYE los ruidos del sistema Ruido, VE al jugador (cono de
## visión + periférica según la postura, con una "sospecha" que sube poco a poco) y lo nota si lo tiene pegado.
##
##   DEAMBULAR ──oye / ve algo──► INVESTIGAR ──llega──► BUSCAR (varios sitios) ──nada──► DEAMBULAR
##                                   │    ▲
##     le ve del todo, o ruidos del  │    │ le pierde: va a donde iba el jugador (anticipa)
##     jugador seguidos (alerta alta)▼    │ o deja de oírle "PerseguirMemoria" s
##                                  PERSEGUIR ──a "Alcance"──► ATACAR ──► PERSEGUIR
##   cualquiera ──bate──► CAIDO ──se levanta──► PERSEGUIR      cualquiera ──vida 0──► MUERTO
##   herido de lejos sin haberte oído ni visto ──► INVESTIGAR hacia donde vino el golpe (no sabe dónde estás)
##   Para pegarte (o notarte por contacto) necesita camino libre: las paredes lo impiden (_alcanzable).
##
## Al empezar a perseguir gruñe: el gruñido es un ruido más, y los zombis cercanos van a ver qué pasa.
## Cumple el "contrato de objetivo" de las armas (vivo, en_pie, centro, recibir_danio, empujar, derribar,
## rig), así que se le dispara y se le golpea igual que a un maniquí.
## Unidades: studs. El origen del nodo es el centro del cuerpo, a CENTRO studs del suelo (como el jugador).
## La física y las decisiones van en _physics_process; la animación, en _process.

signal murio(zombi: Zombi)
signal estado_cambiado(nuevo: Estado)

const C = preload("res://scripts/config/zconfig.gd")
const CENTRO := 3.1            # altura del centro del cuerpo sobre el suelo
const PIERNA := 2.55           # largo de la pierna (muslo + espinilla)

enum Estado { DEAMBULAR, INVESTIGAR, PERSEGUIR, BUSCAR, ATACAR, CAIDO, MUERTO }
const NOMBRE_ESTADO := ["DEAMBULAR", "INVESTIGAR", "PERSEGUIR", "BUSCAR", "ATACAR", "CAIDO", "MUERTO"]

## pruebas: todos los zombis ignoran los ruidos (F7 en desarrollo)
static var sordos := false
## pruebas: todos los zombis están ciegos (F8 en desarrollo)
static var ciegos := false

## si es false se queda en su sitio cuando no oye nada (útil en pruebas)
@export var deambula := true
## Vacío = aspecto clásico; aleatorio = colección de Blender; o id del catálogo (civil, sanitario...).
@export var variante_visual := "aleatorio"
const VARIANTES_VISUALES := ["civil", "sanitario", "obrero", "mecanico", "policia", "bombero",
	"excursionista", "oficinista", "repartidor", "paciente", "granjero", "vagabundo"]


## Lo último que le ha llamado la atención: dónde, cuándo (reloj del zombi), con qué fuerza (0..1)
## y si sabe que lo ha hecho el jugador
class Pista extends RefCounted:
	var pos: Vector3
	var t: float
	var fuerza: float
	var del_jugador: bool
	var visual := false # observación propia o aviso recibido, nunca solo ruido

	func _init(p: Vector3, tt: float, f: float, j: bool) -> void:
		pos = p
		t = tt
		fuerza = f
		del_jugador = j


var estado: Estado = Estado.DEAMBULAR
var health: float = C.ZOMBI.Vida
var max_health: float = C.ZOMBI.Vida
var alerta := 0.0               # 0 tranquilo .. 1 furioso; baja sola con el tiempo
var oido := 1.0                 # multiplicador de los radios de ruido (cada zombi ±15 %)
var pista: Pista = null
var sospecha := 0.0             # 0..1: cuánto cree haber visto al jugador (1 = le ha visto)
var casa := Vector3.ZERO        # punto del suelo alrededor del que deambula
var reloj := 0.0                # reloj propio (se para con la pausa)
var rig: RigPersonaje

var _rng := RandomNumberGenerator.new()
var _estado_t := 0.0
var _destino = null             # Vector3 o null
var _camino := PackedVector3Array()
var _camino_i := 0
var _camino_t := -9.0
var _pausa_hasta := 0.0
var _progreso_t := 0.0
var _progreso_pos := Vector3.ZERO
var _atascos := 0
var _dir := Vector3.ZERO        # dirección deseada (horizontal)
var _vel := 0.0                 # velocidad deseada
var _empuje := Vector3.ZERO
var _tambaleo_hasta := 0.0
var _golpe_hecho := false
var _eje_ataque := Vector3.ZERO
var _presion_cc := 0.0
var _ultimo_cc := -10.0
var _choque_hasta := -10.0
var _retroceso_cc := Vector3.ZERO
var _reaccion_cc := Vector3.ZERO
var _reaccion_t := -10.0
var _grunido_t := -99.0
var _gemido_t := 0.0
var _caida := 0.0               # 0 de pie .. 1 en el suelo
var _caida_dir := Vector3.FORWARD
var _levantar_t := 0.0
var _levantando := false
var _muerte_t := 0.0
## RAGDOLL (añadido por el Claude de KangooG, v0.4 — ver CLAUDE.md "Mensajes"): al derribarlo o matarlo el
## cuerpo cae con física (scripts/fisica/ragdoll.gd); al levantarse se mezcla con la animación
var _ragdoll: Ragdoll = null
var _impulso_golpe := Vector3.ZERO
const RastroSangre := preload("res://scripts/fisica/rastro_sangre.gd")
var _suelas := [RastroSangre.new(), RastroSangre.new()]
var _bala := {} # contexto solo durante recibir_disparo; el contrato cuerpo a cuerpo no cambia
var _reaccion_balas := ImpactoBalistico.new()
var _pieza_golpe := "UpperTorso"
var _sale_ragdoll_t := -1.0     # mezclando la postura del suelo con la de pie (hasta esta hora)
const Variaciones := preload("res://scripts/jugador/variaciones_animacion.gd")
var _ataque_animado := 0
var _sesgo := 0.0
var _ritmo_piernas := 0.0
var _buscando := 0.0
var _fase := 0.0                # fase de la zancada
var _brazos := 0.0              # 0 colgando .. 1 al frente
var _var := 0.0                 # variación individual (desfase de los movimientos)
var _j: Node3D = null
# vista e ingenio (v1)
var _visto := false             # le está viendo ahora mismo (sospecha llena)
var _ultima_vista_t := -99.0
var _ultima_vista_pos := Vector3.ZERO
var _ultima_vista_vel := Vector3.ZERO
var flanco := 0 # asignado por el director: centro, izquierda o derecha
var rol_corte := false # corta la línea de huida cuando el grupo es grande
var rol_vigia := false # vigía de perímetro / salida al perder de vista
var _dist_hab := 0              # repeticiones de distracción en la misma zona
var _dist_zona := Vector3.ZERO
var _dist_t := -99.0
var _mirada_pos := Vector3.ZERO
var _mirada_breve := false
var _jauria_emit_t := -99.0
var _jauria_gen := 0
var _jauria_saltos := 99
var _jauria_confianza := 0.0
## true si este zombi se enteró por un aviso, no por ver al jugador por su cuenta.
var _jauria_por_aviso := false
var _anim_acumulada := 0.0
var _proxima_pose := 0.0
const GRUPO_VOCES := &"voces_zombis"
const MAX_VOCES := 8
const PRIORIDAD_VOZ := {"ZReposo": 0, "ZBusca": 1, "ZAlerta": 2, "ZDolor": 3, "ZAtaque": 4, "ZCaida": 5}
var _prioridad_voz := 0
var _vista_t := 0.0             # próxima comprobación de vista
var _vislumbre_t := -99.0       # última vez que "le pareció ver algo"
var _reaccion_hasta := 0.0      # girándose hacia lo que ha oído/visto antes de moverse
var _busqueda: Array[Vector3] = []   # sitios que le quedan por registrar
var _busqueda_dir := Vector3.ZERO    # hacia dónde creía que iba el jugador
var _mirar_hasta := 0.0         # mirando alrededor en un sitio de la búsqueda
var _mirar_desde := 0.0         # inicio del barrido visual en el sitio actual
var _barrido_dirs: Array[Vector3] = [] # ángulos abiertos / esquinas a registrar
var _buscar_limite := 6.0       # s máximos en BUSCAR (más si busca al jugador)
var _herida_lejana := false     # investiga un golpe lejano sin conocer al jugador
var _herida_golpes := 0         # impactos lejanos seguidos en la misma búsqueda
var _herida_alerta_t := -99.0   # última alerta corta a compañeros cercanos
var _desvio = null              # punto para rodear un obstáculo (Vector3 o null)
var _desvio_t := 0.0
var _rodeos := 0
var _cono: MeshInstance3D = null # cono de visión (solo depuración, F6)
var _forma: CollisionShape3D
const AudioEspacial := preload("res://scripts/armas/audio_espacial.gd")
var _voz: AudioEspacial
var _etiqueta: Label3D
var S := {
	"hitPitch": Rbx.Muelle.new(2.4, 0.3), "hitYaw": Rbx.Muelle.new(2.4, 0.3), "hitHead": Rbx.Muelle.new(3.2, 0.3),
	"hitRoll": Rbx.Muelle.new(2.0, 0.35),
}


func _ready() -> void:
	_rng.randomize()
	_var = _rng.randf() * TAU
	_sesgo = cos(_var)
	_vista_t = _rng.randf() * float(C.ZOMBI.VistaIntervalo)
	_pausa_hasta = _rng.randf_range(0.15, 0.85)
	oido = float(C.ZOMBI.Oido) * _rng.randf_range(0.85, 1.15)
	add_to_group("zombis")
	add_to_group("objetivos")       # blanco de las armas
	add_to_group(Ruido.GRUPO)       # oye los ruidos
	motion_mode = MOTION_MODE_FLOATING
	# capas: 4 = cuerpos (el jugador choca con él); choca con el escenario y con otros cuerpos
	collision_layer = 4
	collision_mask = 1 | 4
	_forma = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.85
	cap.height = 4.4                # de 1.4 studs sobre el suelo hasta la coronilla: pasa escalones
	_forma.shape = cap
	_forma.position = Vector3(0, 0.5, 0)
	add_child(_forma)
	rig = RigPersonaje.new()
	rig.name = "Rig"
	var variante := variante_visual
	if variante == "aleatorio":
		variante = VARIANTES_VISUALES[_rng.randi() % VARIANTES_VISUALES.size()]
	if variante in VARIANTES_VISUALES:
		rig.modelo = "zombi_" + variante
	add_child(rig)
	_aspecto()
	_cuerpo_de_impacto()
	_etiqueta = Label3D.new()
	_etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiqueta.font_size = 40
	_etiqueta.pixel_size = 0.01
	_etiqueta.outline_size = 8
	_etiqueta.no_depth_test = true
	_etiqueta.position = Vector3(0, 3.4, 0)
	_etiqueta.visible = false
	add_child(_etiqueta)
	casa = _pies()
	_gemido_t = _rng.randf_range(4.0, 14.0)


## ---------------------------------------------------------------- contrato de objetivo (armas)
func vivo() -> bool:
	return estado != Estado.MUERTO


func en_pie() -> bool:
	return estado != Estado.CAIDO and estado != Estado.MUERTO


func centro() -> Vector3:
	return (rig.P.UpperTorso as Node3D).global_position


const RoturaBloques := preload("res://scripts/zombis/rotura_bloques.gd")
var _piezas_rotas := {}
var _energia_local := {}


## Varios impactos próximos pueden abrir la misma zona del modelo.
func romper_bloques(pieza: String, punto: Vector3, direccion: Vector3, energia: float,
		sesgo_sangre := Vector3.ZERO, patron := Efectos.Patron.BALA) -> bool:
	if not rig.modelo.begins_with("zombi_") or not rig.P.has(pieza) or energia <= 0.0:
		return false
	var parte: Node3D = rig.P[pieza]
	var local := parte.to_local(punto)
	var ahora := Engine.get_physics_frames()
	var anterior: Dictionary = _energia_local.get(pieza, {})
	var total := energia
	if not anterior.is_empty() and ahora - int(anterior.cuadro) <= Engine.physics_ticks_per_second * 0.42:
		if local.distance_squared_to(anterior.local) < 0.29:
			total += float(anterior.energia)
	var umbral := 30.0 if "Torso" in pieza else (28.0 if pieza == "Head" else 26.0)
	if total < umbral:
		_energia_local[pieza] = {"energia": total, "cuadro": ahora, "local": local}
		return false
	_energia_local.erase(pieza)
	var rotura: RoturaBloques = _piezas_rotas.get(pieza)
	if rotura == null:
		rotura = RoturaBloques.new()
		if not rotura.preparar(rig.modelo, pieza):
			return false
	var salida := direccion.normalized()
	if salida.length_squared() < 0.01:
		salida = (parte.global_position - punto).normalized()
	if salida.length_squared() < 0.01:
		salida = -parte.global_basis.z.normalized()
	if not rotura.impacto(parte, punto, salida, total):
		return false
	_piezas_rotas[pieza] = rotura
	var eyeccion := (-salida + sesgo_sangre).normalized()
	var potencia := clampf(sqrt(total / 39.0), 0.85, 2.1)
	var duracion := 1.09 if "Torso" in pieza else (0.46 if pieza == "Head" else 0.73)
	var pulso := 0.12
	var apertura := 0.65
	if patron == Efectos.Patron.GOLPE:
		duracion *= 0.48
		pulso = 0.19
		apertura = 1.2
	elif patron == Efectos.Patron.CORTE:
		duracion *= 1.18
		pulso = 0.088
		apertura = 0.47
	Efectos.blood_at(self, punto, eyeccion, potencia, 1.2, apertura, patron, sesgo_sangre)
	Efectos.chorro(parte, local, parte.global_basis.inverse() * eyeccion, potencia, duracion, pulso)
	if total >= 48.0:
		Efectos.sonido(self, "Sever", punto, clampf(total / 180.0, 0.35, 0.70))
	return true


## Entrada opcional de las armas: conserva el punto exacto y separa balas de golpes/atropellos.
func recibir_disparo(cantidad: float, pieza: String, impulso: Vector3, punto: Vector3, energia_rotura := 0.0) -> bool:
	# La reacción visual pertenece al blanco. Las llamadas sin perfil de arma
	# también perforan, sin inferir la energía de rotura a partir del daño crítico.
	if cantidad > 0.0 and rig.P.has(pieza):
		var dir := impulso.normalized()
		if dir.is_zero_approx():
			dir = -global_basis.z
		if not romper_bloques(pieza, punto, dir, energia_rotura):
			Efectos.perforar(rig.P[pieza], punto, dir, clampf(sqrt(cantidad / 30.0), 0.45, 1.65), pieza)
	_bala = {"pieza": pieza, "punto_local": ImpactoBalistico.punto_local(rig, pieza, punto)}
	if _ragdoll != null and is_instance_valid(_ragdoll):
		_ragdoll.disparo(pieza, impulso, punto)
	elif vivo():
		_reaccion_balas.registrar(rig, pieza, impulso, punto)
	var muerto := recibir_danio(cantidad, pieza, impulso)
	_bala = {}
	if not muerto and en_pie() and cantidad >= 8.0:
		# Un disparo a la extremidad corta el ataque. La herida en la pierna
		# deja al blanco inestable para un golpe posterior.
		var pierna := "Leg" in pieza or "Foot" in pieza
		if pierna or "Arm" in pieza or "Hand" in pieza:
			empujar(Rbx.flat(impulso).normalized() * 2.5, 0.55 if pierna else 0.38)
			if pierna and ceder_equilibrio(clampf(cantidad / 40.0, 0.25, 0.65), false):
				derribar(impulso, 1.5)
	return muerto


var _danio_pierna := 0.0
var _danio_brazo := 0.0
var _trauma_cortes := {}


const UMBRAL_CUELLO := 110.0
var _trauma_cuello := 0.0
var _ultimo_trauma_cuello := -10.0


func trauma_cortante(pieza: String, energia: float, direccion: Vector3, punto: Vector3) -> void:
	if pieza == "Head":
		# La lesión de la cabeza y la rotura del cuello son daños distintos.
		var cabeza: Node3D = rig.P.Head
		var cuello: RigPersonaje.Motor = rig.M.Neck
		var local := cabeza.to_local(punto) - cuello.c1.origin
		if absf(local.y) > 0.23 or absf(local.x) > 0.37 or absf(local.z) > 0.47:
			return
		_trauma_cuello *= exp(-maxf(0.0, reloj - _ultimo_trauma_cuello) * 2.2)
		_trauma_cuello += energia
		_ultimo_trauma_cuello = reloj
		if _trauma_cuello >= UMBRAL_CUELLO:
			separar_extremidad(pieza, direccion)
		return

	var acumulado := float(_trauma_cortes.get(pieza, 0.0)) + energia
	_trauma_cortes[pieza] = acumulado
	var umbral := 90.0 if pieza in ["UpperTorso", "LowerTorso"] else 48.0
	if acumulado >= umbral:
		separar_extremidad(pieza, direccion)


func separar_extremidad(pieza: String, direccion: Vector3) -> void:
	if not vivo() and is_instance_valid(_ragdoll):
		_ragdoll.separar(pieza, direccion)


func recibir_danio(cantidad: float, pieza: String, impulso: Vector3, efecto_aplicado := false) -> bool:
	# Contactos sin una posición detallada, por ejemplo una caída contra una pared.
	if not efecto_aplicado and _bala.is_empty() and cantidad >= 5.0 and rig.P.has(pieza) and not impulso.is_zero_approx():
		var parte: Node3D = rig.P[pieza]
		var salida := -impulso.normalized()
		var normal := parte.global_basis.inverse() * salida
		var local := normal * Vector3(parte.get_meta("size")) * 0.5
		var intensidad := clampf(sqrt(cantidad / 30.0), 0.45, 1.45)
		Efectos.blood_at(self, parte.to_global(local), salida, intensidad, 1.0, 1.1, Efectos.Patron.GOLPE)
		Efectos.chorro(parte, local, normal, intensidad, 0.32, 0.17)
	if _bala.is_empty() and _ragdoll != null and is_instance_valid(_ragdoll):
		# en el suelo (o muerto): el golpe sacude el cuerpo
		_ragdoll.golpe(pieza, impulso * 0.15)
	if not vivo():
		return false
	_impulso_golpe = impulso
	_pieza_golpe = pieza
	var pierna := "Leg" in pieza or "Foot" in pieza
	if pierna:
		_danio_pierna = minf(_danio_pierna + cantidad, 75.0)
	elif "Arm" in pieza or "Hand" in pieza:
		_danio_brazo = minf(_danio_brazo + cantidad, 70.0)
	health = maxf(0.0, health - cantidad)
	var dir := Rbx.flat(impulso)
	dir = dir.normalized() if dir.length() > 0.01 else -global_transform.basis.z
	if _bala.is_empty():
		var k := clampf(cantidad / 30.0, 0.3, 1.6)
		var d_loc := Rbx.vec_to_obj(global_transform, dir)
		S.hitPitch.impulse(d_loc.z * 3.5 * k)
		S.hitYaw.impulse(-d_loc.x * 3.0 * k)
		S.hitRoll.impulse(d_loc.x * 2.0 * k)
		S.hitHead.impulse((d_loc.z * 4.5 if pieza != "Head" else 9.0) * k)
	if health <= 0.0:
		_morir(dir)
		return true
	if cantidad > 0.0:
		_vocalizar("ZDolor", -3.0)
	if pierna and cantidad >= 32.0 and en_pie():
		derribar(impulso, 2.0)
	# nota de qué lado le han dado (y, si lo tiene cerca o ya lo había notado, quién ha sido)
	_notar_golpe(impulso)
	if en_pie():
		_empuje += dir * (minf(impulso.length() * 0.1, 6.0) if _bala.is_empty() else 0.0)
		_tambaleo_hasta = maxf(_tambaleo_hasta, reloj + 0.25)
	return false


## El equilibrio se recupera si el jugador rompe la cadena de contactos.
func ceder_equilibrio(carga: float, contra: bool) -> bool:
	_presion_cc = maxf(0.0, _presion_cc - maxf(0.0, reloj - _ultimo_cc - 0.80) * 0.92)
	_ultimo_cc = reloj
	_presion_cc += carga
	if contra or _presion_cc >= 1.0:
		_presion_cc = 0.0
		return true
	return false


func empujar(vel: Vector3, dur: float) -> void:
	if not en_pie():
		return
	_empuje += Rbx.flat(vel)
	_tambaleo_hasta = maxf(_tambaleo_hasta, reloj + dur)
	if estado == Estado.ATACAR and not _golpe_hecho:
		_golpe_hecho = true
		_cambiar(Estado.PERSEGUIR)
	_reaccion_t = reloj
	_reaccion_cc = Rbx.flat(vel).limit_length(24.0) / 24.0
	if vel.length_squared() >= 100.0:
		_choque_hasta = reloj + 0.46
		_retroceso_cc = Rbx.flat(vel).normalized()
	# (2026-11-08, Claude de KangooG: combate cuerpo a cuerpo) el cuerpo se echa hacia atrás según lo fuerte que le
	# empujan, con los mismos muelles que al recibir un golpe
	var f := Rbx.flat(vel)
	if f.length() > 0.5:
		var d_loc := Rbx.vec_to_obj(global_transform, f.normalized())
		var k := clampf(f.length() / 10.0, 0.2, 2.2)
		S.hitPitch.impulse(d_loc.z * 3.0 * k)
		S.hitRoll.impulse(d_loc.x * 1.5 * k)
		S.hitHead.impulse(d_loc.z * 3.5 * k)


## (2026-11-08, Claude de KangooG: combate cuerpo a cuerpo, opcional en el contrato de objetivo) un golpe del jugador
## con la mano, el pie o el arma: la pieza golpeada se hunde (la cabeza da un latigazo, al pecho se echa atrás, a la
## barriga se dobla, a las piernas se tuerce). fuerza = Δv del golpe (studs/s, ~5 flojo, ~16 fuerte)
func reaccion_golpe(pieza: String, dir: Vector3, fuerza: float) -> void:
	if not en_pie():
		return # (en el suelo lo sacude el ragdoll)
	var f := Rbx.flat(dir)
	f = f.normalized() if f.length() > 0.01 else -global_transform.basis.z
	var d_loc := Rbx.vec_to_obj(global_transform, f)
	var k := clampf(fuerza / 10.0, 0.2, 2.0)
	match pieza:
		"Head":
			S.hitHead.impulse(d_loc.z * 8.0 * k)
			S.hitYaw.impulse(-d_loc.x * 3.0 * k)
			S.hitPitch.impulse(d_loc.z * 1.0 * k)
		"UpperTorso":
			S.hitPitch.impulse(d_loc.z * 3.5 * k)
			S.hitHead.impulse(-d_loc.z * 2.5 * k) # (la cabeza se queda atrás: latigazo hacia delante)
			S.hitRoll.impulse(d_loc.x * 1.5 * k)
		"LowerTorso":
			S.hitPitch.impulse(-d_loc.z * 0.8 * k) # (se dobla un poco sobre la barriga: la cabeza va hacia delante)
			S.hitHead.impulse(-d_loc.z * 3.5 * k)
		_:
			S.hitRoll.impulse((1.0 if "Left" in pieza else -1.0) * 2.5 * k)
			S.hitYaw.impulse((1.0 if "Left" in pieza else -1.0) * 2.0 * k)
			S.hitPitch.impulse(-d_loc.z * 1.2 * k)


func derribar(impulso: Vector3, dur: float) -> void:
	if not en_pie():
		return
	_presion_cc = 0.0
	_impulso_golpe = impulso
	_caer(Rbx.flat(impulso), dur)
	_cambiar(Estado.CAIDO)


## ---------------------------------------------------------------- oído
## Lo llama Ruido.emitir para cada ruido del mundo (ver scripts/ruido/ruido.gd)
func oir(ev: Ruido.Evento) -> void:
	if sordos or estado == Estado.MUERTO:
		return
	var oreja := global_position + Vector3(0, 1.9, 0)
	var excluir: Array[RID] = [get_rid()]
	var r := Ruido.radio_percibido(ev, oreja, get_world_3d(), excluir, oido)
	var d := oreja.distance_to(ev.posicion)
	if d > r:
		return
	var fuerza := (1.0 - d / r) * Ruido.peso(ev.tipo)
	var del_jugador := ev.fuente != null and ev.fuente.is_in_group("jugador")
	if not del_jugador and (ev.tipo == Ruido.DISTRACCION or ev.tipo == Ruido.IMPACTO):
		_oir_distraccion(ev.posicion, maxf(fuerza, 0.05))
		return
	_percibir(ev.posicion, maxf(fuerza, 0.05), del_jugador)


## Distracción o impacto sin fuente: no abandona al jugador si lo está viendo.
## Sin LOS vigente puede atraer; el spam en la misma zona pierde peso.
func _oir_distraccion(pos: Vector3, fuerza: float) -> void:
	if estado == Estado.MUERTO or estado == Estado.CAIDO:
		return
	if _visto:
		return
	if estado != Estado.DEAMBULAR and estado != Estado.INVESTIGAR \
			and estado != Estado.BUSCAR and estado != Estado.PERSEGUIR:
		return
	var efectiva := _habituar_distraccion(pos, fuerza)
	if efectiva < float(C.ZOMBI.DistraccionIgnorar):
		return
	if efectiva < float(C.ZOMBI.DistraccionFuerzaMin):
		_mirada_breve = true
		_mirada_pos = pos
		_reaccion_hasta = reloj + 0.38
		return
	var anterior := pista
	_percibir(pos, efectiva, false)
	if pista == anterior:
		return
	var dz := _director()
	if dz != null:
		dz.notar_distraccion(self, pos, efectiva)


func _habituar_distraccion(pos: Vector3, fuerza: float) -> float:
	if reloj - _dist_t > float(C.ZOMBI.DistraccionCalma):
		_dist_hab = 0
	elif _dist_zona.distance_to(pos) > float(C.ZOMBI.DistraccionZona) \
			or reloj - _dist_t > float(C.ZOMBI.DistraccionVentana):
		_dist_hab = 0
	else:
		_dist_hab += 1
	_dist_zona = pos
	_dist_t = reloj
	if _dist_hab <= 0:
		return fuerza
	return fuerza * pow(float(C.ZOMBI.DistraccionDecae), float(_dist_hab))


## algo le ha llamado la atención en pos (fuerza 0..1)
func _percibir(pos: Vector3, fuerza: float, del_jugador: bool) -> void:
	if estado == Estado.MUERTO:
		return
	alerta = clampf(maxf(alerta, fuerza) + 0.15 * fuerza, 0.0, 1.0)
	# ¿cambia de pista? lo nuevo manda si es al menos parecido a lo que recuerda (que se va olvidando);
	# un ruido nuevo del jugador siempre actualiza el rastro del jugador
	var actual := 0.0
	if pista != null:
		actual = pista.fuerza * exp(-(reloj - pista.t) / 4.0)
	if pista == null or fuerza >= actual * 0.6 or (del_jugador and pista.del_jugador):
		# (un ruido fuerte del entorno, como una bala contra una pared, puede distraerle del jugador)
		pista = Pista.new(pos, reloj, fuerza, del_jugador)
		if estado == Estado.INVESTIGAR or estado == Estado.PERSEGUIR:
			var meta := pos
			if del_jugador and _visto and estado == Estado.PERSEGUIR and reloj - _ultima_vista_t < 0.15:
				meta = _interceptar(_ultima_vista_pos, _ultima_vista_vel)
			_ir_a_si_cambia(meta)
	if estado == Estado.DEAMBULAR or estado == Estado.BUSCAR:
		_cambiar(Estado.INVESTIGAR)
	if estado == Estado.INVESTIGAR and _toca_perseguir():
		_cambiar(Estado.PERSEGUIR)


## El rastro permanece en la posición observada. Solo el destino de navegación
## anticipa la trayectoria. Cerca del jugador todos convergen para atacar.
func _interceptar(pos: Vector3, velocidad: Vector3) -> Vector3:
	var delta := Rbx.flat(pos - global_position)
	var distancia := delta.length()
	var peso := smoothstep(4.0, 13.0, distancia)
	if peso <= 0.0:
		return pos
	var avance := Rbx.flat(velocidad).limit_length(14.0) * minf(0.48, distancia * 0.024)
	var eje := delta.normalized()
	if avance.length_squared() > 0.25:
		eje = avance.normalized()
	var extra := Vector3.ZERO
	if rol_corte and avance.length_squared() > 0.25:
		extra = eje * float(C.ZOMBI.JauriaCorte)
	var lado := eje.cross(Vector3.UP) * float(flanco)
	var meta := pos + (avance + extra + lado * 3.8) * peso
	# No dirigir la pinza al otro lado de una fachada ni a otra planta.
	if meta.distance_squared_to(pos) < 0.04:
		return pos
	var consulta := PhysicsRayQueryParameters3D.create(pos, meta, 1)
	if not get_world_3d().direct_space_state.intersect_ray(consulta).is_empty():
		return pos
	var piso := _punto_navegable(meta - Vector3.UP * CENTRO)
	return piso if absf(piso.y + CENTRO - pos.y) < 1.5 and Rbx.flat(piso - meta).length() < 1.6 else pos


func _toca_perseguir() -> bool:
	return pista != null and pista.del_jugador and reloj - pista.t < float(C.ZOMBI.PerseguirMemoria) \
		and alerta >= float(C.ZOMBI.PerseguirAlerta)


## Le han hecho daño. El golpe le dice DE QUÉ LADO vino (el impulso lleva la dirección de la bala o del arma), no
## dónde está quien lo hizo. Solo sabe quién ha sido si lo tiene cerca (HeridaCerca: cuerpo a cuerpo, a quemarropa),
## si le está viendo o si le acaba de oír (el estampido llega antes que la bala). Si no, va a mirar HeridaRastro
## studs hacia donde vino el golpe: un disparo lejano y sin oír lo enfurece y lo acerca, pero no te delata.
func _notar_golpe(impulso: Vector3) -> void:
	var j := _jugador()
	if j == null or estado == Estado.MUERTO:
		return
	# _visto persiste brevemente tras una oclusión. Solo una percepción actual
	# permite leer la posición en vivo, incluso a corta distancia.
	var cerca := _dist_h(j.global_position) <= float(C.ZOMBI.HeridaCerca) and absf(j.global_position.y - global_position.y) < 8.0
	if (_visto and not ciegos and _cuanto_ve() > 0.0) or (cerca and _alcanzable(j)):
		_percibir(j.global_position, 1.0, true)
		if en_pie():
			var de_cerca := -Rbx.flat(impulso)
			if de_cerca.length() > 0.01:
				_alertar_herida_cercana(de_cerca.normalized())
		return
	if pista != null and pista.del_jugador and reloj - pista.t < float(C.ZOMBI.PerseguirMemoria):
		# ya sabía dónde estaba (lo acaba de oír o de ver): el golpe solo lo enfurece
		_percibir(pista.pos, 1.0, true)
		if en_pie():
			var de_rastro := -Rbx.flat(impulso)
			if de_rastro.length() > 0.01:
				_alertar_herida_cercana(de_rastro.normalized())
		return
	var de := -Rbx.flat(impulso)
	if de.length() < 0.01:
		_percibir(_pies(), 1.0, false) # ni idea de dónde vino: mira a su alrededor
		return
	de = de.normalized()
	_busqueda_dir = de
	var repetida := _herida_lejana and (estado == Estado.INVESTIGAR or estado == Estado.BUSCAR)
	var dist := float(C.ZOMBI.HeridaRastro)
	if repetida:
		_herida_golpes += 1
		dist *= float(C.ZOMBI.HeridaRepetida)
	else:
		_herida_golpes = 1
	_herida_lejana = true
	_percibir(_punto_avance_herida(de, dist), 1.0, false)
	if repetida and estado == Estado.BUSCAR:
		_preparar_busqueda()
	if en_pie():
		_alertar_herida_cercana(de)


## La aproximación por detrás exige avanzar agachado y sin haber alertado al objetivo.
func espalda_expuesta(j: Node3D) -> bool:
	if not j is Jugador or j.stance != 1 or alerta >= 0.3 or not en_pie():
		return false
	var hacia := Rbx.flat(j.global_position - global_position)
	return hacia.normalized().dot(Rbx.look(global_transform)) < -0.60


func _sentir_contacto() -> void:
	var j := _jugador()
	if j == null or float(j.get("health")) <= 0.0:
		return
	var distancia := _dist_h(j.global_position)
	if distancia >= float(C.ZOMBI.Contacto) or (distancia > 1.85 and espalda_expuesta(j)):
		return
	if absf(j.global_position.y - global_position.y) < 4.0 \
			and _alcanzable(j):
		_percibir(j.global_position, 1.0, true)


var _consulta_visibilidad := PhysicsRayQueryParameters3D.new()


func _rayo_visibilidad(ojos: Vector3, excluir: Array[RID]) -> PhysicsRayQueryParameters3D:
	var q := _consulta_visibilidad
	q.from = ojos
	q.collision_mask = 1
	q.exclude = excluir
	return q


## ¿hay camino libre para las manos (y la nariz) hasta el jugador? Los mismos rayos que la vista (cabeza, pecho y
## cadera, contra el escenario, capa 1): con una pared en medio ni lo nota por contacto ni le puede pegar; por
## encima de una barrera baja sí (basta con que una de las tres partes quede a tiro).
## (2026-11-10: antes se miraba solo la distancia y pegaba a través de paredes de menos de ~2 studs)
func _alcanzable(j: Node3D) -> bool:
	var ojos := global_position + Vector3(0, 2.0, 0)
	if j.get("rig") == null:
		# blanco sin muñeco: un solo rayo a su centro
		var q := _rayo_visibilidad(ojos, _no_tapan(j))
		q.to = j.global_position
		return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return _fraccion_visible(j, ojos, false) > 0.0


## cuerpos que no cuentan como pared entre el zombi y el jugador: los de los dos y la moto que conduce (la moto
## está en la capa 1 y taparía a su propio piloto; una moto aparcada sí tapa)
func _no_tapan(j: Node3D) -> Array[RID]:
	var excluir: Array[RID] = [get_rid()]
	if j is CollisionObject3D:
		excluir.append((j as CollisionObject3D).get_rid())
	var m = j.get("moto")
	if m is CollisionObject3D and is_instance_valid(m):
		excluir.append((m as CollisionObject3D).get_rid())
	return excluir


## ---------------------------------------------------------------- vista (v1)
## Cada "VistaIntervalo" s mira si ve al jugador. Lo que ve llena la SOSPECHA (0..1): más deprisa cuanto más
## cerca, más en el centro de la vista, más se mueva el jugador y más alerta esté el zombi. Con la sospecha
## a medias "le parece ver algo" y se acerca a mirar; llena, le ha visto y le persigue sabiendo dónde está.
## Si le pierde de vista, va a donde estaría el jugador si siguió igual (anticipa) y luego le busca.
func _paso_vista() -> void:
	if reloj < _vista_t:
		return
	var intervalo := float(C.ZOMBI.VistaIntervalo)
	_vista_t = reloj + intervalo
	var ve := 0.0 if ciegos else _cuanto_ve()
	if ve > 0.0:
		sospecha = minf(1.0, sospecha + ve * intervalo)
	else:
		sospecha = maxf(0.0, sospecha - float(C.ZOMBI.VistaOlvido) * intervalo)
	var j := _jugador()
	if ve > 0.0 and sospecha >= 1.0:
		# le ha visto: sabe dónde está y hacia dónde va
		var acaba_de_ver := not _visto
		_visto = true
		_ultima_vista_t = reloj
		_ultima_vista_pos = j.global_position
		_ultima_vista_vel = j.get("vel_real")
		_percibir(j.global_position, 1.0, true)
		if acaba_de_ver or reloj - _jauria_emit_t >= float(C.ZOMBI.JauriaEnfriamiento):
			_emitir_vista_jauria(false)
	elif _visto and reloj - _ultima_vista_t > 0.4:
		_emitir_vista_jauria(true)
		_perder_vista()
	elif ve > 0.0 and sospecha >= float(C.ZOMBI.VistaSospecha) and reloj - _vislumbre_t > 0.5:
		_vislumbre_t = reloj
		_vislumbrar(j.global_position)


## sospecha por segundo que le da lo que ve ahora mismo (0 = no ve al jugador)
func _cuanto_ve() -> float:
	var j := _jugador()
	if j == null or float(j.get("health")) <= 0.0:
		return 0.0
	# de pie, agachado o tumbado: hasta dónde se le ve y cuánto se le nota alrededor (ZConfig.STANCE)
	var postura: Dictionary = C.STANCE[clampi(int(j.get("stance")), 0, 2)]
	var ojos := global_position + Vector3(0, 2.0, 0)
	var hacia := j.global_position - ojos
	var d := hacia.length()
	# Luz cacheada una vez por tick: de día se ve más lejos y la sospecha sube antes.
	# La periférica y el contacto a quemarropa no se recortan.
	var luz := ExposicionLuz.factor_jugador(self)
	var k_alcance := lerpf(float(C.ZOMBI.VistaLuzPisoAlcance), 1.0, clampf(luz, 0.0, 1.0))
	var k_rapidez := lerpf(float(C.ZOMBI.VistaLuzPisoRapidez), 1.0, clampf(luz, 0.0, 1.0))
	var alcance_base := float(C.ZOMBI.VistaAlcance) * float(postura.Sight) * (1.0 + 0.3 * alerta)
	var alcance := alcance_base * k_alcance
	var periferica := float(C.ZOMBI.VistaPeriferica) * float(postura.Near)
	if d > maxf(alcance, periferica):
		return 0.0
	var plano := Rbx.flat(hacia)
	var ang := rad_to_deg(Rbx.flat(Rbx.look(global_transform)).angle_to(plano)) if plano.length() > 0.05 else 0.0
	var en_cono := ang <= float(C.ZOMBI.VistaAngulo) and d <= alcance
	if not en_cono and d > periferica:
		return 0.0
	var fraccion_visible := _fraccion_visible(j, ojos, true)
	if fraccion_visible <= 0.0:
		return 0.0
	# La distancia del cono usa el alcance ya recortado por la luz. La periférica
	# conserva el alcance de siempre, para que su rapidez no cambie de noche.
	var alcance_dist := alcance if en_cono else alcance_base
	var k_dist := 0.3 + 1.4 * clampf(1.0 - d / maxf(alcance_dist, 0.1), 0.0, 1.0)
	var k_ang := (0.6 + 0.4 * (1.0 - ang / float(C.ZOMBI.VistaAngulo))) if en_cono else 0.5
	var rapidez_j := Rbx.flat(j.get("vel_real")).length()
	var k_mov := 0.7 if rapidez_j < 0.5 else 1.0 + minf(rapidez_j / 14.0, 1.0) * 0.8 # quieto se ve menos
	var visto := float(C.ZOMBI.VistaRapidez) * fraccion_visible * k_dist * k_ang * k_mov * (1.0 + 0.8 * alerta)
	# La luz frena solo el cono. Periférica y contacto conservan su rapidez de siempre.
	if en_cono:
		return visto * k_rapidez
	return visto


## parte del jugador a la vista (0..1): rayos a su cabeza, pecho y cadera (las piezas reales del muñeco, así
## agachado o tumbado están más bajas). Tapa el escenario (capa 1); los cuerpos de los dos (y la moto que
## conduce el jugador) no cuentan. Con cuerpos=true, otro zombi vivo de pie también reduce la fracción.
func _fraccion_visible(j: Node3D, ojos: Vector3, cuerpos := true) -> float:
	var r = j.get("rig")
	if r == null:
		return 0.0
	var piezas: Dictionary = r.P
	var q := _rayo_visibilidad(ojos, _no_tapan(j))
	var espacio := get_world_3d().direct_space_state
	var vistas := 0
	for n in ["Head", "UpperTorso", "LowerTorso"]:
		var nd: Node3D = piezas.get(n)
		if nd == null:
			continue
		q.to = nd.global_position
		if espacio.intersect_ray(q).is_empty() and not (cuerpos and _zombi_tapa(ojos, nd.global_position)):
			vistas += 1
	return vistas / 3.0


## Otro zombi vivo de pie entre los ojos y el punto. El propio, el jugador, la moto y los maniquíes no tapan.
func _zombi_tapa(ojos: Vector3, destino: Vector3) -> bool:
	var espacio := get_world_3d().direct_space_state
	var excluir: Array[RID] = [get_rid()]
	var j := _jugador()
	if j is CollisionObject3D:
		excluir.append((j as CollisionObject3D).get_rid())
	var m = j.get("moto") if j != null else null
	if m is CollisionObject3D and is_instance_valid(m):
		excluir.append((m as CollisionObject3D).get_rid())
	for _intento in 4:
		var q := PhysicsRayQueryParameters3D.create(ojos, destino, 4)
		q.exclude = excluir
		var hit := espacio.intersect_ray(q)
		if hit.is_empty():
			return false
		var col = hit.get("collider")
		if col is Zombi:
			var otro := col as Zombi
			if otro != self and otro.vivo() and otro.en_pie():
				return true
		excluir.append(hit.rid)
	return false


## le parece haber visto algo: va a mirar, sin saber todavía que es el jugador (no le persigue)
func _vislumbrar(pos: Vector3) -> void:
	if estado == Estado.PERSEGUIR or estado == Estado.ATACAR:
		return
	alerta = maxf(alerta, 0.3)
	var actual := pista.fuerza * exp(-(reloj - pista.t) / 4.0) if pista != null else 0.0
	if pista == null or 0.3 >= actual * 0.6:
		pista = Pista.new(pos, reloj, 0.3, false)
		if estado == Estado.INVESTIGAR:
			_ir_a_si_cambia(pos)
	if estado == Estado.DEAMBULAR or estado == Estado.BUSCAR:
		_cambiar(Estado.INVESTIGAR)


## le ha perdido de vista: va a donde ESTARÍA el jugador si siguió igual (anticipa) y luego le busca por allí
func _perder_vista() -> void:
	_visto = false
	_herida_lejana = false
	var v := Rbx.flat(_ultima_vista_vel)
	var destino := _ultima_vista_pos
	_busqueda_dir = Vector3.ZERO
	if v.length() > 1.0:
		_busqueda_dir = v.normalized()
		destino += _busqueda_dir * minf(v.length() * float(C.ZOMBI.Anticipar), 12.0)
	elif Rbx.flat(destino - global_position).length() > 0.1:
		_busqueda_dir = Rbx.flat(destino - global_position).normalized()
	# Si la última huida queda detrás de una pared, rodea la esquina o el hueco; no lee al jugador.
	destino = _punto_tras_occlusion(destino, _busqueda_dir)
	destino = _punto_navegable(destino)
	pista = Pista.new(destino, reloj, 1.0, true)
	pista.visual = true
	if estado == Estado.PERSEGUIR or estado == Estado.INVESTIGAR:
		_ir_a(destino)
	var dz_perdida := _director()
	if dz_perdida != null:
		dz_perdida.notar_perdida_vista(self)


## ---------------------------------------------------------------- cerebro (paso de física)
func _physics_process(dt: float) -> void:
	reloj += dt
	_caducar_aviso_jauria()
	if _fuera_del_mundo():
		return
	if estado == Estado.MUERTO:
		_paso_caida(dt)
		if reloj - _muerte_t > float(C.ZOMBI.Cadaver):
			queue_free()
		return
	if estado == Estado.CAIDO:
		_paso_caida(dt)
		return
	alerta = maxf(0.0, alerta - float(C.ZOMBI.AlertaDecae) * dt)
	if _dist_hab > 0 and reloj - _dist_t > float(C.ZOMBI.DistraccionCalma):
		_dist_hab = 0
	if _mirada_breve and reloj < _reaccion_hasta:
		_mirar_hacia(_mirada_pos, float(C.ZOMBI.Giro) * 1.5)
	elif _mirada_breve:
		_mirada_breve = false
	if not sordos:
		_sentir_contacto()
	_paso_vista()
	_dir = Vector3.ZERO
	_vel = 0.0
	match estado:
		Estado.DEAMBULAR:
			_paso_deambular()
		Estado.INVESTIGAR:
			_paso_investigar()
		Estado.PERSEGUIR:
			_paso_perseguir()
		Estado.BUSCAR:
			_paso_buscar()
		Estado.ATACAR:
			_paso_atacar()
	_mover(dt)


## FONDO DEL MUNDO (2026-11-10): si se cae del mapa (él o su cuerpo en ragdoll) por debajo de ZConfig.WORLD.FondoMundo
## desaparece, en vez de caer para siempre. Cuenta como muerto para quien escucha "murio" (el director lo repone).
func _fuera_del_mundo() -> bool:
	var y := global_position.y
	# en el suelo manda el cuerpo del ragdoll (el nodo se queda donde cayó); mientras se levanta (mezcla) el
	# ragdoll ya no tiene cuerpos y vuelve a mandar el nodo
	if _ragdoll != null and is_instance_valid(_ragdoll) and _sale_ragdoll_t < 0.0 and _ragdoll.cuerpos.has("LowerTorso"):
		y = _ragdoll.pelvis().y
	if y >= float(C.WORLD.FondoMundo):
		return false
	if estado != Estado.MUERTO:
		estado = Estado.MUERTO
		remove_from_group(Ruido.GRUPO)
		murio.emit(self)
	set_physics_process(false)
	queue_free()
	return true


func _cambiar(nuevo: Estado) -> void:
	if nuevo == estado:
		return
	var antes := estado
	estado = nuevo
	if nuevo == Estado.ATACAR:
		_vocalizar("ZAtaque", -2.0)
		_ataque_animado = (_ataque_animado + 1) % (2 * Variaciones.ESTILOS.size())
	_estado_t = reloj
	_atascos = 0
	_rodeos = 0
	_desvio = null
	_progreso_t = reloj
	_progreso_pos = global_position
	match nuevo:
		Estado.DEAMBULAR:
			_destino = null
			casa = _pies()
			_pausa_hasta = reloj + _rng.randf_range(1.0, 4.0)
			_busqueda.clear()
			_busqueda_dir = Vector3.ZERO
			_barrido_dirs.clear()
			_herida_lejana = false
			_herida_golpes = 0
			rol_corte = false
			rol_vigia = false
			_jauria_por_aviso = false
			var dz_libre := _director()
			if dz_libre:
				dz_libre.liberar_busqueda(self)
		Estado.INVESTIGAR, Estado.PERSEGUIR:
			if pista != null:
				_ir_a(pista.pos)
			# estando tranquilo, primero se gira hacia lo que ha oído o visto (da un respiro al jugador)
			if antes == Estado.DEAMBULAR:
				_reaccion_hasta = reloj + float(C.ZOMBI.Reaccion)
			if nuevo == Estado.PERSEGUIR and antes != Estado.ATACAR:
				_grunir(true)
		Estado.BUSCAR:
			_destino = null
			_vocalizar("ZBusca", -7.0)
			_preparar_busqueda()
		Estado.ATACAR:
			_destino = null
			_golpe_hecho = false
			_eje_ataque = Vector3.ZERO
	estado_cambiado.emit(nuevo)


func _paso_deambular() -> void:
	# de vez en cuando gime (no hace ruido para los demás: solo ambiente)
	if reloj > _gemido_t:
		_gemido_t = reloj + _rng.randf_range(10.0, 25.0)
		_grunir(false)
	if not deambula:
		return
	if _destino == null:
		if reloj < _pausa_hasta:
			return
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * float(C.ZOMBI.Deambular)
		_ir_a(_punto_navegable(casa + Vector3(cos(a) * r, 0, sin(a) * r)))
	if _llegado(2.0) or _atascado() or reloj - _estado_t > 30.0:
		_destino = null
		_estado_t = reloj
		_pausa_hasta = reloj + _rng.randf_range(2.0, 6.0)
		return
	_seguir_camino(float(C.ZOMBI.Andar) * 0.75)


func _paso_investigar() -> void:
	if _quiere_atacar():
		_cambiar(Estado.ATACAR)
		return
	if _toca_perseguir():
		_cambiar(Estado.PERSEGUIR)
		return
	if _reaccionando():
		return
	if _destino == null or _llegado(2.5) or (_atascado() and not _rodear()):
		_cambiar(Estado.BUSCAR)
		return
	# cuanto más alerta, más prisa
	var k := clampf(alerta / float(C.ZOMBI.PerseguirAlerta), 0.0, 1.0)
	_seguir_camino(lerpf(float(C.ZOMBI.Andar), float(C.ZOMBI.Trotar), k))


func _paso_perseguir() -> void:
	if _quiere_atacar():
		_cambiar(Estado.ATACAR)
		return
	# hace rato que no oye al jugador: va (más despacio) a donde lo oyó por última vez
	if pista == null or reloj - pista.t > float(C.ZOMBI.PerseguirMemoria):
		_cambiar(Estado.INVESTIGAR)
		return
	if _reaccionando():
		return
	if _destino == null or _llegado(1.5) or (_atascado() and not _rodear()):
		# está donde lo oyó y no hay nada nuevo: mira alrededor
		if reloj - pista.t > 0.8:
			_cambiar(Estado.BUSCAR)
		return
	_seguir_camino(float(C.ZOMBI.Correr))


## Registra la zona. Si buscaba al jugador, recorre varios sitios cercanos (el primero, hacia donde creía que
## iba) y en cada uno mira alrededor; si solo era un ruido cualquiera, mira alrededor un rato y se va.
func _paso_buscar() -> void:
	if reloj - _estado_t > _buscar_limite:
		_cambiar(Estado.DEAMBULAR)
		return
	if reloj < _mirar_hasta or (_destino == null and _busqueda.is_empty()):
		_paso_barrido()
		if _destino == null and _busqueda.is_empty() and reloj >= _mirar_hasta \
				and reloj - _estado_t > float(C.ZOMBI.Buscar):
			_cambiar(Estado.DEAMBULAR) # ya lo ha registrado todo
		return
	if _destino == null:
		_ir_a(_busqueda.pop_front())
	if _llegado(2.0) or (_atascado() and not _rodear()):
		var dz_marca := _director()
		if dz_marca != null and _destino != null:
			dz_marca.marcar_busqueda_hecha(self, _destino as Vector3)
		_destino = null
		_iniciar_barrido()
		return
	_seguir_camino(float(C.ZOMBI.Andar) * 1.15)



## sitios a registrar: al buscar al jugador, BuscarPuntos sitios alrededor de donde le perdió
func _preparar_busqueda() -> void:
	_busqueda.clear()
	_iniciar_barrido()
	_buscar_limite = float(C.ZOMBI.Buscar)
	if pista == null:
		return
	if not pista.del_jugador:
		if _herida_lejana:
			_preparar_busqueda_herida()
		return
	if rol_vigia:
		_buscar_limite = float(C.ZOMBI.ContencionTiempo)
		return
	_buscar_limite = float(C.ZOMBI.BuscarTiempo)
	var base := pista.pos
	var dir := _busqueda_dir
	if dir.length() < 0.1:
		# no sabe hacia dónde iba: supone que se alejaba de él
		dir = Rbx.flat(base - global_position)
		dir = dir.normalized() if dir.length() > 0.1 else Vector3(sin(_var), 0, cos(_var))
	var dz := _director()
	if dz:
		# Una asignación vacía significa que el grupo ya cubre el sector.
		_busqueda = dz.asignar_busqueda(self, base, dir, int(C.ZOMBI.BuscarPuntos))
		return
	var radio := float(C.ZOMBI.BuscarRadio)
	for p in candidatos_busqueda_tactica(base, dir):
		if _busqueda.size() >= int(C.ZOMBI.BuscarPuntos):
			break
		if ruta_busqueda_ok(p):
			_busqueda.append(p)
	for i in int(C.ZOMBI.BuscarPuntos):
		if _busqueda.size() >= int(C.ZOMBI.BuscarPuntos):
			break
		# el primero, hacia donde iba; los demás, a un lado y a otro y algo más lejos
		var ang := 0.0 if i == 0 else _rng.randf_range(0.6, 1.6) * (1.0 if i % 2 == 1 else -1.0)
		var dist := radio * (0.5 if i == 0 else _rng.randf_range(0.6, 1.0))
		var cand := _punto_navegable(base + dir.rotated(Vector3.UP, ang) * dist)
		if ruta_busqueda_ok(cand):
			_busqueda.append(cand)


## Búsqueda corta en el sector de donde vino un golpe lejano. No usa la posición del jugador.
func _preparar_busqueda_herida() -> void:
	_buscar_limite = float(C.ZOMBI.HeridaBuscarTiempo)
	var base := pista.pos if pista != null else _pies()
	var dir := _busqueda_dir
	if dir.length() < 0.1:
		dir = Rbx.flat(base - global_position)
		dir = dir.normalized() if dir.length() > 0.1 else Vector3(sin(_var), 0, cos(_var))
	var n := int(C.ZOMBI.HeridaBuscarPuntos)
	if _herida_golpes > 1:
		n = mini(n + 1, 4)
	var dz := _director()
	if dz:
		_busqueda = dz.asignar_busqueda(self, base, dir, n)
		return
	var radio := float(C.ZOMBI.BuscarRadio) * (1.15 if _herida_golpes > 1 else 0.85)
	for i in n:
		var ang := 0.0 if i == 0 else (0.55 + 0.25 * float(i)) * (1.0 if i % 2 == 1 else -1.0)
		var dist := radio * (0.55 if i == 0 else 0.8)
		var cand := _punto_avance_herida(dir.rotated(Vector3.UP, ang), dist)
		if ruta_busqueda_ok(cand):
			_busqueda.append(cand)


## estando tranquilo, al oír o ver algo primero se gira hacia allí (sin moverse) un instante
func _reaccionando() -> bool:
	if reloj >= _reaccion_hasta:
		return false
	if _mirada_breve:
		_mirar_hacia(_mirada_pos, float(C.ZOMBI.Giro) * 1.5)
	elif pista != null:
		_mirar_hacia(pista.pos, float(C.ZOMBI.Giro) * 1.5)
	return true


func _paso_atacar() -> void:
	var j := _jugador()
	var t := reloj - _estado_t
	var prepara := float(C.ZOMBI.PreparaGolpe)
	# Una vez lanzado el brazo ya no se corrige el rumbo para seguir al jugador.
	if j and _eje_ataque.is_zero_approx():
		_mirar_hacia(j.global_position, 14.0)
		if t >= prepara * 0.44:
			_eje_ataque = Rbx.flat(Rbx.look(global_transform)).normalized()
	if not _golpe_hecho and t >= prepara:
		_golpe_hecho = true
		if j and float(j.get("health")) > 0.0 and absf(j.global_position.y - global_position.y) < 4.0 \
				and _dist_h(j.global_position) <= 6.5 and _alcanzable(j):
			var delta := Rbx.flat(j.global_position - global_position)
			var fondo := delta.dot(_eje_ataque)
			var lateral := delta.slide(_eje_ataque).length()
			if fondo > 0.0 and lateral <= 1.17 and delta.length() <= float(C.ZOMBI.Alcance) + 0.55 and j.has_method("recibir_impacto_local"):
				var mano_l: Node3D = rig.P.LeftHand
				var mano_r: Node3D = rig.P.RightHand
				var objetivo: Vector3 = j.global_position
				var mano := mano_l if mano_l.global_position.distance_squared_to(objetivo) < mano_r.global_position.distance_squared_to(objetivo) else mano_r
				j.call("recibir_impacto_local", float(C.ZOMBI.Danio) * (1.0 - _danio_brazo * 0.006), global_position, mano.global_position)
	if t >= float(C.ZOMBI.Cadencia):
		var vivo_j := j != null and float(j.get("health")) > 0.0
		_cambiar(Estado.PERSEGUIR if (vivo_j and pista != null) else Estado.BUSCAR)


func _quiere_atacar() -> bool:
	if reloj < _tambaleo_hasta:
		return false
	var j := _jugador()
	if j == null or float(j.get("health")) <= 0.0 or alerta < 0.3:
		return false
	return _dist_h(j.global_position) <= float(C.ZOMBI.Alcance) and absf(j.global_position.y - global_position.y) < 4.0 \
		and _alcanzable(j)


## ---------------------------------------------------------------- movimiento
var profundidad_agua := 0.0


func _mover(dt: float) -> void:
	var v := velocity
	var h := Vector3(v.x, 0, v.z)
	var obj_h := _dir * _vel * (1.0 - _danio_pierna * 0.007)
	obj_h *= lerpf(1.0, 0.55, smoothstep(0.05, 1.45, profundidad_agua))
	if reloj < _tambaleo_hasta:
		obj_h *= 0.2
	obj_h += _empuje
	_empuje = _empuje.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * dt))
	h = h.lerp(obj_h, 1.0 - exp(-6.0 * dt)) # algo de inercia: arranca y frena con peso
	# suelo: el cuerpo flota a CENTRO studs (como el Humanoid del jugador): sube escalones sin saltar
	var gy = _suelo_y()
	if gy != null and global_position.y - float(gy) <= CENTRO + 0.6:
		v.y = clampf((float(gy) + CENTRO - global_position.y) * 15.0, -30.0, 40.0)
	else:
		v.y -= float(C.WORLD.Gravity) * dt
	velocity = Vector3(h.x, v.y, h.z)
	move_and_slide()
	if reloj <= _choque_hasta:
		_resolver_pared(h)
	if _dir.length() > 0.1 and estado != Estado.ATACAR:
		_mirar_hacia(global_position + _dir, float(C.ZOMBI.Giro))


## Solo cuenta la velocidad contra una superficie sólida, nunca un roce o el suelo.
func _resolver_pared(horizontal: Vector3) -> void:
	for i in get_slide_collision_count():
		var choque := get_slide_collision(i)
		var n := choque.get_normal()
		if absf(n.y) > 0.3 or not choque.get_collider() is StaticBody3D or _retroceso_cc.dot(n) > -0.65:
			continue
		# Si ya estaba pegado a la pared el impulso no llega a convertirse en velocidad.
		var rapidez := maxf(-horizontal.dot(n), -_empuje.dot(n) * 0.33)
		if rapidez < 4.0:
			continue
		_choque_hasta = -10.0
		_empuje = _empuje.slide(n) + n * 2.0
		_tambaleo_hasta = maxf(_tambaleo_hasta, reloj + 0.92)
		Efectos.sonido(self, "Stomp", choque.get_position(), clampf(rapidez / 10.0, 0.5, 1.0), 0.78)
		recibir_danio(clampf(rapidez * 1.45, 5.0, 23.0), "UpperTorso", n * rapidez)
		return


func _mirar_hacia(p: Vector3, rapidez: float) -> void:
	var d := Rbx.flat(p - global_position)
	if d.length() < 0.05:
		return
	var ty := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, ty, minf(1.0, rapidez * get_physics_process_delta_time()))


func _suelo_y():
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0, -(CENTRO + 2.0), 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty() or (r.normal as Vector3).y < 0.5:
		return null
	return (r.position as Vector3).y


func _pies() -> Vector3:
	return global_position - Vector3(0, CENTRO, 0)


func _dist_h(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## ---------------------------------------------------------------- navegación
## Camino por la malla de navegación que hornea el DirectorZombis (si no hay malla, va en línea recta).
func _ir_a(p: Vector3) -> void:
	_destino = p
	_camino_t = -9.0
	_progreso_t = reloj
	_progreso_pos = global_position


## como _ir_a, pero sin rehacer el camino si el sitio nuevo está casi donde el anterior (ruidos seguidos)
func _ir_a_si_cambia(p: Vector3) -> void:
	if _destino == null or (p - (_destino as Vector3)).length() > 1.5:
		_ir_a(p)
	else:
		_destino = p


## atascado (otro zombi, un muñeco, una esquina): prueba a rodearlo por un lado (2 veces como mucho)
func _rodear() -> bool:
	if _rodeos >= 2 or _destino == null:
		return false
	var hacia := Rbx.flat((_destino as Vector3) - global_position)
	if hacia.length() < 0.1:
		return false
	_rodeos += 1
	_atascos = 0
	var lado := hacia.normalized().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
	_desvio = _punto_navegable(global_position + lado * 5.0 + hacia.normalized() * 1.5)
	_desvio_t = reloj
	return true


func _recalcular_camino() -> void:
	_camino_t = reloj
	_camino = PackedVector3Array()
	_camino_i = 0
	var mapa := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(mapa) == 0:
		return
	_camino = NavigationServer3D.map_get_path(mapa, _pies(), _destino, true)
	_camino_i = 1 if _camino.size() > 1 else 0


func _seguir_camino(velocidad: float) -> void:
	if _destino == null:
		return
	# rodeando un obstáculo: primero al punto de desvío
	if _desvio != null:
		var dd := Rbx.flat((_desvio as Vector3) - global_position)
		if dd.length() < 1.2 or reloj - _desvio_t > 2.5:
			_desvio = null
			_camino_t = -9.0
		else:
			_dir = dd.normalized()
			_vel = velocidad
			return
	if reloj - _camino_t > 1.0:
		_recalcular_camino()
	var meta: Vector3 = _destino
	if not _camino.is_empty():
		while _camino_i < _camino.size() - 1 and _dist_h(_camino[_camino_i]) < 1.2:
			_camino_i += 1
		meta = _camino[_camino_i]
	var d := Rbx.flat(meta - global_position)
	if d.length() > 0.05:
		_dir = d.normalized()
		_vel = velocidad


## ha llegado al destino (o al punto más cercano al que se puede llegar)
func _llegado(margen: float) -> bool:
	if _destino == null:
		return true
	if _dist_h(_destino) < margen:
		return true
	if not _camino.is_empty() and reloj - _camino_t < 1.0 and _camino_i >= _camino.size() - 1:
		return _dist_h(_camino[_camino.size() - 1]) < margen
	return false


## sin avanzar apenas en un buen rato (otro zombi, un muñeco, una esquina): se rinde
func _atascado() -> bool:
	if reloj - _progreso_t < 1.5:
		return false
	var avance := _dist_h(_progreso_pos)
	_progreso_t = reloj
	_progreso_pos = global_position
	_atascos = _atascos + 1 if avance < 0.6 else 0
	return _atascos >= 2


## Avanza hacia el origen aparente del golpe sin atravesar un muro cerrado.
func _punto_avance_herida(dir: Vector3, dist: float) -> Vector3:
	var rumbo := Rbx.flat(dir)
	if rumbo.length() < 0.05:
		return _pies()
	rumbo = rumbo.normalized()
	var ojos := global_position + Vector3(0, 2.0, 0)
	var alcance := dist
	var hit := _rayo_capa1(ojos, ojos + rumbo * dist)
	if not hit.is_empty():
		# No forzar 2 studs si el muro está más cerca: eso cruzaría la pared.
		var libre := ojos.distance_to(hit.position) - float(C.ZOMBI.HeridaMargenMuro)
		alcance = minf(alcance, maxf(0.0, libre))
	if alcance < 0.4:
		return _pies()
	var bruto := _pies() + rumbo * alcance
	var nav := _punto_navegable(bruto)
	if _avance_herida_valido(nav, bruto):
		return nav
	for k in 6:
		var t := alcance * (1.0 - 0.14 * float(k + 1))
		if t < 0.4:
			break
		var cand := _pies() + rumbo * t
		nav = _punto_navegable(cand)
		if _avance_herida_valido(nav, cand):
			return nav
	return _pies()


func _avance_herida_valido(nav: Vector3, bruto: Vector3) -> bool:
	return ruta_busqueda_ok(nav) and Rbx.flat(nav - bruto).length() <= float(C.ZOMBI.BusquedaSnapMax) + 1.0


func _alertar_herida_cercana(dir: Vector3) -> void:
	if reloj - _herida_alerta_t < float(C.ZOMBI.HeridaAlertaCada):
		return
	var dz := _director()
	if dz == null:
		return
	_herida_alerta_t = reloj
	dz.avisar_herida(self, dir)


## Compañero cercano: se gira e investiga hacia la amenaza, sin recibir la posición del jugador.
func recibir_alerta_herida(pos: Vector3, dir: Vector3, confianza: float) -> void:
	if sordos or estado == Estado.MUERTO or not en_pie():
		return
	if _visto:
		return
	if pista != null and pista.del_jugador and reloj - pista.t < float(C.ZOMBI.PerseguirMemoria):
		return
	if confianza < 0.12:
		return
	var rumbo := Rbx.flat(dir)
	if rumbo.length() > 0.1:
		_busqueda_dir = rumbo.normalized()
	_herida_lejana = true
	_percibir(pos, confianza, false)


func _rayo_capa1(desde: Vector3, hasta: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, 1)
	var j := _jugador()
	q.exclude = _no_tapan(j) if j != null else [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


func ve_punto_busqueda(p: Vector3) -> bool:
	var ojos := global_position + Vector3(0, 2.0, 0)
	return _rayo_capa1(ojos, Vector3(p.x, ojos.y - 0.4, p.z)).is_empty()


func ruta_busqueda_ok(p: Vector3) -> bool:
	var mapa := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(mapa) == 0:
		return true
	var desde := _pies()
	var camino := NavigationServer3D.map_get_path(mapa, desde, p, true)
	var directo := Rbx.flat(p - desde).length()
	if camino.size() < 2:
		# Sin ruta solo vale un punto cercano y a la vista: detrás de un muro no.
		return directo < 3.5 and ve_punto_busqueda(p)
	var largo := 0.0
	for i in range(1, camino.size()):
		largo += camino[i].distance_to(camino[i - 1])
	if camino[camino.size() - 1].distance_to(p) > 4.0:
		return false
	var tope := directo * float(C.ZOMBI.BusquedaRutaFactor) + float(C.ZOMBI.BusquedaRutaHolgura)
	return largo <= tope


func _agregar_candidato_busqueda(salida: Array[Vector3], bruto: Vector3) -> void:
	var nav := _punto_navegable(bruto)
	if Rbx.flat(nav - bruto).length() > float(C.ZOMBI.BusquedaSnapMax):
		return
	if not ruta_busqueda_ok(nav):
		return
	for q in salida:
		if q.distance_to(nav) < 2.2:
			return
	salida.append(nav)


## Sondea la huida, los flancos, el borde de la oclusión y posibles pasos. Sin leer al jugador.
func candidatos_busqueda_tactica(base: Vector3, dir: Vector3) -> Array[Vector3]:
	var salida: Array[Vector3] = []
	var rumbo := Rbx.flat(dir)
	if rumbo.length() < 0.1:
		rumbo = Rbx.flat(base - global_position)
	if rumbo.length() < 0.1:
		rumbo = Vector3(sin(_var), 0.0, cos(_var))
	rumbo = rumbo.normalized()
	var lado := rumbo.cross(Vector3.UP)
	var paso := float(C.ZOMBI.BusquedaSondeoPaso)
	var alcance := float(C.ZOMBI.BusquedaSondeoAlcance)
	var flanco := float(C.ZOMBI.BusquedaFlanco)
	var ojos := global_position + Vector3(0, 2.0, 0)
	var hacia := Vector3(base.x, ojos.y - 0.3, base.z)
	var hit := _rayo_capa1(ojos, hacia)
	if hit.is_empty() and _ultima_vista_t > -90.0:
		hit = _rayo_capa1(ojos, Vector3(_ultima_vista_pos.x, ojos.y - 0.3, _ultima_vista_pos.z))
	if not hit.is_empty():
		var n := Rbx.flat(hit.normal)
		if n.length() > 0.1:
			n = n.normalized()
			var tang := n.cross(Vector3.UP)
			if tang.length() > 0.1:
				tang = tang.normalized()
				for signo in [-1.0, 1.0]:
					for i in range(1, 9):
						var muestra: Vector3 = (hit.position as Vector3) + tang * signo * paso * float(i)
						muestra.y = base.y
						var mas_alla := muestra - n * (paso + 1.4) + rumbo * (paso * 0.6)
						mas_alla.y = base.y
						if ve_punto_busqueda(mas_alla) or _rayo_capa1(ojos, Vector3(muestra.x, ojos.y - 0.3, muestra.z)).is_empty():
							_agregar_candidato_busqueda(salida, mas_alla)
							_agregar_candidato_busqueda(salida, mas_alla + rumbo * flanco)
							_agregar_candidato_busqueda(salida, mas_alla + lado * signo * flanco * 0.5)
							break
	var d := paso
	while d <= alcance + 0.01:
		for lat in [0.0, flanco, -flanco, flanco * 1.65, -flanco * 1.65]:
			_agregar_candidato_busqueda(salida, base + rumbo * d + lado * float(lat))
		d += paso
	return salida


## Si el destino anticipado queda tapado, elige un punto navegable al rodear la esquina o un hueco.
func _punto_tras_occlusion(destino: Vector3, dir: Vector3) -> Vector3:
	if ve_punto_busqueda(destino) and ruta_busqueda_ok(_punto_navegable(destino)):
		return destino
	var base := _ultima_vista_pos if _ultima_vista_t > -90.0 else destino
	var mejor := destino
	var mejor_s := -INF
	for p in candidatos_busqueda_tactica(base, dir):
		var s := 0.0
		if not ve_punto_busqueda(p):
			s += 3.0
		var hacia := Rbx.flat(p - global_position)
		if hacia.length() > 0.2 and Rbx.flat(dir).length() > 0.1:
			s += hacia.normalized().dot(Rbx.flat(dir).normalized())
		s -= Rbx.flat(p - destino).length() * 0.04
		if s > mejor_s:
			mejor_s = s
			mejor = p
	return mejor


func _iniciar_barrido() -> void:
	_mirar_desde = reloj
	_mirar_hasta = reloj + float(C.ZOMBI.BuscarMirar)
	_barrido_dirs = _dirs_barrido()


func _dirs_barrido() -> Array[Vector3]:
	var dirs: Array[Vector3] = []
	var ojos := global_position + Vector3(0, 2.0, 0)
	var alcance := float(C.ZOMBI.BuscarMirarAlcance)
	var n := maxi(4, int(C.ZOMBI.BuscarBarrido))
	var frente := Rbx.flat(Rbx.look(global_transform))
	if frente.length() < 0.1:
		frente = Vector3.FORWARD
	frente = frente.normalized()
	for i in n:
		var ang := TAU * float(i) / float(n)
		var d := frente.rotated(Vector3.UP, ang)
		var hit := _rayo_capa1(ojos, ojos + d * alcance)
		if hit.is_empty():
			dirs.append(d)
		else:
			var dist := ojos.distance_to(hit.position)
			if dist > 4.5:
				dirs.append(d)
			else:
				# Pared cerca: mira hacia el borde, no de frente al muro.
				var nrm := Rbx.flat(hit.normal)
				if nrm.length() > 0.1:
					var borde := nrm.normalized().cross(Vector3.UP)
					if borde.length() > 0.1:
						dirs.append((d + borde.normalized() * 0.8).normalized())
						dirs.append((d - borde.normalized() * 0.8).normalized())
	if dirs.is_empty():
		dirs.append(frente.rotated(Vector3.UP, 0.9))
		dirs.append(frente.rotated(Vector3.UP, -0.9))
	return dirs


func _paso_barrido() -> void:
	if _barrido_dirs.is_empty():
		_barrido_dirs = _dirs_barrido()
	var dur := maxf(0.2, float(C.ZOMBI.BuscarMirar))
	var u := clampf((reloj - _mirar_desde) / dur, 0.0, 0.999)
	var idx := clampi(int(u * float(_barrido_dirs.size())), 0, _barrido_dirs.size() - 1)
	_mirar_hacia(global_position + _barrido_dirs[idx] * 8.0, float(C.ZOMBI.Giro) * 1.35)


func _punto_navegable(p: Vector3) -> Vector3:
	var mapa := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(mapa) == 0:
		return p
	var cercano := NavigationServer3D.map_get_closest_point(mapa, p)
	# Durante la sincronización inicial el servidor devuelve el origen
	# aunque aún no exista una región navegable.
	if cercano == Vector3.ZERO and not NavigationServer3D.map_get_closest_point_owner(mapa, p).is_valid():
		return p
	return cercano


## ---------------------------------------------------------------- caer, morir, levantarse
func _caer(dir: Vector3, dur: float) -> void:
	_caida_dir = dir.normalized() if dir.length() > 0.01 else -global_transform.basis.z
	_levantar_t = reloj + dur
	_levantando = false
	_forma.disabled = true
	# ragdoll: el golpe (bate, atropello, bala) lanza el cuerpo en su dirección
	if _ragdoll == null or not is_instance_valid(_ragdoll):
		var imp := _impulso_golpe if not _bala.is_empty() else _impulso_golpe * 0.3
		if _bala.is_empty():
			if imp.length() > 16.0:
				imp = imp.normalized() * 16.0
			if imp.length() < 2.0:
				imp = _caida_dir * 4.0 + Vector3(0, 1.0, 0)
		_ragdoll = Ragdoll.iniciar(self, rig, velocity, {"comportamiento": "caer", "impulso": imp, "pieza": _pieza_golpe, "balistica": not _bala.is_empty(), "reaccion_bala": _reaccion_balas, "punto_local": _bala.get("punto_local", Vector3.ZERO),
			"duracion": minf(dur, 30.0)})
		_ragdoll.recuperado.connect(_ragdoll_levantar)
	velocity = Vector3.ZERO


func _morir(dir: Vector3) -> void:
	_vocalizar("ZCaida", -3.0)
	_caer(dir, 1e9)
	if _ragdoll != null and is_instance_valid(_ragdoll):
		_ragdoll.morir(not _bala.is_empty())
	_muerte_t = reloj
	_cambiar(Estado.MUERTO)
	remove_from_group(Ruido.GRUPO)
	collision_layer = 0
	murio.emit(self)


func _paso_caida(dt: float) -> void:
	if _ragdoll != null or _sale_ragdoll_t >= 0.0:
		# con ragdoll: la física lleva el cuerpo; al recuperarse, mientras se mezcla con la postura de pie
		if _sale_ragdoll_t >= 0.0 and reloj > _sale_ragdoll_t:
			_sale_ragdoll_t = -1.0
			_ragdoll = null
			_caida = 0.0
			_forma.disabled = false
			alerta = 1.0
			_notar_golpe(_impulso_golpe) # se levanta buscando a quien le tiró (si lo tiene cerca, sabe quién fue)
			_cambiar(Estado.PERSEGUIR if _toca_perseguir() else Estado.INVESTIGAR)
		return
	if estado == Estado.CAIDO and reloj > _levantar_t and _caida >= 0.999:
		_levantando = true
	if _levantando:
		_caida = maxf(0.0, _caida - dt * 1.1)
		if _caida <= 0.0:
			_levantando = false
			_forma.disabled = false
			alerta = 1.0
			_notar_golpe(_impulso_golpe)
			_cambiar(Estado.PERSEGUIR if _toca_perseguir() else Estado.INVESTIGAR)
	else:
		# cae como un tronco: cada vez más deprisa
		_caida = minf(1.0, _caida + dt * (0.6 + 4.0 * _caida))
	# girar el muñeco alrededor de los pies
	var e := _caida * _caida * (3.0 - 2.0 * _caida)
	var eje_m := Vector3.UP.cross(_caida_dir)
	var eje := (global_transform.basis.inverse() * eje_m).normalized() if eje_m.length() > 0.01 else Vector3.RIGHT
	var r := Basis(eje, e * PI * 0.5)
	var pies := Vector3(0, -CENTRO, 0)
	rig.transform = Transform3D(r, pies - r * pies + Vector3(0, 0.45 * e, 0))


## ---------------------------------------------------------------- animación (barata, para hordas)
## Sin IK: ángulos directos por fase de zancada. La fase avanza con la distancia recorrida para que los
## pies apenas resbalen. Brazos al frente cuando está alerta (el clásico), colgando cuando deambula.
func _process(dt: float) -> void:
	# Escalonar solo la pose lejana. El cerebro, contactos y ragdoll
	# conservan la frecuencia de física y la marcha acumula todo el tiempo.
	var jugador := _jugador()
	_anim_acumulada += dt
	if jugador != null and en_pie() and not Ruido.ver and estado != Estado.ATACAR:
		var d2 := global_position.distance_squared_to(jugador.global_position)
		var intervalo := 1.0 / 15.0 if d2 > 80.0 * 80.0 else (1.0 / 30.0 if d2 > 32.0 * 32.0 else 0.0)
		_proxima_pose -= dt
		if intervalo > 0.0 and _proxima_pose > 0.00001:
			return
		# Distribuir las poses de una horda entre fotogramas.
		if intervalo == 0.0:
			_proxima_pose = 0.0
		elif _proxima_pose <= -dt:
			_proxima_pose = intervalo * (0.5 + _var / TAU)
		else:
			_proxima_pose += intervalo
	dt = minf(_anim_acumulada, 0.1)
	_anim_acumulada = 0.0
	var M := rig.M
	var t := reloj + _var
	var vh := Vector2(velocity.x, velocity.z).length() if en_pie() else 0.0
	_ritmo_piernas = Rbx.damp(_ritmo_piernas, vh, 13.0, dt)
	_buscando = Rbx.damp(_buscando, float(estado == Estado.BUSCAR), 6.0, dt)
	var a := clampf(0.22 + _ritmo_piernas * 0.05, 0.22, 0.6)            # ángulo de la zancada
	var apoyo_previo := floori((_fase + PI * 0.5) / PI)
	_fase += PI * vh / maxf(0.3, 2.0 * PIERNA * sin(a)) * dt
	var amp := smoothstep(0.0, 1.5, _ritmo_piernas)
	var s := sin(_fase)
	var cs := cos(_fase)
	# El apoyo recorre una distancia casi lineal entre los dos contactos.
	var paso := lerpf(s, asin(clampf(s, -1.0, 1.0)) * (2.0 / PI), 0.72)
	var carrera := smoothstep(3.0, 9.0, _ritmo_piernas)
	var aliento := sin(t * (1.65 + 0.16 * sin(_var))) * (1.0 - amp)
	var hp: float = S.hitPitch.step(dt)
	var hy: float = S.hitYaw.step(dt)
	var hh: float = S.hitHead.step(dt)
	var hr: float = S.hitRoll.step(dt)
	# ataque: levanta los brazos (preparación) y se lanza (golpe)
	var atk := 0.0
	var lanza := 0.0
	var gesto := Vector3.ZERO
	var lado_golpe := 0.0
	if estado == Estado.ATACAR:
		var ta := reloj - _estado_t
		var pg := float(C.ZOMBI.PreparaGolpe)
		var familia := _ataque_animado % 2
		lado_golpe = -1.0 if familia == 0 else 1.0
		var estilo := floori(_ataque_animado / 2.0) % Variaciones.ESTILOS.size()
		gesto = Variaciones.muestra(Variaciones.ATAQUES_ZOMBI[familia], estilo, ta / float(C.ZOMBI.Cadencia))
		atk = Rbx.smooth(ta / pg) * (1.0 - Rbx.smooth((ta - pg) / 0.25))
		lanza = Rbx.smooth((ta - pg + 0.1) / 0.15) * (1.0 - Rbx.smooth((ta - pg - 0.2) / 0.4))
	var brazos_obj := 1.0 if (estado == Estado.INVESTIGAR or estado == Estado.PERSEGUIR or estado == Estado.ATACAR) else 0.0
	_brazos = Rbx.damp(_brazos, brazos_obj, 3.0, dt)
	var caido := _caida
	# pelvis: baja con la zancada (las piernas en ángulo "acortan" el cuerpo) y cojea un poco
	var baja := PIERNA * (1.0 - cos(a * amp * paso)) + 0.065 + 0.026 * amp * s * s - aliento * 0.018
	(M.Root as RigPersonaje.Motor).transform = Rbx.cf(-0.045 * cs * amp, -baja, -lanza * 0.4) * Rbx.ang(-0.06 - lanza * 0.15, s * 0.1 * amp, s * 0.06 * amp + 0.035 * _sesgo)
	# tronco encorvado, balanceándose
	(M.Waist as RigPersonaje.Motor).transform = Rbx.ang(0, -s * 0.14 * amp + hy * 0.16 + gesto.y, 0) \
		* Rbx.ang(-0.3 + hp * 0.16 + atk * 0.25 - lanza * 0.35 + gesto.x + sin(t * 0.9) * 0.03, 0, sin(t * 0.5) * 0.05 + hr * 0.12 + gesto.z)
	# La dirección del empujón queda en el mundo aunque el zombi gire al reaccionar.
	var desde_golpe := reloj - _reaccion_t
	if desde_golpe < 0.52:
		var peso := smoothstep(0.0, 0.105, desde_golpe) * (1.0 - smoothstep(0.105, 0.52, desde_golpe))
		var local := global_basis.inverse() * _reaccion_cc * peso
		var tronco: RigPersonaje.Motor = M.Waist
		tronco.transform *= Rbx.ang(local.z * 0.34, 0.0, -local.x * 0.32)
	# cabeza: cae hacia un lado y se bambolea; buscando, mira a todas partes
	var mira := lerpf(sin(t * 0.6) * 0.25, sin(t * 1.2) * 0.6, _buscando) * (1.0 - 0.8 * atk)
	(M.Neck as RigPersonaje.Motor).transform = Rbx.ang(0, mira, 0) * Rbx.ang(0.22 + hh * 0.14 + sin(t * 1.3) * 0.05, 0, 0.22 * _sesgo + sin(t * 0.7) * 0.09)
	# Elevar la rodilla durante el vuelo. Compensar en la cadera para
	# que la flexión no arrastre el pie hacia atrás en mitad del paso.
	var vuelo_i := maxf(cs, 0.0) * amp
	var vuelo_d := maxf(-cs, 0.0) * amp
	var flex_i := 0.14 + vuelo_i * (0.58 + 0.35 * carrera) + caido * 0.4
	var flex_d := 0.12 + vuelo_d * (0.38 + 0.32 * carrera) + caido * 0.2
	var muslo_i := paso * a * amp + flex_i * 0.5 + caido * 0.05
	var muslo_d := -paso * a * amp + flex_d * 0.5 + caido * 0.05
	(M.LeftHip as RigPersonaje.Motor).transform = Rbx.ang(muslo_i, 0, -0.04 - caido * 0.12)
	(M.RightHip as RigPersonaje.Motor).transform = Rbx.ang(muslo_d, 0, 0.06 + caido * 0.15)
	(M.LeftKnee as RigPersonaje.Motor).transform = Rbx.ang(-flex_i, 0, 0)
	(M.RightKnee as RigPersonaje.Motor).transform = Rbx.ang(-flex_d, 0, 0)
	(M.LeftAnkle as RigPersonaje.Motor).transform = Rbx.ang(flex_i - muslo_i + 0.06 - vuelo_i * 0.29, 0, 0)
	(M.RightAnkle as RigPersonaje.Motor).transform = Rbx.ang(flex_d - muslo_d + 0.06 - vuelo_d * 0.2, 0, 0)
	# brazos: colgando con el paso, o al frente (y más arriba al atacar)
	for lado in ["L", "R"]:
		var sg := -1.0 if lado == "L" else 1.0
		var balanceo := sg * sin(_fase - 0.23) * amp
		var colgando := 0.14 + sg * _sesgo * 0.13 + balanceo * 0.26 + aliento * 0.026
		var frente := 1.3 + sin(t * 1.7 + sg) * 0.08 + balanceo * 0.14 * (1.0 - atk) + atk * 0.5 - lanza * 0.1
		var pitch_b := lerpf(colgando, frente, _brazos)
		var sh: RigPersonaje.Motor = M.LeftShoulder if lado == "L" else M.RightShoulder
		var el: RigPersonaje.Motor = M.LeftElbow if lado == "L" else M.RightElbow
		var wr: RigPersonaje.Motor = M.LeftWrist if lado == "L" else M.RightWrist
		sh.transform = Rbx.ang(pitch_b + hp * 0.1 - gesto.x * (1.05 + sg * lado_golpe * 0.82), sg * 0.05 * _brazos + gesto.y * 0.4, sg * (0.1 + caido * 1.1 - 0.04 * _brazos))
		el.transform = Rbx.ang(lerpf(0.26 + 0.16 * sg * _sesgo, 0.3, _brazos) + 0.12 * carrera * (1.0 - lanza) + caido * 0.4 - lanza * 0.2, 0, 0)
		wr.transform = Rbx.ang(-0.35 * _brazos + 0.09 * sg * sin(_fase - 0.55) * amp, 0, 0)
	_reaccion_balas.aplicar(rig, dt)
	rig.aplicar()
	var apoyo_actual := floori((_fase + PI * 0.5) / PI)
	if apoyo_previo != apoyo_actual and vh > 1.4:
		var oyente := _jugador()
		if oyente != null and oyente.global_position.distance_squared_to(global_position) < 26.0 * 26.0:
			var pie: Node3D = rig.P.LeftFoot if apoyo_actual % 2 == 1 else rig.P.RightFoot
			var volumen := 0.22 + minf(vh * 0.02, 0.21)
			var agua := get_tree().get_first_node_in_group("volumen_agua") if profundidad_agua > 0.045 else null
			var apoyado_en_agua := false
			var tamano: Vector3 = pie.get_meta("size")
			var planta := pie.global_position - Vector3.UP * tamano.y * 0.5
			var suela := _suelas[apoyo_actual % 2] as RastroSangre
			if suela.carga > 0.0 or get_tree().has_group(Efectos.Pelicula.GRUPO):
				# Los pies del zombi no tienen IK. Proyectar al apoyo real.
				var consulta := PhysicsRayQueryParameters3D.create(planta + Vector3.UP * 0.65, planta - Vector3.UP * 1.15, 1)
				var apoyo := get_world_3d().direct_space_state.intersect_ray(consulta)
				if not apoyo.is_empty():
					suela.contacto(self, apoyo.position, -global_basis.z, agua != null)
			if agua != null:
				apoyado_en_agua = agua.paso_en_agua(planta, velocity, volumen)
			if not apoyado_en_agua and DisplayServer.get_name() != "headless":
				var consulta := PhysicsRayQueryParameters3D.create(pie.global_position + Vector3.UP * 0.4, pie.global_position + Vector3.DOWN * 0.8, 1)
				var piso := get_world_3d().direct_space_state.intersect_ray(consulta)
				Efectos.paso(self, pie.global_position, piso.get("collider"), volumen, 0.79, int(piso.get("shape", -1)))
	if jugador != null and global_position.distance_squared_to(jugador.global_position) > 48.0 * 48.0 and not Ruido.ver:
		_etiqueta.visible = false
		_dibujar_cono()
		return
	var dolor := clampf(absf(hh) * 0.20 + absf(hp) * 0.12, 0.0, 1.0)
	var gruñido := maxf(maxf(atk, lanza), alerta * (0.22 + 0.16 * sin(t * 3.5)))
	if vivo():
		rig.rostro.actualizar(dt, maxf(atk * 0.8, alerta * 0.35), maxf(gruñido, dolor * 0.6), dolor * 0.5)
	else:
		rig.rostro.actualizar(dt, 0.0, 0.27, 0.68, false)
	_etiqueta.visible = Ruido.ver
	if Ruido.ver:
		_etiqueta.text = "%s\nalerta %.2f · vista %.2f" % [NOMBRE_ESTADO[estado], alerta, sospecha]
		_etiqueta.modulate = Color(1, 1.0 - alerta * 0.7, 1.0 - alerta * 0.8)
	_dibujar_cono()


## ---------------------------------------------------------------- aspecto
const OCULTAR := ["Backpack", "BackpackPocket", "Bedroll", "Holster", "MagPouch1", "MagPouch2", "Buckle", "Zipper"]
const PIEL := ["Head", "EarL", "EarR", "Nose", "LeftHand", "RightHand"]
static var _mats := {}


## el mismo muñeco que el superviviente, sin mochila ni equipo, con piel enferma y ropa sucia
func _aspecto() -> void:
	# Las mallas de Blender ya llevan piel, heridas y ropa; no teñir sus materiales.
	if rig.modelo.begins_with("zombi_") and rig._usa_modelo():
		return
	var piel: Color = [Color8(118, 132, 104), Color8(132, 128, 110), Color8(108, 118, 112)][_rng.randi() % 3]
	for n in rig.find_children("M_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nombre := String(mi.name).substr(2)
		if nombre in OCULTAR:
			mi.visible = false
			continue
		var base := mi.material_override as StandardMaterial3D
		if base == null:
			continue
		var c := base.albedo_color
		if nombre in PIEL:
			c = piel
		elif nombre.begins_with("Eye"):
			c = Color8(150, 40, 30)
		elif nombre == "Mouth":
			c = Color8(70, 22, 20)
		else:
			c = c.lerp(Color8(70, 58, 45), 0.35).darkened(0.25)
		mi.material_override = _material(c, base.roughness)


static func _material(c: Color, rugosidad: float) -> StandardMaterial3D:
	var k := c.to_html() + str(rugosidad)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rugosidad
		_mats[k] = m
	return _mats[k]


## Cuerpo de impacto de las balas (capa 2): UNA caja que envuelve todo el cuerpo (con los brazos al frente).
## No hay un cuerpo físico por pieza como en el maniquí: mover 15 cuerpos por zombi en cada fotograma
## cuesta ~30 % más (medido: 0,12 frente a 0,09 ms por zombi). La pieza exacta se calcula solo cuando una
## bala entra en la caja (impacto_bala). Cuelga del Rig, así que solo se mueve con el zombi (y cae con él).
func _cuerpo_de_impacto() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Impacto"
	sb.collision_layer = 2
	sb.collision_mask = 0
	sb.set_meta("objetivo", self)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.6, 5.65, 2.9)
	cs.shape = bx
	cs.position = Vector3(0, -0.33, -0.85)
	sb.add_child(cs)
	rig.add_child(sb)


## Una bala que entra por "origen" en dirección "dir": ¿qué pieza del muñeco toca primero?
## Devuelve {pieza, punto} o {} si pasa sin tocar ninguna (entre los brazos…): la bala sigue su camino.
## (parte del contrato de objetivo para blancos con un único cuerpo de impacto; ver la guía)
func impacto_bala(origen: Vector3, dir: Vector3) -> Dictionary:
	var mejor_t := INF
	var mejor := ""
	for n in rig.P:
		if n == "HumanoidRootPart":
			continue
		var t := distancia_impacto_pieza(n, origen, dir)
		if t >= 0.0 and t < mejor_t:
			mejor_t = t
			mejor = n
	if mejor == "":
		return {}
	return {"pieza": mejor, "punto": origen + dir * mejor_t}


func distancia_impacto_pieza(pieza: String, origen: Vector3, direccion: Vector3) -> float:
	var parte: Node3D = rig.P[pieza]
	var rotura: RoturaBloques = _piezas_rotas.get(pieza)
	if rotura != null:
		return rotura.distancia_rayo(parte, origen, direccion)
	return _rayo_caja(parte.global_transform, parte.get_meta("size"), origen, direccion)


## distancia a lo largo del rayo hasta una caja orientada (o -1 si no la toca). Método de las "losas".
static func _rayo_caja(caja: Transform3D, tam: Vector3, origen: Vector3, dir: Vector3) -> float:
	var inv := caja.affine_inverse()
	var o := inv * origen
	var d := inv.basis * dir
	var medio := tam * 0.5
	var t0 := -INF
	var t1 := INF
	for eje in 3:
		if absf(d[eje]) < 1e-8:
			if absf(o[eje]) > medio[eje]:
				return -1.0
			continue
		var a := (-medio[eje] - o[eje]) / d[eje]
		var b := (medio[eje] - o[eje]) / d[eje]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
	if t1 < maxf(t0, 0.0):
		return -1.0
	return maxf(t0, 0.0)


## ---------------------------------------------------------------- voz
## gruñido: fuerte = al empezar a perseguir (los zombis cercanos lo oyen); flojo = gemido de ambiente
func _grunir(fuerte: bool) -> void:
	if fuerte:
		if reloj - _grunido_t < float(C.ZOMBI.GrunidoCada):
			return
		_grunido_t = reloj
		Ruido.emitir(self, global_position + Vector3(0, 1.9, 0), C.RUIDO.Grunido, Ruido.GRUNIDO, self)
	_vocalizar("ZAlerta" if fuerte else "ZReposo", 2.0 if fuerte else -7.0)


func _fundir_voz() -> void:
	var saliente := _voz
	_voz = null
	saliente.remove_from_group(GRUPO_VOCES)
	var fundido := saliente.create_tween()
	fundido.tween_property(saliente, "nivel_fuente_db", -55.0, 0.055)
	fundido.tween_callback(saliente.queue_free)


func _vocalizar(tipo: String, db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var prioridad: int = PRIORIDAD_VOZ[tipo]
	# El final real del clip, incluido el cambio de tono, libera la voz.
	if is_instance_valid(_voz) and prioridad <= _prioridad_voz:
		return
	var camara := get_viewport().get_camera_3d()
	if camara == null:
		return
	var oyente := camara.global_position
	var distancia := global_position.distance_to(oyente)
	if distancia >= 400.0:
		return
	var activas := get_tree().get_nodes_in_group(GRUPO_VOCES)
	var otras := activas.size() - int(is_instance_valid(_voz))
	# Reservar cuatro plazas para avisos y acción. Con el grupo lleno,
	# una amenaza próxima puede desplazar a otra más lejana.
	if prioridad < 2 and otras >= MAX_VOCES / 2:
		return
	if otras >= MAX_VOCES:
		var menor := prioridad - distancia / 32.0
		var sustituir: Zombi
		for emisor in activas:
			var otro := emisor.get_parent() as Zombi
			var peso := otro._prioridad_voz - otro.global_position.distance_to(oyente) / 32.0
			if peso < menor:
				menor = peso
				sustituir = otro
		if sustituir == null:
			return
		sustituir._fundir_voz()
	if is_instance_valid(_voz):
		_fundir_voz()
	_prioridad_voz = prioridad
	_voz = AudioEspacial.new()
	_voz.unit_size = 12.0
	_voz.max_distance = 400.0
	_voz.position = Vector3(0, 2.0, 0)
	add_child(_voz)
	_voz.add_to_group(GRUPO_VOCES)
	_voz.finished.connect(_voz.queue_free)
	_voz.stream = Efectos._stream(tipo)[0]
	_voz.pitch_scale = 0.92 + _var * 0.025
	# Compensar la suma de fuentes sin bajar de golpe las que ya suenan.
	_voz.nivel_fuente_db = db - 1.5 - minf(7.0, 10.0 * log(1.0 + otras) / log(10.0))
	_voz.reproducir()


## ---------------------------------------------------------------- depuración (F6)
## cono de visión (alcance de pie y semiángulo) a la altura de los ojos; amarillo -> rojo con la sospecha
func _dibujar_cono() -> void:
	if not Ruido.ver or estado == Estado.MUERTO:
		if _cono:
			_cono.visible = false
		return
	if _cono == null:
		_crear_cono()
	_cono.visible = true
	var alcance := float(C.ZOMBI.VistaAlcance) * (1.0 + 0.3 * alerta)
	_cono.scale = Vector3(alcance, 1.0, alcance)
	(_cono.material_override as StandardMaterial3D).albedo_color = Color(1.0, 1.0 - sospecha, 0.2 * (1.0 - sospecha))


func _crear_cono() -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var a := deg_to_rad(float(C.ZOMBI.VistaAngulo))
	var previo := Vector3.ZERO
	for i in 13:
		var p := Vector3.FORWARD.rotated(Vector3.UP, lerpf(-a, a, i / 12.0))
		if i == 0 or i == 12:
			im.surface_add_vertex(Vector3.ZERO)
			im.surface_add_vertex(p)
		if i > 0:
			im.surface_add_vertex(previo)
			im.surface_add_vertex(p)
		previo = p
	im.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	_cono = MeshInstance3D.new()
	_cono.mesh = im
	_cono.material_override = material
	_cono.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cono.position = Vector3(0, 2.0, 0)
	add_child(_cono)


## ---------------------------------------------------------------- utilidades
func _jugador() -> Node3D:
	if not is_instance_valid(_j):
		_j = get_tree().get_first_node_in_group("jugador") as Node3D
	return _j


func _director() -> DirectorZombis:
	return get_parent() as DirectorZombis


## El director reparte un ruido de entorno: punto exacto o perímetro. No revela al jugador.
func acudir_a_ruido(punto: Vector3, foco: Vector3) -> void:
	if estado == Estado.MUERTO or estado == Estado.CAIDO or _visto:
		return
	var fuerza := pista.fuerza if pista != null else 0.45
	pista = Pista.new(punto, reloj, fuerza, false)
	rol_vigia = false
	if punto.distance_to(foco) > 3.0:
		_busqueda_dir = Rbx.flat(foco - global_position)
	if estado == Estado.DEAMBULAR or estado == Estado.BUSCAR or estado == Estado.PERSEGUIR:
		_cambiar(Estado.INVESTIGAR)
	_ir_a(punto)


## Vigía de contención: cubre la salida observada, sin seguir al jugador oculto.
func asignar_vigia(punto: Vector3, eje: Vector3) -> void:
	if estado == Estado.MUERTO or estado == Estado.CAIDO or _visto:
		return
	rol_vigia = true
	pista = Pista.new(punto, reloj, 0.85, true)
	_busqueda_dir = eje
	if estado == Estado.DEAMBULAR or estado == Estado.PERSEGUIR:
		_cambiar(Estado.INVESTIGAR)
	elif estado == Estado.BUSCAR:
		_preparar_busqueda()
	_ir_a(punto)


## Comparte la última observación con la jauría cercana. No envía la posición en vivo
## si este zombi ya no está viendo: usa la instantánea de _ultima_vista_*.
func _avisar_jauria(saltos: int, forzar := false) -> void:
	if estado == Estado.MUERTO or estado == Estado.CAIDO:
		return
	if not forzar and reloj - _jauria_emit_t < float(C.ZOMBI.JauriaEnfriamiento) and saltos == 0 and _jauria_gen > 0:
		return
	var dz := _director()
	if dz == null:
		return
	_jauria_emit_t = reloj
	var conf := 1.0 if _visto else float(C.ZOMBI.JauriaConfianza)
	# Quien ve comparte con confianza de jauría, no con la certeza de su propia vista.
	if saltos == 0:
		conf = float(C.ZOMBI.JauriaConfianza)
	else:
		conf = _jauria_confianza * float(C.ZOMBI.JauriaRelevo)
	var pos := _ultima_vista_pos
	var vel := _ultima_vista_vel
	if pos == Vector3.ZERO and pista != null:
		pos = pista.pos
	_jauria_gen = dz.compartir_alerta(self, pos, vel, conf, saltos, _jauria_gen if saltos > 0 else 0)
	_jauria_saltos = saltos
	_jauria_confianza = conf
	if saltos == 0:
		_jauria_por_aviso = false


## Recibe un aviso de un compañero: posición y rumbo observados, con confianza limitada.
func recibir_alerta_jauria(pos: Vector3, vel: Vector3, confianza: float, saltos: int, gen: int) -> void:
	if sordos or estado == Estado.MUERTO or not en_pie():
		return
	if _visto:
		return # la vista directa manda
	if gen == _jauria_gen and confianza <= _jauria_confianza + 0.02:
		# Misma generación: actualiza la instantánea si el rastro sigue vivo, sin reavisar.
		if pista != null and pista.del_jugador:
			pista.pos = pos
			pista.t = reloj
		return
	if confianza < 0.12:
		return
	_jauria_gen = gen
	_jauria_saltos = saltos
	_jauria_confianza = confianza
	_jauria_por_aviso = true
	_ultima_vista_pos = pos
	_ultima_vista_vel = vel
	if Rbx.flat(vel).length() > 1.0:
		_busqueda_dir = Rbx.flat(vel).normalized()
	var anterior := pista
	_percibir(pos, confianza, true)
	if pista != anterior:
		pista.visual = true
	# Un relevo como máximo: el director lo entrega en el mismo vaciado, sin cascada.
	# El enfriamiento arranca al oír el aviso, para que ver después no reabra la cadena.
	if saltos < int(C.ZOMBI.JauriaSaltos) and reloj - _jauria_emit_t >= float(C.ZOMBI.JauriaEnfriamiento):
		var dz := _director()
		if dz:
			dz.encolar_relevo(self)
	_jauria_emit_t = reloj


## Quien vio por su cuenta comparte y puede relevar. Quien llegó por un aviso
## solo sostiene la instantánea mientras esa misma generación sigue viva.
func _emitir_vista_jauria(forzar: bool) -> void:
	if _aviso_jauria_vigente():
		_sostener_memoria_vista()
		return
	_avisar_jauria(0, forzar)


## El silencio por un aviso dura solo mientras esa generación sigue activa.
func _aviso_jauria_vigente() -> bool:
	_caducar_aviso_jauria()
	return _jauria_por_aviso


func _caducar_aviso_jauria() -> void:
	if not _jauria_por_aviso:
		return
	if estado == Estado.DEAMBULAR:
		_jauria_por_aviso = false
		return
	var dz := _director()
	# El origen puede refrescar y subir la generación: eso sigue siendo la misma alerta.
	# El silencio acaba si no hay director, si la memoria compartida caducó o si la
	# generación retrocede (alerta distinta o reinicio).
	if dz == null or dz.confianza_jauria() <= 0.02 or dz.jauria_gen < _jauria_gen:
		_jauria_por_aviso = false


func _sostener_memoria_vista() -> void:
	if not _visto:
		return
	var dz := _director()
	if dz == null:
		return
	dz.sostener_observacion(_ultima_vista_pos, _ultima_vista_vel, float(C.ZOMBI.JauriaConfianza))


func nombre_estado() -> String:
	return NOMBRE_ESTADO[estado]


## el ragdoll se ha parado y ya toca levantarse: de pie donde quedó el cuerpo, mirando hacia su cabeza
func _ragdoll_levantar() -> void:
	if _ragdoll == null or estado != Estado.CAIDO or reloj < _levantar_t - 0.01:
		# (aún no: el Ragdoll vuelve a avisar en cuanto se pare, si se le pide)
		if _ragdoll != null and estado == Estado.CAIDO:
			_ragdoll._avisado = false
			_ragdoll.duracion = maxf(_ragdoll.duracion, _ragdoll._t + 0.3)
		return
	var pel := _ragdoll.pelvis()
	var dir := _ragdoll.direccion_cabeza()
	var q := PhysicsRayQueryParameters3D.create(pel + Vector3(0, 3, 0), pel + Vector3(0, -12, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var gy: float = (r.position as Vector3).y if not r.is_empty() else pel.y - 0.5
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), Vector3(pel.x, gy + CENTRO, pel.z))
	_ragdoll.terminar(0.9)
	_sale_ragdoll_t = reloj + 0.9
