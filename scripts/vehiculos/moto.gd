class_name Moto
extends CharacterBody3D
## Conducción de la Faro. La tracción, el giro y el deslizamiento alimentan
## el barrido de contactos y la suspensión. Unidades en studs y segundos.
## La conduce el Jugador (Jugador.subir_moto): cada fotograma le pasa los mandos con paso(dt, mandos).
## Sin piloto se mueve sola (rueda hasta pararse y se cae si nadie la sujeta, o se queda en la pata).
## Atropellar: golpea a los "objetivos" (zombis, maniquíes) con su contrato (recibir_danio, derribar).
## Hace ruido (Ruido.emitir, tipo "motor") según las revoluciones: los zombis la oyen de lejos.
##
## Capa de colisión 1 (como el escenario): para las balas, la cámara y los zombis es un obstáculo más.
## El jugador, mientras la conduce, la excluye de sus rayos (Jugador._excluir).

const C = preload("res://scripts/config/zconfig.gd")
const GRUPO := "motos"
const CAPA_CONTACTO := 1 << 18

const VMAX := 50.0             # ~56 km/h
const MALETAS := Vector3(1.56, 0.78, 1.09)
const CENTRO_MALETAS := Vector3(0, 2.20, 2.40)
const DURACION_CAMBIO := 0.19
const PAR := [0.0, 32.0, 29.0, 24.0, 19.0, 14.0] # fuerza por unidad de masa, por marcha
const FRENO := 40.0
const INCL_MAX := 48.0 * PI / 180.0
const CHOQUE := 30.0           # velocidad de impacto (studs/s) contra una pared que tira al piloto
## (2026-10-28) contra algo BAJO (bloque, bordillo alto, el canto de una rampa: más bajo que OBST_BAJO) hace falta
## bastante más: por debajo de CHOQUE_BAJO la moto rebota y frena, pero el piloto aguanta
const CHOQUE_BAJO := 40.0
const OBST_BAJO := 1.4          # (studs, ~43 cm) más bajo que esto, el piloto sale por encima del obstáculo
const ESCALON_RAPIDO := 0.78    # deprisa, algo más (~24 cm). (2026-10-29) Antes despacio solo subía 14 cm y deprisa 19: tras
								# chocar con un bloque de 20 cm a medias (una rueda arriba y otra abajo) ya no podía subirlo nunca
const ATRAS := 5.0             # marcha atrás (empujando con los pies)
const AGARRE_RUEDA := 1.09     # coeficiente de agarre del neumático (acelerando, la rueda de atrás lleva ~80 % del peso)
const BATALLA := 4.6           # distancia entre ejes
const GRAV := 35.0
const FRENO_MANO := 25.0       # frenada combinada con bloqueo trasero
const MARCHAS := [0.0, 11.0, 19.0, 28.0, 38.0, 54.0] # velocidad máxima de cada marcha
const RUIDO_RALENTI := 26.0    # radio del ruido del motor al ralentí (studs)
const RUIDO_MAX := 95.0        # a tope de vueltas
const ATROPELLO_MIN := 7.5     # velocidad mínima para atropellar (más despacio, solo empuja)
const ALCANCE_SUBIR := 7.0
const ESCALON_MAX := 0.72      # bordillo más alto que sube despacio (studs, ~22 cm, 0,7 del radio de la rueda); más alto = obstáculo
const LEVANTAR_DUR := 1.6      # s que se tarda en levantar la moto del suelo
const HUNDIDO := 0.07          # cuánto se aplastan los neumáticos con el peso (studs)

var piloto: Node = null        # el Jugador que la conduce
var rumbo := 0.0               # hacia dónde mira (yaw)
var vel_h := Vector3.ZERO      # velocidad horizontal
var vel_v := 0.0
var en_aire := false
var t_aire := 0.0
var direccion := 0.0           # ángulo del manillar
var inclinacion := 0.0         # + = hacia la izquierda (giro sobre el eje longitudinal)
var cabeceo := 0.0             # + = morro arriba
var yaw_rate := 0.0
var rpm := 0.0                 # 0..1
var marcha := 1
var selector := 0.0
var _tiempo_cambio := 0.0
var _sentido_cambio := 0.0
var gas := 0.0
const PAUSA_ATRAS := 0.35 # S frena primero; al parar hay una pausa antes de empujar hacia atrás
var _espera_atras := 0.0
var frenando := 0.0
var derrapando := 0.0          # 0..1
var aparcada := true           # sobre la pata de cabra
var caida := false             # tumbada en el suelo
var caida_k := 0.0             # 0..1 (animación de caer / levantarla)
var caida_lado := 1.0
var luces := true
var motor_on := false
var susp := 0.0                # compresión media de la suspensión (studs; para el aplastado de los neumáticos)
## Compresión en studs desde extensión completa. La carga de cada muelle y su
## amortiguador limita el agarre del siguiente paso, en unidades de peso total.
var sus_d := SUSP_SAG
var sus_dv := 0.0
var sus_t := SUSP_SAG
var sus_tv := 0.0
var carga_del := 0.5
var carga_tras := 0.5
var _acel_long := 0.0
var _eje_vy := {}             # velocidad vertical de cada eje (fotograma anterior)
var _eje_y := {}
const SUSP_SAG := 0.12         # compresión con el peso de la moto (con piloto, más)
const SUSP_SAG_PILOTO := 0.2
const SUSP_RECORRIDO := 0.6    # compresión máxima (hace tope)
const SUSP_K := 170.0          # rigidez (frecuencia ~2 Hz)
const SUSP_COMP := 15.0
const SUSP_REBOTE := 22.0      # retorno más lento para evitar rebotes
const ALTURA_CG := 1.9         # altura estimada del centro de masas en studs
var cab_suelo := 0.0           # inclinación del suelo bajo las ruedas (suavizada)
var suelo_del := {}            # último apoyo de cada rueda {pos, normal} (para aplastar el neumático)
var suelo_tras := {}
var levantando := false        # el jugador la está levantando (Jugador.levantar_moto)
var lev_k := 0.0               # 0..1
var _contacto_t := -9.0        # último golpe contra una pared (para no repetir golpe/sonido cada fotograma)
var apoyo := 2                 # ruedas en el suelo: 2, 1 (pivota sobre una) o 0 (en el aire). Ver _mover()
var cab_w := 0.0               # velocidad de giro del cabeceo (rad/s)
var _toca_del := true
var _toca_tras := true
var _malo := false             # el último aterrizaje fue malo (mal alineada)
var _pend_del := 0.0           # cuesta bajo cada rueda (de su último apoyo)
var _w_del := 0.0              # velocidad vertical de cada rueda en el suelo (ver SUSP_ACEL)
var _w_tras := 0.0
var _pend_tras := 0.0
var _vel_antes := Vector3.ZERO # velocidad (mundo) al empezar el fotograma (choques: hacia dónde sale el piloto)
const K2 := 2.2                # (radio de giro)² de la moto para el cabeceo (studs²)
const SUSP_ACEL := 120.0       # lo más que la suspensión acelera hacia arriba una rueda (studs/s²): un canto no la lanza
var _contacto_moto: AnimatableBody3D
var _contacto_piloto: AnimatableBody3D
var _formas_piloto: Dictionary[String, CollisionShape3D] = {}
var _formas := []              # [CollisionShape3D, transform original]: se inclinan con el cabeceo

var n := {}                    # nodos del modelo (ModeloMoto.construir)
var _giro_ruedas := 0.0
var _giro_delantero := 0.0
var _omega_del := 0.0
var _omega_tras := 0.0
var _mano := false
var _ruido_t := 0.0
var _golpeados := {}           # id del objetivo -> hora del último golpe
var _reloj := 0.0
const AudioEspacial := preload("res://scripts/armas/audio_espacial.gd")
var _audio_motor: AudioEspacial
var _audio_escape: AudioEspacial
var _audio_neumatico: AudioEspacial
var _audio_arrastre: AudioEspacial
var _nivel_arrastre := 0.0
var _nivel_rodadura := 0.0
var _nivel_neumatico := 0.0
const HuellaFrenada := preload("res://scripts/vehiculos/huella_frenada.gd")
var _huella: HuellaFrenada
var _banda := preload("res://scripts/fisica/rastro_sangre.gd").new(true)
var _chispa_t := 0.0
var ultimo_choque := 0.0       # (para las pruebas y el HUD)
var atropellos := 0
var profundidad_agua := 0.0


func _ready() -> void:
	add_to_group(GRUPO)
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 1
	set_meta("superficie_audio", "Metal")
	# Los bípedos y ragdolls reciben el impacto mediante el barrido del carenado.
	collision_mask = 1
	rumbo = rotation.y
	rotation = Vector3(0, rumbo, 0)
	n = ModeloMoto.construir(self)
	# colisión: el cuerpo (desde la altura de los ejes) y una esfera en cada rueda. Las ruedas apoyan con
	# rayos; las esferas quedan por encima del suelo (no rozan) y chocan con lo que no se puede subir
	var cs := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(1.0, 1.9, 3.4)
	cs.shape = caja
	cs.position = Vector3(0, 2.0, 0.15)
	add_child(cs)
	_formas.append([cs, cs.transform])
	for z in [ModeloMoto.EJE_DEL.z, ModeloMoto.EJE_TRAS.z]:
		var cr := CollisionShape3D.new()
		var esf := SphereShape3D.new()
		esf.radius = 0.55
		cr.shape = esf
		cr.set_meta("superficie_audio", "Rubber")
		cr.position = Vector3(0, ModeloMoto.R_RUEDA, z)
		add_child(cr)
		_formas.append([cr, cr.transform])
	var maletas := _forma_caja(self, MALETAS, CENTRO_MALETAS)
	_formas.append([maletas, maletas.transform])
	_audio_motor = _emisor_motor("MotoRalenti", Vector3.UP * 1.2, 14.0)
	_audio_escape = _emisor_motor("MotoEscape", Vector3(0.55, 1.2, 2.0), 14.0)
	_audio_neumatico = _emisor_motor("MotoRodadura", Vector3.UP * 0.15, 8.0)
	_audio_arrastre = _emisor_motor("MotoArrastre", Vector3(0, 0.15, ModeloMoto.EJE_TRAS.z), 9.0)
	_crear_contactos()
	_poner_en_el_suelo()
	_visual(0.0)
	_sincronizar_contacto_moto()


## Jolt resuelve el contacto del hueso contra el volumen en movimiento.
## La conducción sigue consultando las formas del escenario por separado.
func _nuevo_contacto(nombre: String) -> AnimatableBody3D:
	var cuerpo := AnimatableBody3D.new()
	cuerpo.name = nombre
	cuerpo.top_level = true
	cuerpo.transform = global_transform.orthonormalized()
	cuerpo.sync_to_physics = false
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = 0
	add_child(cuerpo)
	return cuerpo


func _crear_contactos() -> void:
	_contacto_moto = _nuevo_contacto("ContactoMoto")
	_formar_chasis(_contacto_moto)
	# Superficie continua entre guardabarros, horquilla y depósito. Los
	# flancos inclinados desvían las extremidades que entraban entre cajas.
	# Contacto de ragdolls y objetos sueltos. La guía del terreno va aparte.
	var carenado := CollisionShape3D.new()
	carenado.name = "Carenado"
	var casco := ConvexPolygonShape3D.new()
	var puntos := PackedVector3Array()
	for lado in [-1.0, 1.0]:
		puntos.append(Vector3(lado * 0.21, 0.71, -3.13))
		puntos.append(Vector3(lado * 0.21, 1.55, -3.12))
		puntos.append(Vector3(lado * 0.31, 3.05, -2.50))
		puntos.append(Vector3(lado * 0.59, 3.37, -1.48))
		puntos.append(Vector3(lado * 0.57, 2.87, -0.58))
		puntos.append(Vector3(lado * 0.52, 0.90, -0.58))
	casco.points = puntos
	carenado.shape = casco
	_contacto_moto.add_child(carenado)
	for objeto in get_tree().get_nodes_in_group(ObjetoDinamico.GRUPO):
		objeto.add_collision_exception_with(self)
	for rd: Ragdoll in Ragdoll.activos:
		if is_instance_valid(rd):
			rd.excluir_guia_moto(self)


func _sincronizar_contacto_moto() -> void:
	if caida:
		_contacto_moto.collision_layer = 0
		_contacto_moto.collision_mask = 0
		return
	_contacto_moto.global_transform = cuerpo_cf().orthonormalized()
	_contacto_moto.collision_layer = CAPA_CONTACTO
	_contacto_moto.collision_mask = Ragdoll.CAPA | ObjetoDinamico.CAPA
	for lado in ["del", "tras"]:
		var forma := _contacto_moto.get_node("Rueda_" + lado) as CollisionShape3D
		var rueda: Node3D = n["rueda_" + lado]
		var soporte := rueda.get_parent() as Node3D
		# La rotación de rodadura no cambia un cilindro.
		var t := Transform3D(soporte.global_basis.orthonormalized() * Basis(Vector3.BACK, PI * 0.5), rueda.global_position)
		var local := _contacto_moto.global_transform.affine_inverse() * t
		if not forma.transform.is_equal_approx(local):
			forma.transform = local


func sincronizar_contacto_piloto(j: Jugador, unido: bool) -> void:
	if piloto != j or caida:
		_desactivar_contacto_piloto()
		return
	if _contacto_piloto == null:
		_contacto_piloto = _nuevo_contacto("ContactoPiloto")
		for pieza: String in RigPersonaje.PIEZAS:
			var size: Vector3 = j.rig.P[pieza].get_meta("size")
			var forma := _forma_caja(_contacto_piloto, size, Vector3.ZERO)
			forma.name = pieza
			_formas_piloto[pieza] = forma
	var pose := j.global_transform.orthonormalized()
	_contacto_piloto.global_transform = pose
	var inversa := pose.affine_inverse()
	for pieza in _formas_piloto:
		var parte: Node3D = j.rig.P[pieza]
		var forma := _formas_piloto[pieza]
		var siguiente := inversa * parte.global_transform.orthonormalized()
		if not forma.transform.is_equal_approx(siguiente):
			forma.transform = siguiente
	_contacto_piloto.collision_layer = CAPA_CONTACTO if unido else 0
	_contacto_piloto.collision_mask = (Ragdoll.CAPA | ObjetoDinamico.CAPA) if unido else 0


func _desactivar_contacto_piloto() -> void:
	if _contacto_piloto != null:
		_contacto_piloto.collision_layer = 0
		_contacto_piloto.collision_mask = 0


## ---------------------------------------------------------------- consultas (Jugador, animador, pruebas)
func adelante() -> Vector3:
	return Vector3(-sin(rumbo), 0, -cos(rumbo))


func derecha() -> Vector3:
	return Vector3(cos(rumbo), 0, -sin(rumbo))


## velocidad hacia delante (negativa = marcha atrás)
func velocidad() -> float:
	return vel_h.dot(adelante())


## velocidad de verdad en el mundo (con las dos ruedas en el suelo, vel_h hacia delante va a lo largo de la cuesta)
func vel_mundo() -> Vector3:
	if apoyo == 2:
		var f := adelante()
		var vf := vel_h.dot(f)
		return vel_h - f * vf + f * (vf * cos(cab_suelo)) + Vector3(0, vf * sin(cab_suelo), 0)
	return vel_h + Vector3(0, vel_v, 0)


## transform del cuerpo de la moto (con inclinación, cabeceo y suspensión)
func cuerpo_cf() -> Transform3D:
	return (n.cuerpo as Node3D).global_transform


## dónde va sentado el piloto: el centro de su cuerpo (HumanoidRootPart) sobre el asiento
func asiento_cf() -> Transform3D:
	return cuerpo_cf() * Transform3D(Basis.IDENTITY, ModeloMoto.ASIENTO + Vector3(0, 0.66, 0.05))


## puños del manillar y estriboss (para las manos y los pies del piloto), en el mundo
func puno(lado: String) -> Transform3D:
	var g: Node3D = n.giro
	var x := -0.82 if lado == "L" else 0.82
	return g.global_transform * Transform3D(Basis.IDENTITY, Vector3(x, 0.42, 0.2))


func estribo(lado: String) -> Vector3:
	var x := -ModeloMoto.ESTRIBO.x if lado == "L" else ModeloMoto.ESTRIBO.x
	return cuerpo_cf() * Vector3(x, ModeloMoto.ESTRIBO.y + 0.12, ModeloMoto.ESTRIBO.z)


## ¿está "pos" a un lado de la moto? (2026-10-29: para subirse o levantarla hay que ponerse a su lado, no delante
## ni detrás). Tumbada, a lo largo de su eje (el de las ruedas)
func de_lado(pos: Vector3) -> bool:
	var cpo := cuerpo_cf() if caida else global_transform
	var eje := Rbx.flat(cpo.basis.z)
	eje = eje.normalized() if eje.length() > 0.2 else Rbx.flat(global_transform.basis.z).normalized()
	var d := Rbx.flat(pos - cpo.origin)
	var a_lo_largo := absf(d.dot(eje))
	var al_lado := (d - eje * d.dot(eje)).length()
	return a_lo_largo < 2.1 and al_lado < ALCANCE_SUBIR and al_lado > 0.4


func se_puede_subir() -> bool:
	return piloto == null and not caida and not levantando and caida_k < 0.01


## ---------------------------------------------------------------- subir / bajar / caer
func subir(j: Node) -> void:
	_espera_atras = 0.0
	piloto = j
	aparcada = false
	motor_on = true
	Efectos.sonido(self, "BikeMount", global_position + Vector3.UP, 0.66)


## el piloto se baja (o sale despedido). Parada o casi: se queda en la pata de cabra
func bajar() -> void:
	_desactivar_contacto_piloto()
	Efectos.sonido(self, "BikeStand", global_position, 0.48)
	piloto = null
	motor_on = false
	gas = 0.0
	# (despacio, o marcha atrás empujando con los pies: el piloto la deja en la pata)
	if velocidad() < 4.0 and velocidad() > -ATRAS - 1.0 and not en_aire:
		aparcada = true
		vel_h = Vector3.ZERO


## la moto se cae de lado (choque, o sin nadie que la sujete)
## La caída es FÍSICA: la moto pasa a ser un cuerpo rígido (RigidBody3D) con su forma (chasis, ruedas,
## manillar, estribos) y la velocidad que llevaba: vuelca, da vueltas, se arrastra soltando chispas y se
## para donde tenga que pararse (apoyada en el manillar y el estribo, como una moto de verdad).
func caer(lado := 0.0) -> void:
	if caida:
		return
	caida = true
	_desactivar_contacto_piloto()
	_sincronizar_contacto_moto()
	aparcada = false
	motor_on = false
	caida_lado = lado if lado != 0.0 else (signf(inclinacion) if absf(inclinacion) > 0.05 else (1.0 if randf() < 0.5 else -1.0))
	Ruido.emitir(self, global_position, 40.0, Ruido.GOLPE, self)
	_crear_fisica()


## levantarla del suelo: el jugador la va levantando (Jugador.levantar_moto pone lev_k de 0 a 1); al
## terminar se queda en la pata. Sin animación (trucos): levantar() la pone de pie al momento
func levantar() -> void:
	if not caida:
		return
	var de_pie := [_lev_hasta.origin, atan2(-_lev_hasta.basis.z.x, -_lev_hasta.basis.z.z)] if levantando else _pose_de_pie()
	_quitar_fisica()
	# la moto queda donde se paró, en la pata, mirando hacia donde apuntaba
	global_transform = Transform3D(Basis(Vector3.UP, de_pie[1]), de_pie[0])
	rumbo = de_pie[1]
	caida = false
	levantando = false
	lev_k = 0.0
	caida_k = 0.0
	aparcada = true
	vel_h = Vector3.ZERO
	vel_v = 0.0
	en_aire = false
	apoyo = 2
	_toca_del = true
	_toca_tras = true
	cab_w = 0.0
	cabeceo = 0.0
	cab_suelo = 0.0
	inclinacion = 0.2
	gas = 0.0
	direccion = 0.0
	yaw_rate = 0.0
	derrapando = 0.0
	frenando = 0.0
	_mano = false
	_espera_atras = 0.0
	_eje_vy.clear()
	_eje_y.clear()
	sus_d = SUSP_SAG
	sus_t = SUSP_SAG
	sus_dv = 0.0
	sus_tv = 0.0
	carga_del = 0.5
	carga_tras = 0.5
	_acel_long = 0.0
	susp = 0.0


func exclusion_levantar() -> Array[RID]:
	var rids: Array[RID] = [get_rid()]
	if is_instance_valid(_fisica):
		rids.append(_fisica.get_rid())
	return rids


func se_puede_levantar() -> bool:
	return caida and not levantando and (_fisica == null or (_fisica.linear_velocity.length() < 1.2 and _fisica.angular_velocity.length() < 0.85))


func cancelar_levantar() -> void:
	if not levantando:
		return
	levantando = false
	lev_k = 0.0
	if _fisica != null:
		_fisica.global_transform = cuerpo_cf()
		_fisica.collision_layer = 1
		_fisica.collision_mask = 1 | 4 | 16
		_fisica.freeze = false


func empezar_a_levantar() -> bool:
	if se_puede_levantar():
		var de_pie := _pose_de_pie(false)
		if de_pie.is_empty():
			return false
		levantando = true
		lev_k = 0.0
		vel_h = Vector3.ZERO
		# desde donde quedó tumbada hasta de pie en la pata (la física se para mientras la levantan)
		_lev_desde = cuerpo_cf()
		_lev_hasta = Transform3D(Basis(Vector3.UP, de_pie[1]) * Basis(Vector3.BACK, 0.2), de_pie[0])
		if _fisica != null:
			_fisica.freeze = true
			_fisica.collision_layer = 0 # (no empuja al que la está levantando)
			_fisica.collision_mask = 0
		return true
	return false


## el piloto sale despedido (choque fuerte, aterrizaje imposible). Cómo sale y cómo cae la moto dependen del golpe
## (2026-10-28): contra algo bajo sale por encima del manillar con casi toda su velocidad (y la moto da una vuelta de
## campana sobre la rueda delantera); contra una pared alta se estrella contra ella y la moto rebota y cae de lado.
func _tirar_piloto(motivo: String, impacto: float, normal := Vector3.ZERO) -> void:
	ultimo_choque = impacto
	var j := piloto
	var v := _vel_antes if _vel_antes != Vector3.ZERO else vel_mundo()
	_golpe_caida = {"tipo": motivo, "v": v, "normal": normal, "impacto": impacto}
	if j == null:
		caer()
		return
	piloto = null
	motor_on = false
	var vh := Rbx.flat(v)
	var imp: Vector3
	match motivo:
		"choque_bajo":
			# por encima del manillar y del obstáculo: casi toda la velocidad que llevaba, y hacia arriba
			imp = vh * 0.9 + Vector3(0, 6.0 + vh.length() * 0.16, 0)
		"choque":
			# El piloto mantiene su trayectoria inicial. La pared lo frena al tocar el ragdoll.
			imp = vh * 0.88 + Vector3.UP * clampf(3.8 + impacto * 0.16, 4.0, 12.0)
		_:
			# aterrizaje imposible: sigue hacia donde iba
			imp = v * 0.8 + Vector3(0, 5.0 + impacto * 0.1, 0)
	var danio := maxf(0.0, impacto - 22.0) * 1.3
	caer()
	if j.has_method("expulsar_moto"):
		j.expulsar_moto(imp, danio, motivo)


## cómo empieza a caer el cuerpo físico de la moto según el golpe (si lo hubo hace nada)
func _caida_segun_golpe(b: RigidBody3D) -> void:
	if _golpe_caida.is_empty():
		return
	var g := _golpe_caida
	_golpe_caida = {}
	var vh := Rbx.flat(g.v as Vector3)
	var der := derecha()
	var adel := adelante()
	var azar := func(a: float, b2: float) -> float: return lerpf(a, b2, randf())
	match g.tipo:
		"choque_bajo":
			# vuelta de campana sobre la rueda delantera: el morro se clava y la cola sube
			b.linear_velocity = vh * azar.call(0.35, 0.55) + Vector3(0, azar.call(3.0, 6.0), 0)
			b.angular_velocity = -der * (vh.length() / BATALLA * azar.call(0.7, 1.15)) \
				+ adel * azar.call(-1.6, 1.6) + Vector3(0, azar.call(-1.2, 1.2), 0)
		"aterrizaje_morro":
			# La rueda delantera recibe el golpe, la cola sigue por inercia y pasa por encima.
			b.linear_velocity = vh * 0.58 + Vector3.UP * clampf(float(g.impacto) * 0.10, 2.0, 6.0)
			b.angular_velocity = -der * clampf(vh.length() / BATALLA + float(g.impacto) * 0.075, 2.2, 9.0) + adel * (-caida_lado * 1.3)
		"choque":
			# El muro absorbe la componente normal y la cubierta devuelve una
			# parte. La velocidad tangencial y el brazo de la horquilla dan el giro.
			var pared := Rbx.flat(g.normal).normalized()
			if pared.is_zero_approx():
				pared = -vh.normalized()
			var entrada := maxf(0.0, -vh.dot(pared))
			var tangente := vh + pared * entrada
			var rebote := minf(entrada * 0.21, 10.0)
			b.linear_velocity = tangente * 0.76 + pared * rebote + Vector3.UP * minf(2.6, entrada * 0.05)
			var torsion := adel.cross(pared).y * entrada / BATALLA
			var vuelco := caida_lado * clampf(entrada * 0.05, 1.2, 3.1)
			b.angular_velocity = -adel * vuelco - der * minf(1.45, entrada * 0.027) \
				+ Vector3.UP * clampf(torsion + yaw_rate, -4.0, 4.0)
		_:
			# mal aterrizaje: sigue rodando/deslizando con lo que llevaba y vuelca hacia un lado al azar
			b.linear_velocity = (g.v as Vector3) * azar.call(0.6, 0.85)
			b.angular_velocity = adel * (-caida_lado * azar.call(1.5, 4.0)) + der * azar.call(-2.5, 1.0) \
				+ Vector3(0, azar.call(-2.0, 2.0), 0)


var _ultimo_paso_fisico := -1


## mandos: gas, freno (0..1), giro (-1 izquierda .. 1 derecha), freno_mano (bool), inclinar (-1..1, en el aire)
func paso(dt: float, mandos: Dictionary) -> void:
	if Engine.is_in_physics_frame():
		_ultimo_paso_fisico = Engine.get_physics_frames()
	_reloj += dt
	if caida and (_fisica != null or levantando):
		_paso_fisica(dt)
		return
	var g_in := clampf(float(mandos.get("gas", 0.0)), 0.0, 1.0)
	var f_in := clampf(float(mandos.get("freno", 0.0)), 0.0, 1.0)
	var giro_in := clampf(float(mandos.get("giro", 0.0)), -1.0, 1.0)
	_mano = mandos.get("freno_mano", false)

	if caida:
		# tumbada: se arrastra hasta pararse (chispas si va deprisa)
		caida_k = minf(1.0, caida_k + dt / 0.45) if not levantando else 1.0 - Rbx.smooth(lev_k)
		if levantando and lev_k >= 1.0:
			levantar()
		var vh := vel_h.length()
		vel_h = vel_h.move_toward(Vector3.ZERO, 26.0 * dt)
		if vh > 8.0:
			_chispa_t -= dt
			if _chispa_t <= 0.0:
				_chispa_t = 0.06
				Efectos.burst(self, global_position + Vector3(0, 0.3, 0), Vector3.UP - vel_h.normalized() * 0.5, Color(1.0, 0.75, 0.3), 5, 14.0, 0.25, 0.35, 35.0)
		direccion = Rbx.damp(direccion, 0.0, 4.0, dt)
		yaw_rate = 0.0
	else:
		caida_k = maxf(0.0, caida_k - dt / 0.8)
		_conducir(dt, g_in, f_in, giro_in)

	if profundidad_agua > 0.10:
		vel_h *= exp(-3.4 * smoothstep(0.10, 1.5, profundidad_agua) * dt)
	# --- avance, suelo, cuestas, saltos, aterrizajes y choques
	_mover(dt)
	if caida and _fisica != null:
		return

	# --- inclinación: la que equilibra la curva; sin nadie y casi parada, se cae
	var v_now := velocidad()
	inclinacion = _inclinacion_siguiente(dt, v_now)
	if not caida and not aparcada and not en_aire and piloto == null and absf(v_now) < 6.0:
		caer()

	# --- motor: marchas, revoluciones, sonido y ruido para los zombis
	_paso_motor(dt, v_now, g_in)
	_visual(dt)
	_sincronizar_contacto_moto()


func _inclinacion_siguiente(dt: float, v_now: float) -> float:
	var incl_obj := 0.0
	var rate_i := 9.0 if not caida else 5.0
	if caida:
		incl_obj = lerpf(caida_lado * 1.36, 0.2, Rbx.smooth(lev_k)) if levantando else caida_lado * 1.36
		if levantando:
			rate_i = 25.0
	elif aparcada:
		incl_obj = 0.2 # apoyada en la pata (lado izquierdo)
	elif not en_aire:
		# Al perder apoyo lateral, el chasis gira más que la trayectoria.
		var aceleracion := v_now * yaw_rate * (1.0 - 0.65 * derrapando)
		incl_obj = clampf(atan2(aceleracion, GRAV), -INCL_MAX, INCL_MAX)
		rate_i = 12.0 if inclinacion * incl_obj <= 0.0 else 9.0
	else:
		incl_obj = 0.0
		rate_i = 0.28
	return Rbx.damp(inclinacion, incl_obj, rate_i, dt)


## Cada rueda aporta fuerza según su carga. La suspensión actualiza las cargas
## después de resolver el terreno. Las fuerzas se integran antes del barrido.
func _adherencia() -> float:
	var mojado := smoothstep(0.10, 1.5, profundidad_agua)
	return AGARRE_RUEDA * GRAV * lerpf(1.0, 0.64, mojado)


func _traccion(dt: float, acelerador: float, freno: float) -> float:
	var v := velocidad()
	var v0 := v
	var mu_g := _adherencia()
	var del := carga_del * mu_g if _toca_del else 0.0
	var tras := carga_tras * mu_g if _toca_tras else 0.0
	var gravedad := -GRAV * sin(cab_suelo) if apoyo == 2 and not aparcada else 0.0
	var quiere_atras := piloto != null and not _mano and freno > 0.05 and acelerador <= 0.05
	if not quiere_atras or v > 0.1:
		_espera_atras = 0.0
	else:
		# Al detenerse el piloto sostiene la moto antes de empujarla con los pies.
		_espera_atras += dt
		if _espera_atras <= PAUSA_ATRAS:
			_acel_long = 0.0
			return 0.0
		frenando = 0.0
		var objetivo := -ATRAS * freno
		var paso := minf(dt, _espera_atras - PAUSA_ATRAS)
		v = move_toward(v, objetivo, 11.0 * paso)
		_acel_long = (v - v0) / dt
		return v

	# Rodadura, aire y pendiente. El viento no consume agarre de los neumáticos.
	v += gravedad * dt
	var aire := 0.0021 * v * v
	v = move_toward(v, 0.0, aire * dt)
	var libre := v
	var resistencia := 0.94 if piloto != null else 4.5
	if _mano:
		# Bloqueo trasero y apoyo del freno delantero. No queda par motor.
		var bloqueo := tras + minf(del * 0.58, 16.0)
		resistencia += minf(FRENO_MANO, bloqueo)
	elif freno > 0.05:
		# Repartir al eje que todavía tenga adherencia, conservando margen para girar.
		var pedido := FRENO * pow(freno, 1.15)
		var frontal := minf(del * 0.94, pedido * 0.72)
		var posterior := minf(tras * 0.94, pedido - frontal)
		resistencia += posterior + minf(del * 0.94, pedido - posterior)
	elif motor_on and acelerador > 0.05:
		# El desarrollo fija las vueltas. El embrague descarga la transmisión
		# durante el movimiento de la palanca, sin saltos de velocidad.
		var vueltas := clampf(maxf(0.0, v) / float(MARCHAS[marcha]), 0.0, 1.0)
		var curva := 1.0 - 0.26 * pow((vueltas - 0.62) / 0.62, 2.0)
		var empuje := float(PAR[marcha]) * curva * gas * (1.0 - 0.35 * absf(selector))
		empuje *= 1.0 - smoothstep(VMAX - 4.0, VMAX + 2.0, v)
		v += minf(tras, empuje) * dt
	elif motor_on and v > 0.0:
		resistencia += minf(tras, 1.6 + 3.2 * v / float(MARCHAS[marcha]))
	if absf(v) < 1.0 and acelerador <= 0.05 and absf(cab_suelo) < 0.1 and piloto != null:
		resistencia += 6.0
	v = move_toward(v, 0.0, resistencia * dt)
	_acel_long = (v - libre) / dt
	return v


func _conducir(dt: float, acelerador: float, freno: float, giro: float) -> void:
	var abrir := motor_on and not _mano and freno <= 0.05
	gas = Rbx.damp(gas, acelerador if abrir else 0.0, 15.0 if abrir else 28.0, dt)
	frenando = 1.0 if _mano else freno
	_acel_long = 0.0
	if en_aire:
		_espera_atras = 0.0
		derrapando = 0.0
		direccion = Rbx.damp(direccion, -giro * 0.22, 6.0, dt)
		var previo := yaw_rate
		yaw_rate *= exp(-1.6 * dt)
		rumbo = Rbx.wrap_a(rumbo + (previo - yaw_rate) / 1.6)
		vel_h *= exp(-0.012 * dt)
		return
	var lateral := vel_h.dot(derecha())
	var avance := _traccion(dt, acelerador, freno)
	_paso_direccion(dt, giro, _mano and _toca_tras, avance, lateral, _acel_long)


## Integración de la dirección en intervalos de hasta 1/120 s. El manillar
## define el radio. El chasis puede rotar más que la trayectoria al derrapar.
func _paso_direccion(dt: float, giro_in: float, mano: bool, v_f: float, v_l: float, acel: float) -> void:
	var rapidez := absf(v_f)
	var mando := giro_in if piloto != null else 0.0
	var carga := minf(carga_del + carga_tras, maxf(0.0, cos(cab_suelo)))
	var limite := _adherencia() * carga
	var lateral := sqrt(maxf(0.0, limite * limite - acel * acel))
	var radio := maxf(BATALLA / tan(0.63), rapidez * rapidez / (GRAV * tan(INCL_MAX)))
	var volante := -mando * (0.58 + 0.42 * absf(mando)) * atan(BATALLA / radio)
	var respuesta := lerpf(15.0, 8.5, smoothstep(5.0, 42.0, rapidez))
	var patin := smoothstep(4.0, 19.0, rapidez) * smoothstep(0.05, 0.6, absf(mando)) if mano else 0.0
	var pasos := maxi(1, ceili(dt * 120.0))
	var h := dt / pasos
	for i in pasos:
		var retorno := volante * direccion <= 0.0 or absf(volante) < absf(direccion)
		direccion = Rbx.damp(direccion, volante, respuesta * (1.65 if retorno else 1.0), h)
		derrapando = Rbx.damp(derrapando, patin, 12.0 if mano else 6.5, h)
		var objetivo := v_f * tan(direccion) / BATALLA if _toca_del else 0.0
		var max_giro := lateral / maxf(rapidez, 0.1)
		var rodar := clampf(objetivo, -max_giro, max_giro)
		var previo := yaw_rate
		var tasa := 18.0 if objetivo * previo <= 0.0 else 12.0
		yaw_rate = Rbx.damp(previo, rodar * (1.0 + 0.45 * derrapando), tasa, h)
		var tope := max_giro * (1.0 + 0.45 * derrapando)
		yaw_rate = clampf(yaw_rate, -tope, tope)
		if rapidez < 0.03:
			yaw_rate = 0.0
			previo = 0.0
		var arco := (previo + yaw_rate) * h * 0.5
		rumbo = Rbx.wrap_a(rumbo + arco)
		# Con la rueda trasera bloqueada, parte del momento sigue en la
		# dirección de entrada. El agarre restante recupera la línea al soltar.
		var deriva := arco * derrapando * 0.78
		var local := Vector2(v_f, v_l).rotated(deriva)
		v_f = local.x
		var correccion := maxf(0.0, lateral - absf(yaw_rate * v_f) * 0.72)
		v_l = move_toward(local.y, 0.0, correccion * (1.0 - 0.89 * derrapando) * h)
	vel_h = adelante() * v_f + derecha() * v_l


## ---------------------------------------------------------------- suelo, cuestas, saltos y aterrizajes
## La moto es un cuerpo rígido en el plano vertical (altura + cabeceo) apoyado en dos RUEDAS de verdad: cada
## rueda es un cilindro (radio de la rueda) que tantea el suelo donde va a estar, así "ve" una cuesta antes de
## llegar (sube rampas de hasta ~60° sin chocar con ellas), rueda por encima de un bordillo bajo y se para
## contra lo que es más alto (pared, bloque). Tres estados (apoyo):
##   2 = las dos ruedas en el suelo: la moto va pegada al suelo; vel_h hacia delante es la velocidad A LO LARGO
##       de la cuesta (la gravedad la frena cuesta arriba y la empuja cuesta abajo; al empezar una rampa no se
##       pierde velocidad) y vel_v la de la cuesta.
##   1 = una rueda: la moto pivota sobre ella (el peso baja la otra; cayendo de morro, el golpe la endereza).
##   0 = en el aire: balística (vel_h horizontal, vel_v vertical); el morro sigue la trayectoria (sube al
##       despegar, baja al caer) y el piloto lo mueve con Shift/Ctrl. Una cresta lanza la moto si va deprisa.
## Al tocar el suelo, lo que va contra el suelo es el golpe y lo que va a lo largo, la velocidad que sigue.
func _mover(dt: float) -> void:
	var inicial := global_basis * Basis(Vector3.RIGHT, cabeceo) * Basis(Vector3.BACK, inclinacion)
	rotation = Vector3(0, rumbo, 0)
	var p0 := global_position
	var f := adelante()
	var r := derecha()
	_vel_antes = vel_mundo()
	var vf := vel_h.dot(f)
	var vl := vel_h.dot(r)
	var c0 := cabeceo
	var apoyo0 := apoyo
	var g2 := 0.5 * GRAV * dt * dt
	# la moto como una barra entre los dos ejes (punto medio m, cabeceo c)
	var m0 := _medio(p0, c0)
	var e_d0 := _eje_de(m0, c0, true)
	var e_t0 := _eje_de(m0, c0, false)
	# --- lo que haría cada rueda sin suelo
	var vh_f: float          # avance horizontal
	var vv: float            # velocidad vertical (del punto medio) tras la gravedad de este paso
	var wd := 0.0            # velocidad vertical de cada rueda (en el suelo: la de SU cuesta)
	var wt := 0.0
	var c_libre := c0
	var m_libre := m0
	if apoyo0 == 2:
		var cd0 := cos(_pend_del)
		var ct0 := cos(_pend_tras)
		vh_f = vf * (cd0 + ct0) * 0.5
		wd = _w_del
		wt = _w_tras
		vv = (wd + wt) * 0.5 - GRAV * dt
		cab_w = clampf((wd - wt) / (BATALLA * maxf(0.2, cos(c0))), -12.0, 12.0)
	else:
		vh_f = vf
		if apoyo0 == 0:
			_cabeceo_aire(dt, vh_f)
		vv = vel_v - GRAV * dt
		wd = vel_v + cab_w * _palanca_m(c0, true)
		wt = vel_v + cab_w * _palanca_m(c0, false)
	var d := (f * vh_f + r * vl) * dt
	var fin_d := e_d0 + d + Vector3(0, wd * dt - g2, 0)
	var fin_t := e_t0 + d + Vector3(0, wt * dt - g2, 0)
	if apoyo0 == 2:
		# en el suelo cada rueda avanza lo que le toca por su cuesta (la de atrás empuja; la de delante se ajusta)
		fin_t = e_t0 + f * (vf * cos(_pend_tras) * dt) + r * vl * dt + Vector3(0, wt * dt - g2, 0)
	# --- las ruedas tantean el suelo donde van a estar
	var h_del := _apoyo_rueda(true, e_d0, fin_d)
	var h_tras := _apoyo_rueda(false, e_t0, fin_t)
	# El eje delantero puede cruzar una losa entre pasos aunque el centro siga en el aire.
	if apoyo0 == 0 and c_libre < -0.62 and fin_d.y < e_d0.y:
		var contacto := _barrer_morro(e_d0, fin_d)
		if not contacto.is_empty():
			var normal_barrido: Vector3 = contacto.normal
			var velocidad_normal := (e_d0 - fin_d).dot(normal_barrido) / maxf(dt, 0.001)
			if c_libre >= _pendiente(normal_barrido) - 0.95 or velocidad_normal <= 12.0:
				contacto.clear()
		if contacto.is_empty() and h_del.has("y") and fin_d.y <= float(h_del.y):
			var normal: Vector3 = h_del.normal
			var golpe_morro := (e_d0 - fin_d).dot(normal) / maxf(dt, 0.001)
			if c_libre < _pendiente(normal) - 0.95 and golpe_morro > 12.0:
				var fraccion := (e_d0.y - float(h_del.y)) / (e_d0.y - fin_d.y)
				contacto = {"fraccion": clampf(fraccion, 0.0, 1.0), "normal": normal}
		if not contacto.is_empty():
			var fraccion: float = contacto.fraccion
			var c_contacto := lerpf(c0, c_libre, fraccion)
			var eje_contacto: Vector3 = contacto.get("eje", e_d0.lerp(fin_d, fraccion))
			var normal_contacto: Vector3 = contacto.normal
			cabeceo = c_contacto
			global_position += eje_contacto - _eje_en(p0, c_contacto, true) + normal_contacto * 0.10
			# caer() copia la pose visual para crear el cuerpo rígido. Hacer
			# el traspaso desde el contacto de este paso evita copiar el morro anterior.
			var cuerpo: Node3D = n.cuerpo
			var orientacion := Basis(Vector3.UP, rumbo) * Basis(Vector3.RIGHT, c_contacto)
			cuerpo.global_transform = Transform3D(orientacion, global_position)
			var impacto_morro := (e_d0 - fin_d).dot(contacto.normal) / maxf(dt, 0.001)
			_tirar_piloto("aterrizaje_morro", maxf(CHOQUE, impacto_morro), contacto.normal)
			return
	# una rueda contra algo que no puede subir (bordillo alto, pared, cuesta de más de ~60°): no avanza más
	var frac := 1.0
	if h_del.has("bloq"):
		frac = minf(frac, float(h_del.bloq))
	if h_tras.has("bloq"):
		frac = minf(frac, float(h_tras.bloq))
	var impacto_rueda := 0.0
	var n_rueda := Vector3.ZERO
	var bloqueo_tras := h_tras.has("bloq") and float(h_tras.bloq) <= frac
	if frac < 1.0:
		var dl := d.length()
		if dl > 1e-5:
			var contacto_bloqueado := h_tras if bloqueo_tras else h_del
			var normal := Rbx.flat(contacto_bloqueado.get("normal", Vector3.ZERO))
			n_rueda = normal.normalized() if normal.dot(d) < -0.001 else -d / dl
			impacto_rueda = maxf(0.0, -Rbx.flat(_vel_antes).dot(n_rueda))
		# lo que iba contra el obstáculo se para (no se acumula velocidad empujando)
		var plano := f * vh_f + r * vl
		var en_contra := plano.dot(-n_rueda)
		if en_contra > 0.0:
			plano += n_rueda * en_contra
		var k_f := (vh_f / vf) if absf(vf) > 0.01 else 1.0
		vh_f = plano.dot(f)
		vl = plano.dot(r)
		vf = vh_f / maxf(0.2, k_f) if apoyo0 == 2 else vh_f
		# Hasta el contacto se recorta el avance; el resto se desliza por la tangente.
		# Escalar d entero anulaba también el roce paralelo y dejaba velocidad fantasma.
		var d2 := d * frac
		var resto := d - d2
		var n_desliza := Rbx.flat(n_rueda)
		if n_desliza.length_squared() > 1e-8:
			n_desliza = n_desliza.normalized()
			var entra := resto.dot(-n_desliza)
			if entra > 0.0:
				resto += n_desliza * entra
		d2 += resto
		fin_d += d2 - d
		fin_t = e_t0 + d2 + Vector3(0, wt * dt - g2, 0)
		d = d2
		h_del = _apoyo_rueda(true, e_d0, fin_d)
		h_tras = _apoyo_rueda(false, e_t0, fin_t)
		h_del.erase("bloq")
		h_tras.erase("bloq")
	if apoyo0 != 2:
		m_libre = m0 + d + Vector3(0, vel_v * dt - g2, 0)
		c_libre = c0 + cab_w * dt
		fin_d = _eje_de(m_libre, c_libre, true)
		fin_t = _eje_de(m_libre, c_libre, false)
	# Un canto vertical puede ocultar el plano de apoyo al barrer el cilindro.
	# Comprobar el suelo bajo el eje después de recortar el avance contra la pared.
	if apoyo0 != 0 and absf(vf) < 8.0:
		if not h_del.has("y"):
			h_del = _piso_junto_a_pared(fin_d)
		if not h_tras.has("y"):
			h_tras = _piso_junto_a_pared(fin_t)
	# --- ¿qué ruedas tocan? (en el suelo: si el suelo se aparta más deprisa de lo que la gravedad la baja, despega)
	var tol_d := 0.004 + g2 * 0.3 if _toca_del else 0.0
	var tol_t := 0.004 + g2 * 0.3 if _toca_tras else 0.0
	# La rueda se extiende al bajar un bordillo. La carrocería sigue el descenso con
	# recorrido de suspensión, sin convertir el canto en un despegue de rampa.
	if apoyo0 == 2 and absf(_pend_del) < 0.18 and absf(_pend_tras) < 0.18 and absf(vf) < 45.0:
		tol_d = maxf(tol_d, _extender_rueda_bordillo(h_del, fin_d.y, dt))
		tol_t = maxf(tol_t, _extender_rueda_bordillo(h_tras, fin_t.y, dt))
	var cd := h_del.has("y") and float(h_del.y) >= fin_d.y - tol_d
	var ct := h_tras.has("y") and float(h_tras.y) >= fin_t.y - tol_t
	var m := m_libre
	var c := c_libre
	# una rueda: primero cómo pivotaría sobre ella; si con eso la otra se mete en el suelo, apoyan las dos
	var m1 := m
	var c1 := c
	var vv1 := vv
	var w1 := cab_w
	var golpe1 := 0.0
	var vh1 := vh_f
	if cd != ct:
		var h1: Dictionary = h_del if cd else h_tras
		if apoyo0 == 2:
			m1 = m0 + d + Vector3(0, (vv + GRAV * dt) * dt - g2, 0)
			c1 = c0 + cab_w * dt
		# en el plano de la moto (adelante, arriba): normal del suelo y "brazo" de la rueda (cómo se mueve su eje
		# al girar el cabeceo). El suelo empuja según su normal: en una cuesta, también hacia delante/atrás
		var nn := (h1.normal as Vector3)
		var n_f := nn.dot(f)
		var n_y := nn.y
		var nl := sqrt(n_f * n_f + n_y * n_y)
		if nl > 1e-4:
			n_f /= nl
			n_y /= nl
		var sg := 1.0 if cd else -1.0
		var l_f := sg * -BATALLA * 0.5 * sin(c1)
		var l_y := sg * BATALLA * 0.5 * cos(c1)
		var ln := l_f * n_f + l_y * n_y
		var den := K2 + ln * ln
		var pen := (float(h1.y) - _eje_de(m1, c1, cd).y) * n_y
		if pen > 0.0:
			m1 += (f * n_f + Vector3(0, n_y, 0)) * (pen * K2 / den)
			c1 += pen * ln / den
		var vn := (vh1 + w1 * l_f) * n_f + (vv1 + w1 * l_y) * n_y
		golpe1 = -vn
		if vn < 0.0:
			var j := -vn / (1.0 + ln * ln / K2)
			vh1 += j * n_f
			vv1 += j * n_y
			w1 += j * ln / K2
		var h2: Dictionary = h_tras if cd else h_del
		if h2.has("y") and _eje_de(m1, c1, not cd).y <= float(h2.y) + 0.002:
			cd = true
			ct = true
	if cd and ct:
		# --- las dos ruedas en el suelo: la de atrás donde ha llegado, la de delante a la distancia entre ejes por
		# su cuesta (cálculo exacto: en una rampa empinada el cabeceo es justo el de la rampa, sin bailar)
		var et := Vector3(fin_t.x, float(h_tras.y), fin_t.z)
		var ed := Vector3(fin_d.x, float(h_del.y), fin_d.z)
		var sd := _pendiente(h_del.normal)
		var a := (ed - et).dot(f)
		var b := ed.y - et.y
		var ux := cos(sd)
		var uy := sin(sd)
		var k := a * ux + b * uy
		var disc := k * k - (a * a + b * b) + BATALLA * BATALLA
		if disc >= 0.0:
			var s1 := -k + sqrt(disc)
			var s2 := -k - sqrt(disc)
			var sl := s1 if absf(s1) < absf(s2) else s2
			a += sl * ux
			b += sl * uy
		c = atan2(b, maxf(0.1, a))
		m = et + f * (BATALLA * 0.5 * cos(c)) + Vector3(0, BATALLA * 0.5 * sin(c), 0)
		var sdn := sd
		var stn := _pendiente(h_tras.normal)
		if apoyo0 != 2:
			# aterriza (o apoya la segunda rueda): lo que va a lo largo de la cuesta sigue; lo de contra el suelo es el golpe
			var golpe := -(vv * cos(c) - vh_f * sin(c))
			var v_largo := vh_f * cos(c) + vv * sin(c)
			if apoyo0 == 0:
				_aterrizar(golpe, c_libre - c, m.y)
			vf = v_largo * (0.8 if (_malo and apoyo0 == 0) else 1.0)
		else:
			# un bache: el suelo empuja la moto hacia arriba (la suspensión lo encaja)
			var subida := (float(h_del.y) - fin_d.y + float(h_tras.y) - fin_t.y) * 0.5
			if subida > 0.3 and (h_del.normal as Vector3).y > 0.95 and (h_tras.normal as Vector3).y > 0.95:
				# un escalón alto subido de golpe: frena y sacude
				vf *= 1.0 - minf(0.3, (subida - 0.3) * 0.6)
				if piloto != null and "shake" in piloto:
					piloto.shake = minf(1.0, piloto.shake + minf(subida * 0.18, 0.14))
		_pend_del = sdn
		_pend_tras = stn
		# velocidad vertical de cada rueda: la de su cuesta. Si el suelo la empuja hacia arriba de golpe (el canto
		# de una rampa, un bordillo) la suspensión se lo come: el cuerpo la coge poco a poco y no sale disparado
		var wd_n := vf * sin(sdn)
		var wt_n := vf * sin(stn)
		if apoyo0 == 2:
			_w_del = minf(wd_n, _w_del + SUSP_ACEL * dt)
			_w_tras = minf(wt_n, _w_tras + SUSP_ACEL * dt)
		else:
			_w_del = wd_n
			_w_tras = wt_n
		vel_v = (_w_del + _w_tras) * 0.5
		cab_w = clampf((_w_del - _w_tras) / (BATALLA * maxf(0.2, cos(c))), -12.0, 12.0)
		cab_suelo = c
		apoyo = 2
	elif cd or ct:
		# --- una rueda: pivota sobre ella (el resto del peso cae; el golpe se convierte en giro)
		var del := cd
		var h: Dictionary = h_del if del else h_tras
		vf = vh1
		m = m1
		c = c1
		vv = vv1
		cab_w = w1
		var pend := _pendiente(h.normal)
		if apoyo0 == 0:
			_aterrizar(golpe1, c - pend, m.y)
		vel_v = vv
		cab_suelo = pend
		if del:
			_pend_del = pend
		else:
			_pend_tras = pend
		apoyo = 1
		# sobre una rueda con la moto casi vertical: no hay quien la aguante
		if absf(c - pend) > 1.25 and piloto != null:
			_tirar_piloto("aterrizaje", CHOQUE)
	else:
		# --- en el aire
		if apoyo0 == 2:
			vf = vh_f
			m = m0 + d + Vector3(0, (vv + GRAV * dt) * dt - g2, 0)
			c = c0 + cab_w * dt
		vel_v = vv
		apoyo = 0
	if caida:
		return
	if apoyo == 0:
		if apoyo0 != 0:
			t_aire = 0.0
		t_aire += dt
	en_aire = apoyo == 0
	_toca_del = cd
	_toca_tras = ct
	suelo_del = {"pos": h_del.pos, "normal": h_del.normal} if cd else {}
	suelo_tras = {"pos": h_tras.pos, "normal": h_tras.normal} if ct else {}
	cabeceo = c
	vel_h = f * vf + r * vl
	var p1 := _raiz(m, c)
	var y := p1.y
	# El ajuste de altura de las ruedas no debe colocar el chasis al otro lado de un techo.
	if y > p0.y:
		var techo := KinematicCollision3D.new()
		if test_move(global_transform, Vector3.UP * (y - p0.y), techo) and techo.get_normal().y < -0.4:
			y = p0.y + maxf(techo.get_travel().y, 0.0)
			vel_v = minf(vel_v, 0.0)
	var mov := Vector3(p1.x - p0.x, 0, p1.z - p0.z)
	# Un golpe atrás puede levantar el chasis, pero no adelantar su centro al reconstruir los ejes.
	var limitar_avance := bloqueo_tras or (ct and apoyo0 > 0 and absf(_pend_tras) < 0.15 \
		and float(h_tras.y) - fin_t.y > 0.12)
	if limitar_avance:
		mov += f * (clampf(mov.dot(f), minf(0.0, d.dot(f)), maxf(0.0, d.dot(f))) - mov.dot(f))

	# --- desplazamiento horizontal (con choques contra paredes)
	global_position = Vector3(p0.x, y, p0.z)
	# las formas de choque siguen el cabeceo
	var b_cab := Basis(Vector3.RIGHT, cabeceo if caida_k < 0.5 else 0.0)
	for fm in _formas:
		(fm[0] as CollisionShape3D).transform = Transform3D(b_cab, Vector3.ZERO) * (fm[1] as Transform3D)
	var final := global_basis * b_cab * Basis(Vector3.BACK, _inclinacion_siguiente(dt, velocidad()))
	var contacto_carenado := _barrer_contacto_objetivo(mov, inicial, final, dt)
	velocity = mov / maxf(dt, 1e-4)
	move_and_slide()
	var impacto := impacto_rueda
	var n_choque := n_rueda
	var pared := false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var cn := col.get_normal()
		# una cuesta que se puede subir no es un choque (de la altura se encargan las ruedas)
		if cn.y >= 0.5 or _es_contacto_bordillo(col, h_del, h_tras):
			continue
		pared = true
		var nf := Vector3(cn.x, 0, cn.z).normalized()
		var contra := -Rbx.flat(_vel_antes).dot(nf)
		if contra > impacto:
			impacto = contra
			n_choque = nf
	if not pared:
		global_position = Vector3(p0.x, y, p0.z) + mov
	else:
		global_position.y = y
		# la velocidad es la que de verdad ha llevado (contra una pared no se acumula velocidad "fantasma")
		if dt > 0.0:
			var real := Rbx.flat(get_real_velocity())
			var vh_ahora := f * (vf * (cos(cab_suelo) if apoyo == 2 else 1.0)) + r * vl
			# La corrección de penetración separa las formas, pero no es velocidad de conducción.
			var avance := vh_ahora.dot(f)
			real += f * (clampf(real.dot(f), minf(0.0, avance), maxf(0.0, avance)) - real.dot(f))
			if real.length() < vh_ahora.length():
				var k_c := cos(cab_suelo) if apoyo == 2 else 1.0
				vel_h = f * (real.dot(f) / maxf(0.2, k_c)) + r * real.dot(r)
	if not contacto_carenado.is_empty() and is_instance_valid(contacto_carenado.cuerpo):
		var origen := Vector3(p0.x, y, p0.z)
		var dir := mov.normalized()
		var recorrido := float(contacto_carenado.recorrido)
		var avance := Rbx.flat(global_position - origen).dot(dir)
		if recorrido <= avance + 0.025:
			var normal: Vector3 = contacto_carenado.normal
			var v_contacto: Vector3 = contacto_carenado.velocidad
			var contra := maxf(0.0, -v_contacto.dot(normal))
			var cuerpo: CollisionObject3D = contacto_carenado.cuerpo
			var perdida := _atropellar_contacto(cuerpo, contacto_carenado.punto, normal, v_contacto)
			# Solo una cápsula que sigue de pie puede bloquear el paso. Jolt ya
			# separa las piezas flexibles de las ruedas, chasis y piloto.
			var bloquea: bool = cuerpo is CharacterBody3D and cuerpo.has_method("en_pie") and cuerpo.en_pie()
			var sobrante := maxf(0.0, avance - recorrido)
			if bloquea:
				# Separar solo en la normal. El costado puede seguir deslizándose
				# junto al peatón y la corrección respeta las paredes.
				var separar: float = contra * dt * (1.0 - contacto_carenado.fraccion)
				if separar > 0.0:
					move_and_collide(normal * separar)
			elif not pared:
				global_position -= dir * sobrante * perdida * maxf(0.0, -dir.dot(normal))
			vel_h += normal * contra * perdida
			if piloto != null and "shake" in piloto and perdida > 0.0:
				piloto.shake = maxf(piloto.shake, clampf(contra * 0.013, 0.025, 0.28))
	var golpe_nuevo := impacto > 3.0 and (_reloj - _contacto_t > 0.35 or (piloto != null and impacto >= CHOQUE))
	if impacto > 3.0:
		_contacto_t = _reloj
	if golpe_nuevo:
		var sonido := "Crash" if impacto >= CHOQUE else "BikeClunk"
		Efectos.sonido(self, sonido, global_position + adelante() * 2.5 + Vector3(0, 1.5, 0), clampf(impacto / 25.0, 0.3, 1.4), 0.7)
		var bajo := impacto >= CHOQUE and _altura_obstaculo(-n_choque if n_choque != Vector3.ZERO else adelante()) < OBST_BAJO
		if impacto >= (CHOQUE_BAJO if bajo else CHOQUE) and piloto != null:
			_tirar_piloto("choque_bajo" if bajo else "choque", impacto, n_choque)
		else:
			vel_h *= clampf(1.0 - impacto / 70.0, 0.4, 0.95)
			Ruido.emitir(self, global_position, 10.0 + impacto, Ruido.GOLPE, self)
			if piloto != null and "shake" in piloto:
				piloto.shake = minf(1.0, piloto.shake + impacto / 30.0)
			if piloto == null and not aparcada and impacto > 12.0:
				caer()
	_paso_suspension(dt)
	_no_atravesar_suelo()


## red de seguridad (2026-10-29): si la moto ha atravesado el suelo (cae deprisa y justo encima hay una superficie
## que debería estar debajo), vuelve encima de ella parada. Antes, mal levantada, caía al vacío con el piloto
var _vacio_t := 0.0
func _no_atravesar_suelo() -> void:
	if apoyo != 0 or vel_v > -12.0:
		return
	_vacio_t += 1.0
	if int(_vacio_t) % 8 != 0:
		return
	var p := global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, 40.0, 0), 1)
	q.exclude = [get_rid()]
	q.hit_from_inside = true
	q.hit_back_faces = true
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	# ¿hay suelo "de verdad" justo encima? (desde arriba del todo hacia abajo)
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 60.0, p.z), Vector3(p.x, p.y + 0.3, p.z), 1)
	q2.exclude = [get_rid()]
	var r2 := get_world_3d().direct_space_state.intersect_ray(q2)
	if r2.is_empty() or (r2.normal as Vector3).y < 0.6:
		return
	global_position = (r2.position as Vector3) + Vector3(0, 0.05, 0)
	vel_v = 0.0
	vel_h = Vector3.ZERO
	cabeceo = 0.0
	cab_w = 0.0
	apoyo = 2
	en_aire = false
	_toca_del = true
	_toca_tras = true


func _golpe_susp(del: float, tras: float) -> void:
	sus_dv += del
	sus_tv += tras


## Muelle con tope progresivo en el último cuarto del recorrido. La fuerza
## se expresa por unidad de masa suspendida en este eje.
func _fuerza_suspension(x: float, v: float) -> float:
	var tope := maxf(0.0, x - SUSP_RECORRIDO * 0.75)
	return SUSP_K * (x + 12.0 * tope * tope) + v * (SUSP_COMP if v > 0.0 else SUSP_REBOTE)


func _paso_suspension(dt: float) -> void:
	if dt <= 0.0:
		return
	var sag := SUSP_SAG_PILOTO if piloto != null else SUSP_SAG
	# Equilibrio de momentos respecto del centro de masas. Usar la aceleración
	# de los neumáticos evita confundir la gravedad de una bajada con dar gas.
	var normal := maxf(0.0, cos(cab_suelo))
	var transferencia := clampf(_acel_long * ALTURA_CG / (GRAV * BATALLA), -normal * 0.5, normal * 0.5)
	var curva := 1.0 / maxf(0.6, cos(inclinacion)) if piloto != null else 1.0
	# Al pivotar sobre un eje, parte del peso acelera la rotación del chasis.
	var unico := normal * K2 / (K2 + BATALLA * BATALLA * 0.25)
	var peso_d := normal * 0.5 - transferencia if apoyo == 2 else unico
	var peso_t := normal * 0.5 + transferencia if apoyo == 2 else unico
	var obj_d := sag * 2.0 * peso_d * curva if _toca_del else 0.0
	var obj_t := sag * 2.0 * peso_t * curva if _toca_tras else 0.0
	# Seguir midiendo ambos ejes en vuelo para capturar la velocidad de impacto.
	for del in [true, false]:
		var y_e := _eje_mundo(del).y
		var vy := (y_e - float(_eje_y.get(del, y_e))) / dt
		var previa := float(_eje_vy.get(del, vy))
		var filtrada := Rbx.damp(previa, vy, 28.0, dt)
		var dvy := filtrada - previa
		_eje_y[del] = y_e
		_eje_vy[del] = filtrada
		var imp := clampf(dvy, -7.0, 16.0) * (0.78 if dvy > 0.0 else 0.35)
		if del and _toca_del:
			sus_dv += imp
		elif not del and _toca_tras:
			sus_tv += imp

	# Subpasos semiimplícitos para que el tope sea estable incluso a 30 Hz.
	var pasos := clampi(ceili(dt * 240.0), 1, 60)
	var h := minf(dt / pasos, 1.0 / 240.0)
	for i in pasos:
		sus_dv += (SUSP_K * obj_d - _fuerza_suspension(sus_d, sus_dv)) * h
		sus_tv += (SUSP_K * obj_t - _fuerza_suspension(sus_t, sus_tv)) * h
		sus_d = clampf(sus_d + sus_dv * h, 0.0, SUSP_RECORRIDO)
		sus_t = clampf(sus_t + sus_tv * h, 0.0, SUSP_RECORRIDO)
		if sus_d == 0.0 or sus_d == SUSP_RECORRIDO:
			sus_dv = 0.0
		if sus_t == 0.0 or sus_t == SUSP_RECORRIDO:
			sus_tv = 0.0
	susp = (sus_d + sus_t) * 0.5 - sag
	# Proyección normal al terreno. El neumático no puede tirar del suelo.
	var referencia := 2.0 * sag * SUSP_K * curva
	carga_del = clampf(_fuerza_suspension(sus_d, sus_dv) / referencia, 0.0, 1.0) if _toca_del else 0.0
	carga_tras = clampf(_fuerza_suspension(sus_t, sus_tv) / referencia, 0.0, 1.0) if _toca_tras else 0.0


## en el aire: el morro sigue la trayectoria (como un dardo: sube al despegar y baja al caer) y el piloto lo
## mueve echando el cuerpo atrás (Shift, morro arriba) o adelante (Ctrl, morro abajo)
func _cabeceo_aire(dt: float, vh_f: float) -> void:
	var tray := atan2(vel_v, maxf(8.0, absf(vh_f)))
	if vh_f < 0.0:
		tray = -tray
	var obj := clampf(tray * 0.7, -0.7, 0.6)
	var inc := 0.0
	if piloto != null and piloto.has_method("_mando_inclinar"):
		inc = float(piloto.call("_mando_inclinar"))
	var k := 4.0 if absf(inc) < 0.01 else 1.0
	cab_w += (k * (obj - cabeceo) - 2.4 * cab_w + inc * 3.2) * dt
	cab_w = clampf(cab_w, -2.5, 2.5)
	# (nadie da la vuelta a una moto en el aire)
	if (cabeceo > 1.1 and cab_w > 0.0) or (cabeceo < -1.1 and cab_w < 0.0):
		cab_w *= 0.5


## primer contacto con el suelo después de volar: golpe (velocidad contra el suelo) y desalineación (cabeceo de la
## moto respecto a la cuesta donde cae). Mal alineada y con golpe, o con un golpe enorme, el piloto sale despedido
func _aterrizar(golpe: float, desal: float, y: float) -> void:
	golpe = clampf(golpe, 0.0, 80.0)
	_malo = absf(desal) > 0.95 or absf(inclinacion) > 0.9
	if piloto != null and "shake" in piloto:
		piloto.shake = minf(1.0, piloto.shake + golpe / 60.0)
	if golpe > 6.0:
		Efectos.sonido(self, "Blunt", Vector3(global_position.x, y + 0.5, global_position.z), clampf(golpe / 30.0, 0.3, 1.5), 0.6)
		Ruido.emitir(self, global_position, Ruido.radio_aterrizaje(golpe), Ruido.ATERRIZAJE, self)
	if piloto != null and (golpe > 58.0 or (_malo and golpe > 14.0) or (absf(desal) > 1.25 and golpe > 4.0)):
		_tirar_piloto("aterrizaje_morro" if desal < -0.48 else "aterrizaje", maxf(golpe, CHOQUE), Vector3.UP)


## la moto como una barra entre los ejes: punto medio de los ejes (m) <-> raíz del nodo (en el suelo, entre las ruedas)
func _medio(raiz: Vector3, c: float) -> Vector3:
	var ey := ModeloMoto.EJE_DEL.y
	return raiz + Basis(Vector3.UP, rumbo) * Vector3(0, ey * cos(c), ey * sin(c))


func _raiz(m: Vector3, c: float) -> Vector3:
	var ey := ModeloMoto.EJE_DEL.y
	return m - Basis(Vector3.UP, rumbo) * Vector3(0, ey * cos(c), ey * sin(c))


## eje de una rueda con el punto medio en m y cabeceo c
func _eje_de(m: Vector3, c: float, delantera: bool) -> Vector3:
	var hb := BATALLA * 0.5
	var lz := -hb if delantera else hb
	return m + Basis(Vector3.UP, rumbo) * Vector3(0, -lz * sin(c), lz * cos(c))


## cuánto sube el eje de una rueda por radián de cabeceo (girando sobre el punto medio)
func _palanca_m(c: float, delantera: bool) -> float:
	return (1.0 if delantera else -1.0) * BATALLA * 0.5 * cos(c)


## posición del eje de una rueda en el mundo (raíz en p, cabeceo c; sin la inclinación lateral)
func _eje_en(p: Vector3, c: float, delantera: bool) -> Vector3:
	return _eje_de(_medio(p, c), c, delantera)


func _eje_mundo(delantera: bool) -> Vector3:
	return _eje_en(global_position, cabeceo, delantera)


## inclinación de la cuesta (hacia delante, + = sube) con esa normal del suelo
func _pendiente(nn: Vector3) -> float:
	return atan2(-nn.dot(adelante()), maxf(0.05, nn.y))


func _piso_junto_a_pared(eje: Vector3) -> Dictionary:
	var pie := eje - Vector3.UP * ModeloMoto.R_RUEDA
	var q := PhysicsRayQueryParameters3D.create(eje, pie - Vector3.UP * 0.22, 1)
	q.exclude = _q_rueda.exclude
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty() or r.normal.y < 0.98 or r.position.y - pie.y > 0.18:
		return {}
	return {"y": r.position.y + ModeloMoto.R_RUEDA, "pos": r.position, "normal": r.normal}


## dónde se apoya una rueda que va del eje eje0 (donde está) al eje1 (donde estaría sin suelo). Devuelve:
##   {"y": altura del eje apoyado, "pos", "normal"} si hay suelo a su alcance,
##   {} si no hay suelo debajo (en el aire, o el final de una rampa),
##   {"bloq": fracción del avance} si choca con algo que no puede subir.
## En el suelo avanza a pasitos (≤ 0.3 studs) siguiendo el suelo: así sube cuestas de hasta ~60° y rueda por
## encima de un bordillo bajo, pero un bloque o una pared la paran (no depende de los FPS ni de la velocidad).
func _apoyo_rueda(delantera: bool, eje0: Vector3, eje1: Vector3) -> Dictionary:
	var toca := _toca_del if delantera else _toca_tras
	if apoyo == 0 or not toca:
		# en el aire: ¿toca (o atraviesa) el suelo donde va a estar?
		var ini := maxf(eje0.y, eje1.y) + 0.05
		var h := _tantear(eje1, ini, eje1.y - 0.05)
		if h.has("dentro"):
			# cayendo sobre una cuesta empinada (la rueda ya estaría dentro): buscarla desde más arriba
			var mov_h := Rbx.flat(eje1 - eje0).length()
			h = _tantear(eje1, ini + 2.5 + mov_h * 2.0, eje1.y - 0.05)
			if h.has("dentro"):
				return {}
			# (2026-10-28) pero no encima de algo mucho más alto que la rueda: parada de frente contra un bloque de
			# 40 cm, la rueda delantera "aparecía" encima y la moto lo trepaba a paso de tortuga
			if not h.is_empty() and float(h.y) > ini + 0.4 + mov_h * 1.5:
				return {}
		if h.is_empty() or (h.normal as Vector3).y < 0.42:
			return {}
		return h
	var dist := Rbx.flat(eje1 - eje0).length()
	var n_p := maxi(1, ceili(dist / 0.3))
	var paso_h := dist / float(n_p)
	var dir := Rbx.flat(eje1 - eje0) / maxf(dist, 1e-5)
	var y := eje0.y
	var ult := {}
	for i in range(1, n_p + 1):
		var xz := eje0.lerp(eje1, float(i) / float(n_p))
		var ini := y + _escalon() + paso_h * 1.8
		var fin := minf(y, eje1.y) - 0.6 - paso_h * 2.2
		var h := _tantear(xz, ini, fin)
		if h.has("dentro"):
			return {"bloq": float(i - 1) / float(n_p)}
		# (2026-10-29) la rueda apoyada en el CANTO de un escalón que puede subir: el contacto "mira" muy inclinado
		# (normal.y = 1 - altura/radio) pero no es una pared: rueda por encima del canto. Antes eso la paraba en seco
		# y la moto se quedaba atascada a medio subir un bloque de 20 cm
		var canto_subible := false
		if not h.is_empty() and (h.normal as Vector3).y < 0.45 and (h.normal as Vector3).dot(dir) < 0.0:
			var alto_c: float = (h.pos as Vector3).y - (y - ModeloMoto.R_RUEDA)
			canto_subible = alto_c <= _escalon() + 0.02 and (h.normal as Vector3).y > 1.0 - (_escalon() + 0.05) / ModeloMoto.R_RUEDA
		if not h.is_empty() and (h.normal as Vector3).y < 0.45 and not canto_subible:
			# demasiado empinado: si da la cara (pared, bordillo alto) la para; si mira hacia donde va (el borde
			# de una rampa o de un escalón por el que se cae) la rueda se queda sin suelo
			if (h.normal as Vector3).dot(dir) < 0.0:
				return {"bloq": float(i - 1) / float(n_p), "normal": h.normal}
			return {}
		if h.is_empty():
			return {}
		# (2026-10-28) ¿es el canto de un escalón (no una cuesta)? Justo detrás del punto de contacto el suelo está
		# mucho más bajo: entonces solo se sube si el escalón no pasa de _escalon() (antes, deprisa, la rueda "subía"
		# por el canto bloques de 40 cm)
		var pc: Vector3 = h.pos
		# Solo un obstáculo que se opone al avance puede ser un escalón.
		# En bajada el rayo puede pasar bajo la rampa y leer el suelo del nivel.
		if (h.normal as Vector3).dot(dir) < -0.01 and pc.y > y - ModeloMoto.R_RUEDA + 0.2:
			var atras := pc - dir * 0.15
			var q := PhysicsRayQueryParameters3D.create(atras + Vector3(0, 0.05, 0), atras - Vector3(0, 3.0, 0), 1)
			q.exclude = _q_rueda.exclude
			var r := get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty():
				# Descuenta la subida continua de la rampa antes de medir el salto.
				var normal_anterior: Vector3 = r.normal
				var recorrido := Rbx.flat(pc - (r.position as Vector3))
				var subida_rampa := -normal_anterior.dot(recorrido) / maxf(normal_anterior.y, 0.45)
				var escalon := pc.y - (r.position as Vector3).y - subida_rampa
				if escalon > 0.15 * 1.8 + 0.25 and escalon > _escalon() + 0.05:
					return {"bloq": float(i - 1) / float(n_p), "normal": h.normal}
		y = float(h.y)
		ult = h
	return ult


## escalón que la rueda puede subir: despacio un bordillo bajo; deprisa algo más alto (de un golpe)
func _es_contacto_bordillo(col: KinematicCollision3D, del: Dictionary, tras: Dictionary) -> bool:
	var punto := col.get_position()
	for contacto in [del, tras]:
		if not contacto.has("pos") or contacto.has("bloq"):
			continue
		var apoyo_rueda: Vector3 = contacto.pos
		if (contacto.normal as Vector3).y < 0.25:
			continue
		if absf(punto.y - apoyo_rueda.y) < 0.16 and Rbx.flat(punto - apoyo_rueda).length() < 0.45:
			return true
	return false


func _extender_rueda_bordillo(h: Dictionary, eje_y: float, dt: float) -> float:
	if not h.has("y") or (h.normal as Vector3).y < 0.98:
		return 0.0
	var hueco := eje_y - float(h.y)
	if hueco <= 0.0 or hueco > SUSP_RECORRIDO * 0.75:
		return 0.0
	var recorrido := minf(hueco, 6.5 * dt)
	h.y = eje_y - recorrido
	return recorrido + 0.001


func _escalon() -> float:
	return lerpf(ESCALON_MAX, ESCALON_RAPIDO, clampf((absf(velocidad()) - 8.0) / 17.0, 0.0, 1.0))


## altura (sobre el suelo de la moto) de lo que tiene justo delante de la rueda delantera
func _altura_obstaculo(dir: Vector3) -> float:
	var del := global_position + adelante() * (BATALLA * 0.5 + ModeloMoto.R_RUEDA * 0.6)
	var mejor := 0.0
	for k: float in [0.4, 1.0, 1.7]:
		var p := del + dir * k
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 40.0, 0), p + Vector3(0, -2.0, 0), 1)
		q.exclude = [get_rid()]
		q.hit_from_inside = true
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty():
			mejor = maxf(mejor, (r.position as Vector3).y - global_position.y)
	return mejor


func _barrer_morro(inicio: Vector3, fin: Vector3) -> Dictionary:
	var espacio := get_world_3d().direct_space_state
	var t := _q_rueda.transform
	t.origin = inicio
	_q_rueda.transform = t
	_q_rueda.motion = Vector3.ZERO
	# cast_motion omite las formas ya solapadas. Si el giro dejó la rueda
	# apenas empotrada, buscar el primer apoyo desde encima de ese mismo eje.
	var solape := espacio.get_rest_info(_q_rueda)
	if not solape.is_empty() and (solape.normal as Vector3).y > 0.42:
		var apoyo_inicial := _tantear(inicio, inicio.y + 1.05, inicio.y - 0.06)
		if apoyo_inicial.has("y"):
			return {
				"fraccion": 0.0, "normal": apoyo_inicial.normal,
				"eje": Vector3(inicio.x, float(apoyo_inicial.y), inicio.z)
			}
	_q_rueda.transform = t
	_q_rueda.motion = fin - inicio
	var fracciones := espacio.cast_motion(_q_rueda)
	_q_rueda.motion = Vector3.ZERO
	if fracciones.size() < 2 or fracciones[1] >= 1.0:
		return {}
	t.origin = inicio.lerp(fin, fracciones[1]) + (fin - inicio).normalized() * 0.035
	_q_rueda.transform = t
	var hit := espacio.get_rest_info(_q_rueda)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.42:
		return {}
	return {"fraccion": fracciones[0], "normal": hit.normal}


var _cil_rueda: CylinderShape3D
var _q_rueda: PhysicsShapeQueryParameters3D
var _tick_exclusiones := -1


## baja el cilindro de una rueda (de canto, en la dirección de la moto) por la vertical de xz, de la altura y_ini a
## y_fin (del eje). {} = nada; {"dentro": true} = empieza metida en algo; si no, {"y", "pos", "normal"}
func _tantear(xz: Vector3, y_ini: float, y_fin: float) -> Dictionary:
	if _q_rueda == null:
		_cil_rueda = CylinderShape3D.new()
		_cil_rueda.radius = ModeloMoto.R_RUEDA
		_cil_rueda.height = 0.36
		_q_rueda = PhysicsShapeQueryParameters3D.new()
		_q_rueda.shape = _cil_rueda
		_q_rueda.collision_mask = 1
	# las ruedas pisan el escenario: ni personas ni otras motos (con esas chocan las formas de la moto)
	# Ambas ruedas y las alternativas de apoyo comparten el mismo paso físico.
	if _tick_exclusiones != Engine.get_physics_frames():
		_tick_exclusiones = Engine.get_physics_frames()
		var ex: Array[RID] = []
		if is_instance_valid(_fisica):
			ex.append(_fisica.get_rid())
		for g in [GRUPO, "jugador"]:
			for o in get_tree().get_nodes_in_group(g):
				if o is CollisionObject3D:
					ex.append((o as CollisionObject3D).get_rid())
		if piloto != null and piloto is CollisionObject3D:
			ex.append((piloto as CollisionObject3D).get_rid())
		_q_rueda.exclude = ex
	var b := Basis(Vector3.UP, rumbo) * Basis(Vector3.BACK, PI * 0.5)
	_q_rueda.transform = Transform3D(b, Vector3(xz.x, y_ini, xz.z))
	_q_rueda.motion = Vector3.ZERO
	var space := get_world_3d().direct_space_state
	# (el barrido no ve lo que ya está metido en la rueda al empezar: eso se mira aparte)
	if not space.intersect_shape(_q_rueda, 1).is_empty():
		return {"dentro": true}
	_q_rueda.motion = Vector3(0, y_fin - y_ini, 0)
	var res := space.cast_motion(_q_rueda)
	if res.size() < 2 or res[1] >= 1.0:
		return {}
	if res[1] <= 0.0:
		return {"dentro": true}
	var y := y_ini + (y_fin - y_ini) * float(res[0])
	_q_rueda.transform = Transform3D(b, Vector3(xz.x, y_ini + (y_fin - y_ini) * float(res[1]), xz.z))
	_q_rueda.motion = Vector3.ZERO
	var info := space.get_rest_info(_q_rueda)
	# (2026-10-28) a veces el punto de contacto no sale a la primera: se mira un pelín más abajo. Antes se suponía
	# suelo plano, y el canto de un bloque (tocado con el "ecuador" de la rueda) se tomaba por suelo y la moto se subía
	for extra in [0.01, 0.03]:
		if not info.is_empty():
			break
		_q_rueda.transform = Transform3D(b, Vector3(xz.x, y_ini + (y_fin - y_ini) * float(res[1]) - extra, xz.z))
		info = space.get_rest_info(_q_rueda)
	if info.is_empty():
		return {"y": y, "pos": Vector3(xz.x, y - ModeloMoto.R_RUEDA, xz.z), "normal": Vector3.UP}
	return {"y": y, "pos": info.point, "normal": info.normal}


## coloca la moto sobre el suelo (al crearla)
func _poner_en_el_suelo() -> void:
	if not is_inside_tree():
		return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 6, 0), global_position - Vector3(0, 30, 0), 1)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		global_position = r.position


## ---------------------------------------------------------------- motor
## El piloto estira cada marcha cuando se pide par. Con poco gas sube antes.
## El retardo del selector impide encadenar cambios en una única sacudida.
func _transmision(dt: float, avance: float, mando: float) -> void:
	_tiempo_cambio = maxf(0.0, _tiempo_cambio - dt)
	var velocidad_motor := maxf(avance, 0.0)
	if not motor_on:
		marcha = 1
		_tiempo_cambio = 0.0
	elif _tiempo_cambio == 0.0 and _toca_tras and not en_aire:
		var carga := gas if not _mano and frenando <= 0.05 else 0.0
		var subir_en := lerpf(0.76, 0.98, carga) * float(MARCHAS[marcha])
		var bajar_en := lerpf(0.52, 0.68, carga) * float(MARCHAS[marcha - 1])
		var anterior := marcha
		if velocidad_motor > subir_en and marcha < MARCHAS.size() - 1 and not _mano:
			marcha += 1
		elif velocidad_motor < bajar_en and marcha > 1:
			marcha -= 1
		if anterior != marcha and piloto != null:
			_tiempo_cambio = DURACION_CAMBIO
			_sentido_cambio = signf(marcha - anterior)
			Efectos.sonido(self, "BikeSwitch", global_position + Vector3.UP, 0.28, 0.76)
	var pulso := sin(PI * _tiempo_cambio / DURACION_CAMBIO)
	selector = _sentido_cambio * pulso * pulso
	var vueltas := minf(1.0, velocidad_motor / float(MARCHAS[marcha]))
	var objetivo := maxf(0.15 + gas * 0.19, vueltas) - 0.08 * absf(selector)
	if not _toca_tras or en_aire:
		objetivo = lerpf(0.15, 1.0, mando)
	elif _mano:
		objetivo = 0.15 # embrague abierto al bloquear la rueda
	rpm = Rbx.damp(rpm, objetivo if motor_on else 0.0, 9.0 if objetivo>rpm else 5.0, dt)


func _paso_motor(dt: float, v_f: float, g_in: float) -> void:
	var va := absf(v_f)
	_transmision(dt, v_f, g_in)
	if motor_on:
		# Dos grabaciones con distinto régimen. El escape toma el relevo al abrir gas.
		var mezcla := smoothstep(0.13, 0.65, rpm + 0.11 * gas)
		var nivel := -11.0 + gas * 4.0 + rpm * 3.0 - absf(selector) * 3.5
		_mezclar_bucle(_audio_motor, sqrt(1.0 - mezcla), nivel, 0.85 + 0.94 * rpm)
		_mezclar_bucle(_audio_escape, sqrt(mezcla), nivel, 0.74 + 0.98 * rpm)
		_ruido_t -= dt
		if _ruido_t <= 0.0:
			_ruido_t = 0.35
			var radio := lerpf(RUIDO_RALENTI, RUIDO_MAX, clampf(rpm * 0.7 + gas * 0.3, 0.0, 1.0))
			Ruido.emitir(self, global_position + Vector3(0, 1.5, 0), radio, "motor", piloto if piloto != null else self)
	elif _audio_motor.playing or _audio_escape.playing:
		_audio_motor.stop()
		_audio_escape.stop()

	# El deslizamiento comparte el umbral de la huella. Rodar tiene su propio bucle.
	var rozamiento := 0.0
	var marca := 0.0
	if piloto != null and not en_aire and not caida:
		var rodar := 0.27 * smoothstep(2.0, 36.0, va)
		var bloqueo := 0.72 if _mano and _toca_tras else 0.0
		var carga := clampf(carga_del + carga_tras, 0.0, 1.0)
		# Filtrar la deriva normal al girar y la cola de la animación del derrape.
		var lateral := absf(vel_h.dot(derecha()))
		var patina := smoothstep(1.6, 5.0, lateral) * smoothstep(0.06, 0.2, lateral / maxf(va, 1.0))
		if _toca_tras:
			marca = maxf(patina, bloqueo) * smoothstep(4.0, 16.0, va) * smoothstep(0.04, 0.4, carga_tras)
		var suelo_seco := 1.0 - smoothstep(0.08, 0.48, profundidad_agua)
		rozamiento = rodar * sqrt(carga) * suelo_seco
		marca *= suelo_seco
	if not suelo_tras.is_empty() and va > 0.35:
		_banda.contacto(self, suelo_tras.pos, adelante(), profundidad_agua > 0.08)
	if marca > 0.04 and not suelo_tras.is_empty():
		if _huella == null:
			_huella = HuellaFrenada.new()
			add_child(_huella)
		_huella.contacto(suelo_tras.pos, suelo_tras.normal, marca)
	elif _huella != null:
		_huella.cortar()
	_nivel_rodadura = Rbx.damp(_nivel_rodadura, rozamiento * (1.0 - marca), 14.0, dt)
	_nivel_arrastre = Rbx.damp(_nivel_arrastre, marca if marca > 0.04 else 0.0, 22.0, dt)
	_nivel_neumatico = _nivel_rodadura + _nivel_arrastre
	var velocidad_audio := smoothstep(0.0, 46.0, va)
	_mezclar_bucle(_audio_neumatico, _nivel_rodadura, -9.0, 0.7 + 0.46 * velocidad_audio)
	_mezclar_bucle(_audio_arrastre, _nivel_arrastre, -7.0, 0.81 + 0.17 * velocidad_audio)


## ---------------------------------------------------------------- atropellos
var _consulta_carenado: PhysicsShapeQueryParameters3D
var _suena_roce_t := -9.0
var _entorno_contacto := SphereShape3D.new()
var _barrido_rueda := BoxShape3D.new()
var _barrido_chasis := BoxShape3D.new()
var _barrido_maletas := BoxShape3D.new()
var _barrido_manillar := BoxShape3D.new()
var _barrido_piloto := BoxShape3D.new()


## La inclinación y el giro desplazan cada volumen de forma diferente.
## Comparar fracciones del paso, no distancias de trayectorias distintas.
func _barrer_contacto_objetivo(mov: Vector3, inicio: Basis, fin: Basis, dt: float) -> Dictionary:
	if mov.length_squared() < 0.000001 and inicio.is_equal_approx(fin):
		return {}
	if _consulta_carenado == null:
		_consulta_carenado = PhysicsShapeQueryParameters3D.new()
		_entorno_contacto.radius = 6.5
		_barrido_rueda.size = Vector3(0.90, 2.14, 2.0)
		_barrido_chasis.size = Vector3(1.26, 1.90, 3.70)
		_barrido_maletas.size = MALETAS
		_barrido_manillar.size = Vector3(2.12, 0.30, 0.42)
		_barrido_piloto.size = Vector3(1.50, 2.15, 0.95)
	_consulta_carenado.collision_mask = 4 | Ragdoll.CAPA
	# La pieza más alejada mide menos de 5.1 desde la raíz. Si el tramo
	# cabe en la esfera, descartar en una sola consulta la calle vacía.
	if mov.length_squared() <= 2.5 * 2.5:
		_consulta_carenado.shape = _entorno_contacto
		_consulta_carenado.exclude = []
		_consulta_carenado.motion = Vector3.ZERO
		_consulta_carenado.transform = Transform3D(Basis.IDENTITY, global_position + mov * 0.5)
		if get_world_3d().direct_space_state.intersect_shape(_consulta_carenado, 1).is_empty():
			return {}
	var medio := inicio.slerp(fin, 0.5)
	var contacto := _barrer_formas(inicio, medio, fin, mov)
	if contacto.get("cuerpo") is RigidBody3D:
		_consulta_carenado.collision_mask = 4
		var de_pie := _barrer_formas(inicio, medio, fin, mov)
		if not de_pie.is_empty():
			contacto = de_pie
	if not contacto.is_empty():
		contacto.recorrido = mov.length() * float(contacto.fraccion)
		contacto.velocidad = contacto.desplazamiento / maxf(dt, 0.0001)
	return contacto


func _barrer_formas(inicio: Basis, medio: Basis, fin: Basis, mov: Vector3) -> Dictionary:
	var primero := {}
	for i in (6 if piloto != null else 5):
		var forma: BoxShape3D
		var centro: Vector3
		match i:
			0, 1:
				forma = _barrido_rueda
				centro = (ModeloMoto.EJE_DEL if i == 0 else ModeloMoto.EJE_TRAS) + Vector3.UP * 0.23
			2:
				forma = _barrido_chasis
				centro = Vector3(0, 1.77, 0.14)
			3:
				forma = _barrido_manillar
				centro = Vector3(0, 3.42, -1.5)
			4:
				forma = _barrido_maletas
				centro = CENTRO_MALETAS
			5:
				forma = _barrido_piloto
				centro = Vector3(0, 3.85, 0.10)
		var pose := Transform3D(medio, global_position + inicio * centro)
		var tramo := mov + fin * centro - inicio * centro
		if tramo.length_squared() < 0.000001:
			continue
		var golpe := _primer_contacto(forma, pose, tramo, inicio, fin, mov)
		if not golpe.is_empty() and (primero.is_empty() or golpe.fraccion < primero.fraccion):
			primero = golpe
	return primero


func _primer_contacto(forma: Shape3D, pose: Transform3D, mov: Vector3, inicio: Basis, fin: Basis, avance: Vector3) -> Dictionary:
	var espacio := get_world_3d().direct_space_state
	var excluir: Array[RID] = [get_rid()]
	_consulta_carenado.shape = forma
	for intento in 4:
		_consulta_carenado.exclude = excluir
		var hit := _contacto_en_tramo(espacio, pose, mov)
		if hit.is_empty():
			return {}
		var contacto := instance_from_id(hit.collider_id) as CollisionObject3D
		if not is_instance_valid(contacto):
			return {}
		var normal := Rbx.flat(hit.normal).normalized()
		if normal.is_zero_approx() and contacto is RigidBody3D:
			normal = -mov.normalized()
		var fraccion := clampf(float(hit.recorrido) / mov.length(), 0.0, 1.0)
		var radio: Vector3 = pose.basis.transposed() * (hit.point - global_position - avance * fraccion)
		var desplazamiento := avance + fin * radio - inicio * radio
		if normal.is_zero_approx() or normal.dot(desplazamiento) >= -0.0001:
			# Una pieza que ya queda atrás no debe ocultar al siguiente zombi.
			excluir.append(contacto.get_rid())
			continue
		var linea := PhysicsRayQueryParameters3D.create(pose.origin - mov.normalized() * 0.20, hit.point, 1)
		linea.exclude = [get_rid()]
		linea.hit_from_inside = true
		if not espacio.intersect_ray(linea).is_empty():
			return {}
		return {"cuerpo": contacto, "punto": hit.point, "normal": normal, "fraccion": fraccion, "desplazamiento": desplazamiento}
	return {}


func _contacto_en_tramo(espacio: PhysicsDirectSpaceState3D, pose: Transform3D, mov: Vector3) -> Dictionary:
	_consulta_carenado.transform = pose
	_consulta_carenado.motion = Vector3.ZERO
	var info := espacio.get_rest_info(_consulta_carenado)
	if not info.is_empty():
		info.recorrido = 0.0
		return info
	var ampliado := mov + mov.normalized() * 0.025
	_consulta_carenado.motion = ampliado
	var fraccion := espacio.cast_motion(_consulta_carenado)
	_consulta_carenado.motion = Vector3.ZERO
	if fraccion.size() < 2 or fraccion[1] >= 1.0:
		return {}
	var cerca := pose
	cerca.origin += ampliado * fraccion[1] + mov.normalized() * 0.035
	_consulta_carenado.transform = cerca
	info = espacio.get_rest_info(_consulta_carenado)
	if not info.is_empty():
		info.recorrido = ampliado.length() * fraccion[0]
	return info


func _atropellar_contacto(cuerpo: CollisionObject3D, punto: Vector3, normal: Vector3, v_contacto: Vector3) -> float:
	var objetivo: Node = cuerpo.get_meta("objetivo", cuerpo)
	if not objetivo.has_method("recibir_danio"):
		objetivo = cuerpo.get_parent()
	if not is_instance_valid(objetivo) or not objetivo.is_in_group("objetivos"):
		return 0.0
	var v_objetivo := Vector3.ZERO
	if cuerpo is RigidBody3D or cuerpo is CharacterBody3D:
		v_objetivo = cuerpo.linear_velocity if cuerpo is RigidBody3D else cuerpo.velocity
	var velocidad_impacto := maxf(0.0, -(v_contacto - v_objetivo).dot(normal))
	var id := objetivo.get_instance_id()
	var intervalo := 0.13 if objetivo.en_pie() and velocidad_impacto < ATROPELLO_MIN else 0.42
	if velocidad_impacto < 0.12 or _reloj - float(_golpeados.get(id, -9.0)) < intervalo:
		return 0.0
	_golpeados[id] = _reloj
	var direccion := -Rbx.flat(normal).normalized()
	if direccion.is_zero_approx():
		direccion = Rbx.flat(_vel_antes).normalized()
	if not objetivo.en_pie():
		var pieza_caida: String = cuerpo.get_meta("pieza", Jugador.pieza_cercana(objetivo.rig, punto))
		objetivo.recibir_danio(velocidad_impacto * 0.45, pieza_caida, Vector3.ZERO)
		var caido: Ragdoll = objetivo.get("_ragdoll")
		if is_instance_valid(caido):
			caido.contacto_moto(pieza_caida, punto, direccion * velocidad_impacto * 0.19)
		_golpe_susp(1.2, 0.8)
		return clampf(velocidad_impacto * 0.002, 0.01, 0.06)
	if velocidad_impacto < ATROPELLO_MIN:
		objetivo.empujar(direccion * (1.3 + velocidad_impacto * 0.84), 0.22)
		_golpe_susp(minf(velocidad_impacto * 0.17, 1.0), 0.45)
		if _reloj - _suena_roce_t > 0.28:
			_suena_roce_t = _reloj
			Efectos.sonido(self, "Blunt", punto, clampf(velocidad_impacto * 0.055, 0.08, 0.38))
		return lerpf(0.08, 0.14, velocidad_impacto / ATROPELLO_MIN)
	var pieza := Jugador.pieza_cercana(objetivo.rig, punto)
	# El centro del peatón respecto al eje decide por qué lado sale. Si
	# está centrado, usar su marcha o el apoyo golpeado para romper la simetría.
	var lateral := derecha()
	var desvio: float = (objetivo.centro() - global_position).dot(lateral)
	if absf(desvio) < 0.06:
		desvio = v_objetivo.dot(lateral)
		if absf(desvio) < 0.06:
			desvio = 1.0 if pieza.begins_with("Left") else -1.0
	var frontal := smoothstep(0.55, 0.95, absf(direccion.dot(adelante())))
	var salida := (direccion + lateral * signf(desvio) * frontal * 0.26).normalized()
	var impulso := salida * velocidad_impacto * 0.77 + Vector3.UP * velocidad_impacto * 0.13
	var danio := (velocidad_impacto - 4.5) * 2.45
	var murio: bool = objetivo.recibir_danio(danio, pieza, impulso, true) if objetivo is Zombi else objetivo.recibir_danio(danio, pieza, impulso)
	if not murio and objetivo.en_pie():
		objetivo.derribar(impulso, 2.5)
	var rd: Ragdoll = objetivo.get("_ragdoll")
	if is_instance_valid(rd):
		# Transferir velocidad a todas las piezas antes del siguiente paso de
		# Jolt para que la rueda no adelante las piernas mientras gira el torso.
		var traslado := impulso * lerpf(0.72, 1.0, frontal)
		rd.contacto_moto(pieza, punto, impulso * 0.35, traslado)
	atropellos += 1
	_golpe_susp(3.0, 2.0)
	var intensidad := smoothstep(ATROPELLO_MIN, 42.0, velocidad_impacto)
	Efectos.blood_at(self, punto, direccion + Vector3.UP * 0.26, lerpf(0.48, 1.85, intensidad), 1.0, 0.84, Efectos.Patron.ATROPELLO)
	Efectos.sonido(self, "Blunt", punto, 1.4, 0.75)
	Ruido.emitir(self, punto, C.RUIDO.GolpeContundente, Ruido.GOLPE, piloto if piloto != null else self)
	return clampf(0.07 + velocidad_impacto * 0.002, 0.08, 0.19)


## ---------------------------------------------------------------- aspecto
func _visual(dt: float) -> void:
	if n.is_empty():
		return
	var cuerpo: Node3D = n.cuerpo
	# cabeceo (morro arriba +) y giro sobre el eje longitudinal (+ inclinación = arriba hacia la izquierda)
	# el peso aplasta los neumáticos (más con piloto y al comprimirse la suspensión); el aplastado lo hace el
	# shader del neumático contra el plano del suelo
	var hundido := 0.0
	if not en_aire and caida_k < 0.5:
		hundido = HUNDIDO * (1.6 if piloto != null else 1.0) + clampf(susp, -0.1, 0.4) * 0.12
	if not caida:
		cuerpo.transform = Transform3D(Basis(Vector3.RIGHT, cabeceo) * Basis(Vector3.BACK, inclinacion), Vector3(0, -hundido, 0)) * _susp_cf()
		_susp_ruedas()
	(n.giro as Node3D).rotation = Vector3(0, direccion, 0)
	# Una rueda sin apoyo conserva su velocidad angular. Solo la trasera
	# recibe par del motor y el freno de mano.
	var rodadura := velocidad() / ModeloMoto.R_RUEDA
	if _toca_del:
		_omega_del = rodadura
	else:
		_omega_del = move_toward(_omega_del, 0.0, (0.8 + (0.0 if _mano else 48.0 * frenando)) * dt)
	if _toca_tras:
		_omega_tras = rodadura * (1.0 - 0.88 * derrapando) if not _mano else 0.0
	elif motor_on and gas > 0.05 and frenando < 0.05:
		_omega_tras = move_toward(_omega_tras, VMAX / ModeloMoto.R_RUEDA, 55.0 * gas * dt)
	else:
		_omega_tras = move_toward(_omega_tras, 0.0, (2.0 + 65.0 * frenando) * dt)
	if caida_k <= 0.5:
		_giro_delantero += _omega_del * dt
		_giro_ruedas += _omega_tras * dt
	(n.rueda_tras as Node3D).rotation.x = -_giro_ruedas
	(n.rueda_del as Node3D).rotation.x = -_giro_delantero
	_neumatico(n.get("neu_del"), suelo_del, _giro_delantero)
	_neumatico(n.get("neu_tras"), suelo_tras)
	(n.pata as Node3D).visible = aparcada
	(n.luz as Light3D).visible = luces and motor_on
	# cartel "[F] Subir" cuando el jugador está cerca a pie
	var cartel: Label3D = n.cartel
	var mostrar := false
	if piloto == null and not levantando and is_inside_tree():
		var j := get_tree().get_first_node_in_group("jugador") as Jugador
		if j and j.moto == null and j.moto_cercana() == self:
			mostrar = true
			cartel.text = "[F] Levantar la moto" if caida else "[F] Subir a la moto"
	cartel.visible = mostrar
	cartel.global_position = global_position + Vector3(0, 4.8, 0)
	ModeloMoto.mandos_visuales(n, motor_on and not caida, luces, frenando, derrapando, rpm)


## lo que la suspensión baja y cabecea el cuerpo (chasis, depósito, piloto) sobre las ruedas, en el sistema de la moto.
## Respecto a la moto "de catálogo" (la del modelo), que es como queda con el peso del piloto
func _susp_cf() -> Transform3D:
	if caida or caida_k > 0.01:
		return Transform3D.IDENTITY
	var sag := SUSP_SAG_PILOTO
	var cd := sus_d - sag
	var ct := sus_t - sag
	var ey := ModeloMoto.EJE_DEL.y
	var th := (ct - cd) / BATALLA
	return Transform3D(Basis.IDENTITY, Vector3(0, ey - (cd + ct) * 0.5, 0)) * Transform3D(Basis(Vector3.RIGHT, th), Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, Vector3(0, -ey, 0))


## las ruedas se quedan en el suelo: la de delante sube por las barras de la horquilla y la de atrás con el basculante
func _susp_ruedas() -> void:
	var s_inv := _susp_cf().affine_inverse()
	var desl = n.get("deslizante")
	if desl != null:
		var u := (ModeloMoto.PIPA - ModeloMoto.EJE_DEL).normalized()
		var q_d := s_inv * ModeloMoto.EJE_DEL
		(desl as Node3D).position = Vector3(0, (q_d - ModeloMoto.EJE_DEL).dot(u), 0)
	var basc = n.get("basculante")
	if basc != null:
		var v0 := ModeloMoto.EJE_TRAS - ModeloMoto.PIVOTE_BASC
		var v1 := s_inv * ModeloMoto.EJE_TRAS - ModeloMoto.PIVOTE_BASC
		(basc as Node3D).rotation = Vector3(atan2(v0.y, v0.z) - atan2(v1.y, v1.z), 0, 0)
		for am in n.get("amortiguadores", []):
			ModeloMoto.amortiguador(am, basc)


## parámetros del shader del neumático: el plano del suelo bajo esa rueda y el giro (para el dibujo)
func _neumatico(neu, sup: Dictionary, giro: float = _giro_ruedas) -> void:
	if neu == null:
		return
	var mat := (neu as MeshInstance3D).material_override as ShaderMaterial
	if sup.is_empty() or en_aire or caida_k > 0.3:
		# en el aire (o tumbada): sin aplastar
		mat.set_shader_parameter("plano", Vector4(0, 1, 0, -100000.0))
	else:
		var nn: Vector3 = (sup.normal as Vector3).normalized()
		mat.set_shader_parameter("plano", Vector4(nn.x, nn.y, nn.z, nn.dot(sup.pos)))
	var carga := carga_del if neu == n.neu_del else carga_tras
	mat.set_shader_parameter("carga", carga if not caida and not en_aire and not sup.is_empty() else 0.0)
	mat.set_shader_parameter("giro", fposmod(giro, TAU))


## ---------------------------------------------------------------- bucles de campo
func _emisor_motor(nombre: String, posicion: Vector3, alcance: float) -> AudioEspacial:
	var audio := AudioEspacial.new()
	var bucle := (load("res://sonidos/" + nombre + ".ogg") as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	bucle.loop = true
	audio.stream = bucle
	audio.position = posicion
	audio.unit_size = alcance
	audio.max_distance = 700.0 if alcance >= 14.0 else 180.0
	add_child(audio)
	return audio


func _mezclar_bucle(emisor: AudioEspacial, amplitud: float, nivel: float, tono: float) -> void:
	if amplitud < 0.009:
		if emisor.playing:
			emisor.detener()
		return
	emisor.nivel_fuente_db = nivel + linear_to_db(amplitud)
	emisor.pitch_scale = tono
	if not emisor.playing:
		emisor.reproducir()


## ---------------------------------------------------------------- caída con física
var _fisica: RigidBody3D = null
var _fisica_quieta := 0.0
var _lev_desde := Transform3D.IDENTITY
var _lev_hasta := Transform3D.IDENTITY
var _giro_fisica := 0.0
var _golpe_caida := {}          # el golpe que la tira (para caer según él): {tipo, v, normal, impacto}


func _crear_fisica() -> void:
	if _huella != null:
		_huella.cortar()
	if _fisica != null:
		return
	var cpo := cuerpo_cf()
	var b := RigidBody3D.new()
	b.name = "MotoFisica"
	b.top_level = true
	b.mass = 25.0
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = Vector3(0, 1.7, 0.1)
	var mat := PhysicsMaterial.new()
	mat.friction = 0.55
	mat.bounce = 0.08
	b.physics_material_override = mat
	b.linear_damp = 0.05
	b.angular_damp = 0.22
	b.continuous_cd = true
	b.collision_layer = 1
	b.set_meta("superficie_audio", "Metal")
	b.collision_mask = 1 | 4 | 16
	_formar_chasis(b)
	b.transform = cpo
	add_child(b)
	_fisica = b
	# sin las formas de la moto "conducible" (chocarían con la física)
	for fm in _formas:
		(fm[0] as CollisionShape3D).disabled = true
	# la velocidad que llevaba, y un giro hacia el lado al que cae (y el de la curva)
	var adel := adelante()
	b.linear_velocity = vel_mundo()
	b.angular_velocity = adel * (-caida_lado * clampf(1.2 + vel_h.length() * 0.04, 1.2, 3.0) * lerpf(0.8, 1.25, randf())) \
		+ derecha() * lerpf(-0.6, 0.6, randf()) + Vector3(0, yaw_rate + lerpf(-0.5, 0.5, randf()), 0)
	_caida_segun_golpe(b)
	_v_fisica_prev = b.linear_velocity
	_fisica_quieta = 0.0
	_fisica_t = 0.0
	_giro_fisica = velocidad() / ModeloMoto.R_RUEDA
	vel_h = Vector3.ZERO
	vel_v = 0.0


func _formar_chasis(b: PhysicsBody3D) -> void:
	# forma: chasis, las dos ruedas, el manillar y los estribos (de eso se apoya una moto tumbada)
	_forma_caja(b, Vector3(0.95, 1.6, 3.2), Vector3(0, 2.1, 0.2))
	for lado in ["del", "tras"]:
		var z := ModeloMoto.EJE_DEL.z if lado == "del" else ModeloMoto.EJE_TRAS.z
		var cs := CollisionShape3D.new()
		cs.name = "Rueda_" + lado
		var cil := CylinderShape3D.new()
		cil.radius = ModeloMoto.R_RUEDA
		cil.height = 0.42
		cs.shape = cil
		cs.set_meta("superficie_audio", "Rubber")
		cs.transform = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, ModeloMoto.R_RUEDA, z))
		b.add_child(cs)
	_forma_caja(b, MALETAS, CENTRO_MALETAS)
	# El faro y la horquilla reciben el peso si sigue girando sobre el morro.
	_forma_caja(b, Vector3(0.53, 1.24, 0.70), Vector3(0, 2.28, -2.19))
	_forma_caja(b, Vector3(0.92, 0.7, 0.56), Vector3(0, 3.08, -2.14))
	_forma_caja(b, Vector3(1.95, 0.16, 0.3), Vector3(0, 3.42, -1.5))
	_forma_caja(b, Vector3(1.6, 0.14, 0.3), Vector3(0, ModeloMoto.ESTRIBO.y, ModeloMoto.ESTRIBO.z))


func _forma_caja(b: PhysicsBody3D, tam: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	cs.position = pos
	b.add_child(cs)
	return cs


func _quitar_fisica() -> void:
	if _fisica != null:
		_fisica.queue_free()
		_fisica = null
	for fm in _formas:
		(fm[0] as CollisionShape3D).disabled = false
	(n.cuerpo as Node3D).transform = Transform3D.IDENTITY


## dónde y hacia dónde queda de pie (en la pata) si la levantan: [posición en el suelo, rumbo]
func _pose_de_pie(permitir_reubicar := true) -> Array:
	var cpo := cuerpo_cf()
	var p := cpo * Vector3(0, 0, 0.1)
	var adel := Rbx.flat(-cpo.basis.z)
	if adel.length() < 0.2:
		adel = adelante()
	adel = adel.normalized()
	var giro := atan2(-adel.x, -adel.z)
	# (2026-10-29) de pie tiene que caber: las dos ruedas sobre algo (no metidas en un bloque) y sin mucho desnivel
	# entre ellas. Se prueba donde está y, si no cabe, un poco más adelante/atrás y algo girada. Antes, tumbada en el
	# hueco entre dos bloques, se ponía de pie con una rueda dentro del bloque, daba vueltas y atravesaba el suelo
	var rumbo0 := rumbo
	var mejor := []
	for dg in ([0.0, 0.35, -0.35, 0.7, -0.7, PI * 0.5, -PI * 0.5, PI] if permitir_reubicar else [0.0, 0.18, -0.18, 0.35, -0.35]):
		var g2: float = giro + dg
		rumbo = g2
		var f2 := Vector3(-sin(g2), 0, -cos(g2))
		for dd in ([0.0, 0.8, -0.8, 1.6, -1.6, 2.6, -2.6] if permitir_reubicar else [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]):
			var c := p + f2 * float(dd)
			var hd := _tantear(c + f2 * (BATALLA * 0.5), p.y + 3.0, p.y - 4.0)
			var ht := _tantear(c - f2 * (BATALLA * 0.5), p.y + 3.0, p.y - 4.0)
			if hd.is_empty() or ht.is_empty() or hd.has("dentro") or ht.has("dentro"):
				continue
			if (hd.normal as Vector3).y < 0.8 or (ht.normal as Vector3).y < 0.8:
				continue
			if absf(float(hd.y) - float(ht.y)) > 0.5:
				continue
			var destino := Vector3(c.x, maxf(float(hd.y), float(ht.y)) - ModeloMoto.R_RUEDA, c.z)
			if not permitir_reubicar:
				var q := PhysicsShapeQueryParameters3D.new()
				var chasis: CollisionShape3D = _formas[0][0]
				q.shape = chasis.shape
				q.transform = Transform3D(Basis(Vector3.UP, g2) * Basis(Vector3.BACK, 0.2), destino) * (_formas[0][1] as Transform3D)
				q.collision_mask = 1
				q.exclude = exclusion_levantar()
				if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
					continue
			mejor = [destino, g2]
			break
		if not mejor.is_empty():
			break
	rumbo = rumbo0
	if not mejor.is_empty() or not permitir_reubicar:
		return mejor
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 4.0, p.z), Vector3(p.x, p.y - 8.0, p.z), 1)
	var ex: Array[RID] = [get_rid()]
	if _fisica != null:
		ex.append(_fisica.get_rid())
	q.exclude = ex
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = (r.position as Vector3).y if not r.is_empty() else p.y
	return [Vector3(p.x, y, p.z), giro]


## tumbada (con física) o mientras la levantan
func actualizar_levantamiento(progreso: float) -> void:
	if levantando:
		lev_k = progreso
		_paso_fisica(0.0)


func _paso_fisica(dt: float) -> void:
	var cuerpo: Node3D = n.cuerpo
	if levantando:
		# el jugador la levanta: de la postura en que quedó a de pie en la pata
		caida_k = 1.0 - Rbx.smooth(lev_k)
		var k := Rbx.smooth(lev_k)
		var t := _lev_desde.interpolate_with(_lev_hasta, k)
		var raiz := Transform3D(Basis(Vector3.UP, rumbo), t.origin)
		global_transform = raiz
		cuerpo.global_transform = t
		_visual_ruedas(dt)
		return
	var b := _fisica
	var bt := b.global_transform
	# La raíz lógica sigue al rígido. La búsqueda de un sitio para enderezarla se reserva para F.
	var direccion_plana := Rbx.flat(-bt.basis.z)
	if direccion_plana.length_squared() > 0.04:
		rumbo = atan2(-direccion_plana.x, -direccion_plana.z)
	global_transform = Transform3D(Basis(Vector3.UP, rumbo), bt.origin)
	cuerpo.global_transform = bt
	inclinacion = asin(clampf(-(Basis(Vector3.UP, rumbo).inverse() * bt.basis.y).x, -1.0, 1.0))
	caida_k = 1.0
	var v := b.linear_velocity
	if v.length() > 7.0 and _cerca_del_suelo(bt):
		_chispa_t -= dt
		if _chispa_t <= 0.0:
			_chispa_t = 0.05
			var pos := bt * Vector3(0, 0.6, 0)
			Efectos.burst(self, pos, Vector3.UP - v.normalized() * 0.6, Color(1.0, 0.75, 0.3), 6, 16.0, 0.25, 0.35, 35.0)
	_audio_motor.stop()
	_audio_escape.stop()
	_audio_neumatico.stop()
	_audio_arrastre.stop()
	_nivel_arrastre = 0.0
	_nivel_rodadura = 0.0
	_nivel_neumatico = 0.0
	# golpes contra el suelo (ruido de chapa)
	var dv := (v - _v_fisica_prev).length()
	if dv > 6.0 and _reloj - _contacto_t > 0.2:
		_contacto_t = _reloj
		Efectos.sonido(self, "Blunt", bt * Vector3(0, 1.5, 0), clampf(dv / 15.0, 0.3, 1.5), 0.45 + randf() * 0.15)
	_v_fisica_prev = v
	# las ruedas siguen girando y se van frenando
	_giro_fisica = move_toward(_giro_fisica, 0.0, 6.0 * dt)
	_giro_ruedas += _giro_fisica * dt
	_giro_delantero += _giro_fisica * dt
	_visual_ruedas(dt)
	# sin nadie que la sujete, de pie no se aguanta: el peso la vence hacia un lado (equilibrio inestable;
	# la simulación sola podría dejarla en equilibrio sobre las dos ruedas)
	_fisica_t += dt
	# parada: se queda como esté. Si después de caer sigue de pie (encajada contra algo), se pone en la pata
	if v.length() < 0.4 and b.angular_velocity.length() < 0.4:
		_fisica_quieta += dt
		if _fisica_quieta > 0.6 and _fisica_t > 3.0 and bt.basis.y.y > 0.85:
			levantar()
	else:
		_fisica_quieta = 0.0
	(n.luz as Light3D).visible = false
	(n.pata as Node3D).visible = false


var _v_fisica_prev := Vector3.ZERO


## (en el paso de física: sin nadie que la sujete, de pie no se aguanta y el peso la vence hacia un lado)
func _physics_process(dt: float) -> void:
	# El piloto y la moto comparten el mismo paso para conservar el acople al asiento.
	if not is_instance_valid(piloto):
		piloto = null
		_desactivar_contacto_piloto()
		if _ultimo_paso_fisico != Engine.get_physics_frames():
			paso(dt, {})
	if _fisica == null or _fisica.freeze:
		return
	var bt := _fisica.global_transform
	if bt.basis.y.y > 0.5:
		var eje := -bt.basis.z.normalized()
		_fisica.apply_torque(eje * (-caida_lado) * _fisica.mass * 14.0 * clampf((bt.basis.y.y - 0.5) * 3.0, 0.3, 1.0))
var _fisica_t := 0.0


func _cerca_del_suelo(bt: Transform3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(bt * Vector3(0, 1.5, 0), bt * Vector3(0, 1.5, 0) + Vector3(0, -2.6, 0), 1)
	q.exclude = [get_rid(), _fisica.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _visual_ruedas(_dt: float) -> void:
	(n.rueda_tras as Node3D).rotation.x = -_giro_ruedas
	(n.rueda_del as Node3D).rotation.x = -_giro_delantero
	_neumatico(n.get("neu_del"), {}, _giro_delantero)
	_neumatico(n.get("neu_tras"), {})
	var cartel: Label3D = n.cartel
	var mostrar := false
	if not levantando and is_inside_tree():
		var j := get_tree().get_first_node_in_group("jugador") as Node3D
		if j and j.get("moto") == null and (j.global_position - (n.cuerpo as Node3D).global_position).length() < ALCANCE_SUBIR + 1.0 \
				and de_lado(j.global_position):
			mostrar = true
			cartel.text = "[F] Levantar la moto"
	cartel.visible = mostrar
	cartel.global_position = (n.cuerpo as Node3D).global_position + Vector3(0, 3.5, 0)
	ModeloMoto.mandos_visuales(n, motor_on and not caida, luces, frenando, derrapando, rpm)
