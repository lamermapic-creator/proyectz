class_name DirectorZombis
extends Node3D
## Director de zombis (guía en docs/RUIDO_Y_ZOMBIS.md):
## · Hornea la malla de navegación del nivel al cargarlo (a partir de la colisión del escenario, capa 1).
## · Coloca zombis (crear_zombi) y, si "reaparecer" está activo, los repone un rato después de morir.
## · Red de seguridad del nivel: si el jugador se cae del mapa (ZConfig.WORLD.FondoMundo), muere y el nivel
##   se reinicia, en vez de caer para siempre.
## · Teclas de depuración (solo en desarrollo): F6 ver los ruidos, el cono de visión y el estado de los
##   zombis, F7 zombis sordos y F8 zombis ciegos (para probar otras cosas sin que te molesten).
## Uso desde un nivel:
##   var dz := DirectorZombis.new(); add_child(dz); dz.preparar($Geometria); dz.crear_zombi(pies, giro)

signal zombi_creado(z: Zombi)

const C = preload("res://scripts/config/zconfig.gd")

## malla de navegación (en studs). La celda decide la precisión y lo que tarda en hornearse.
const CELDA := 0.5
const ALTO_CELDA := 0.25

## nivel de pruebas: un zombi muerto vuelve a aparecer en su sitio pasado este tiempo
@export var reaparecer := true
@export var reaparecer_tras := 20.0

var _turno := 0
var region: NavigationRegion3D
var tiempo_horneado_ms := 0.0

## Memoria compartida de la jauría: última observación, nunca la posición en vivo
## si nadie está viendo al jugador.
var jauria_pos := Vector3.ZERO
var jauria_vel := Vector3.ZERO
var jauria_t := -99.0
var jauria_confianza := 0.0
var jauria_saltos := 0
var jauria_gen := 0
var _jauria_roles_t := -99.0
var reloj_jauria := 0.0
## Puntos de búsqueda reclamados: cada entrada {zombi, pos, t}
var _busqueda_claims: Array[Dictionary] = []
## Lista de zombis reutilizada: se reconstruye al crear o perder uno, no en cada tick.
var _zombis_cache: Array[Zombi] = []
var _zombis_sucio := true
## Avisos pendientes del tick. Se vacían juntos para no repetir rayos por cada origen.
var _cola_alertas: Array[Dictionary] = []
var _entregando := false
var _roles_activos := false
## Coordinación de distracciones: se agrupa al oír, no en cada fotograma.
var _dist_oyentes := {} # oyente -> pista aceptada al oír ese impacto
var _dist_foco := Vector3.ZERO
var _dist_pendiente := false
## Contención al perder de vista: vigías y buscadores, con tiempo acotado.
var _contencion_activa := false
var _contencion_t := -99.0
var _perdidas := {} # testigo -> pista al perder la visión


## Hornea la navegación con la geometría (StaticBody3D, capa 1) que cuelga de "geometria".
## limites: si se da, solo se hornea esa zona (más rápido en mapas grandes).
func preparar(geometria: Node3D, limites := AABB()) -> void:
	var t0 := Time.get_ticks_msec()
	var nm := NavigationMesh.new()
	nm.cell_size = CELDA
	nm.cell_height = ALTO_CELDA
	# el zombi: 5.5 studs de alto, 1 de radio; sube escalones como el jugador (PASO_MAX = 1.25)
	nm.agent_height = 5.5
	nm.agent_radius = 1.0
	nm.agent_max_climb = 1.25
	nm.agent_max_slope = 46.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1 # solo el escenario (no maniquíes ni zonas de impacto)
	if limites.has_volume():
		nm.filter_baking_aabb = limites
	var datos := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, datos, geometria)
	NavigationServer3D.bake_from_source_geometry_data(nm, datos)
	instalar_navegacion(nm)
	tiempo_horneado_ms = Time.get_ticks_msec() - t0


## Las regiones generadas en edición y en partida usan el mismo registro.
func instalar_navegacion(nm: NavigationMesh) -> void:
	tiempo_horneado_ms = 0
	# el mapa tiene que usar la misma celda que la malla
	var mapa := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(mapa, nm.cell_size)
	NavigationServer3D.map_set_cell_height(mapa, nm.cell_height)
	if region != null and is_instance_valid(region):
		region.free()
	region = NavigationRegion3D.new()
	region.name = "Navegacion"
	region.navigation_mesh = nm
	add_child(region)


## Pone un zombi con los pies en "pies" (studs, coordenadas del mundo) mirando hacia "giro_grados".
func crear_zombi(pies: Vector3, giro_grados := 0.0, deambula := true) -> Zombi:
	var z := Zombi.new()
	z.name = "Zombi_%d" % get_child_count()
	z.deambula = deambula
	z.flanco = [0, -1, 1][_turno % 3]
	_turno += 1
	z.position = pies + Vector3(0, Zombi.CENTRO, 0) - global_position
	z.rotation.y = deg_to_rad(giro_grados)
	add_child(z)
	z.murio.connect(_al_morir.bind(pies, giro_grados, deambula))
	_zombis_cache.append(z)
	zombi_creado.emit(z)
	return z


func zombis() -> Array[Node]:
	return get_tree().get_nodes_in_group("zombis")


func _al_morir(_z: Zombi, pies: Vector3, giro: float, deambula: bool) -> void:
	_zombis_sucio = true
	if reaparecer:
		get_tree().create_timer(reaparecer_tras, false).timeout.connect(_reaparecer.bind(pies, giro, deambula))


func _reaparecer(pies: Vector3, giro: float, deambula: bool) -> void:
	crear_zombi(pies, giro, deambula)


## ---------------------------------------------------------------- fondo del mundo
var _j: Node3D = null
var _inicio_j = null            # dónde estaban los pies del jugador al empezar (Vector3 o null)


## RED DE SEGURIDAD (2026-11-10): el suelo del nivel tiene bordes y nada paraba la caída (a los 12 s el jugador iba
## por y = -1374, vivo y sin reinicio). Por debajo de FondoMundo recibe un daño mortal por el contrato de siempre
## (Jugador.recibir_danio): muere y el nivel se reinicia solo. Con el truco "invencible" no puede morir: vuelve al
## punto de partida. No toca jugador.gd; si algún día el Jugador trae su propio fondo, esto se puede quitar.
func _physics_process(dt: float) -> void:
	# Una sola medida de luz por tick, reutilizada por todos los zombis y por sistemas futuros.
	reloj_jauria += dt
	ExposicionLuz.factor_jugador(self)
	if not _cola_alertas.is_empty():
		_entregar_alertas()
	_paso_jauria(dt)
	if not is_instance_valid(_j):
		_j = get_tree().get_first_node_in_group("jugador") as Node3D
		if _j == null:
			return
		_inicio_j = _j.global_position - Vector3(0, Zombi.CENTRO, 0)
	if _j.global_position.y >= float(C.WORLD.FondoMundo) or float(_j.get("health")) <= 0.0:
		return
	if _j.get("invencible") == true:
		if _j.has_method("teletransportar"):
			_j.call("teletransportar", _inicio_j, 0.0)
		return
	if _j.has_method("notify"):
		_j.call("notify", "Te has caído del mapa")
	if _j.has_method("recibir_danio"):
		_j.call("recibir_danio", 1e6) # (sin "desde": un daño sin origen no se puede bloquear)


## Factor lumínico cacheado del jugador (1.0 si el nivel no tiene CicloDiaNoche).
func factor_luz_jugador() -> float:
	return ExposicionLuz.factor_jugador(self)


func en_sombra_jugador() -> bool:
	return ExposicionLuz.en_sombra_jugador(self)


## ---------------------------------------------------------------- jauría
func _paso_jauria(dt: float) -> void:
	if not _busqueda_claims.is_empty():
		_limpiar_claims()
	if jauria_confianza > 0.0:
		jauria_confianza = maxf(0.0, jauria_confianza - float(C.ZOMBI.JauriaDecae) * dt)
		if _ahora() - jauria_t > float(C.ZOMBI.JauriaMemoria) or jauria_confianza <= 0.02:
			jauria_confianza = 0.0
	if _contencion_activa and _ahora() - _contencion_t > float(C.ZOMBI.ContencionTiempo) + 1.0:
		_soltar_contencion()
	if not _roles_activos and jauria_confianza <= 0.02 and not _contencion_activa:
		return
	if _ahora() - _jauria_roles_t >= float(C.ZOMBI.JauriaFlancoCada):
		_jauria_roles_t = _ahora()
		asignar_roles_jauria()


func _refrescar_zombis() -> void:
	if not _zombis_sucio:
		return
	_zombis_sucio = false
	_zombis_cache.clear()
	for n in zombis():
		var z := n as Zombi
		if z != null and is_instance_valid(z):
			_zombis_cache.append(z)


func _vivos() -> Array[Zombi]:
	_refrescar_zombis()
	if _zombis_cache.is_empty():
		return _zombis_cache
	var vivos: Array[Zombi] = []
	var cambio := false
	for z in _zombis_cache:
		if z != null and is_instance_valid(z):
			vivos.append(z)
		else:
			cambio = true
	if cambio:
		_zombis_cache = vivos
	return _zombis_cache


func _ahora() -> float:
	return reloj_jauria


## Confianza vigente del rastro compartido (con decaimiento temporal).
func confianza_jauria() -> float:
	if jauria_confianza <= 0.0:
		return 0.0
	if _ahora() - jauria_t > float(C.ZOMBI.JauriaMemoria):
		return 0.0
	return jauria_confianza


## Instantánea compartida. No consulta la posición actual del jugador.
func posicion_jauria() -> Vector3:
	return jauria_pos


func velocidad_jauria() -> Vector3:
	return jauria_vel


## Un zombi que ve (o acaba de perder) al jugador comparte la última observación.
## saltos = 0 en el origen; los receptores pueden relevar hasta JauriaSaltos.
## La memoria se actualiza al momento; la entrega a vecinos se agrupa en el vaciado.
func compartir_alerta(origen: Zombi, pos: Vector3, vel: Vector3, confianza: float, saltos: int, gen := 0) -> int:
	if origen == null or not origen.en_pie():
		return gen
	if saltos > int(C.ZOMBI.JauriaSaltos):
		return gen
	var ahora := _ahora()
	if gen <= 0:
		if ahora - jauria_t > float(C.ZOMBI.JauriaMemoria) * 0.5 or confianza >= jauria_confianza:
			jauria_gen += 1
		gen = jauria_gen
	# La memoria guarda la instantánea observada, no un seguimiento en vivo.
	if saltos == 0 or confianza >= jauria_confianza:
		jauria_pos = pos
		jauria_vel = vel
		jauria_t = ahora
		jauria_confianza = confianza
		jauria_saltos = saltos
	_cola_alertas.append({
		"origen": origen, "pos": pos, "vel": vel, "confianza": confianza, "saltos": saltos, "gen": gen
	})
	_roles_activos = true
	_entregar_alertas()
	return gen


## Quien ya ve sostiene la instantánea sin abrir otra oleada de avisos.
func sostener_observacion(pos: Vector3, vel: Vector3, confianza: float) -> void:
	jauria_pos = pos
	jauria_vel = vel
	jauria_t = _ahora()
	jauria_confianza = maxf(jauria_confianza, confianza)
	_roles_activos = true


## El receptor pide un relevo; se entrega al terminar el lote actual, sin recursión.
func encolar_relevo(z: Zombi) -> void:
	if z == null or not z.en_pie():
		return
	z._avisar_jauria(z._jauria_saltos + 1)


func _entregar_alertas() -> void:
	if _entregando or _cola_alertas.is_empty():
		return
	_entregando = true
	var guarda := 0
	while not _cola_alertas.is_empty() and guarda < 4:
		guarda += 1
		var lote: Array[Dictionary] = _cola_alertas
		_cola_alertas = []
		_repartir_lote(lote)
	_cola_alertas.clear()
	_entregando = false


func _repartir_lote(lote: Array[Dictionary]) -> void:
	if Zombi.sordos or lote.is_empty():
		return
	var mundo := get_world_3d()
	var radio_base := float(C.ZOMBI.JauriaRadio)
	var oclusion := float(C.RUIDO.Oclusion)
	for z in _vivos():
		if z == null or not z.en_pie() or z._visto:
			continue
		var mejor: Dictionary = {}
		var mejor_d := INF
		var oreja := z.global_position + Vector3(0, 1.9, 0)
		var radio_lleno := radio_base * z.oido
		var radio_pared := radio_lleno * oclusion
		for aviso in lote:
			var origen := aviso.origen as Zombi
			if origen == null or origen == z or not is_instance_valid(origen) or not origen.en_pie():
				continue
			if z._jauria_gen == int(aviso.gen) and z._jauria_confianza + 0.02 >= float(aviso.confianza):
				continue
			var oreja_o := origen.global_position + Vector3(0, 1.9, 0)
			var d := oreja_o.distance_to(oreja)
			if d > radio_lleno:
				continue
			# Dentro del radio ya ocluido no hace falta el rayo: la pared no lo saca de alcance.
			if d > radio_pared and _pared_entre(oreja_o, oreja, mundo):
				continue
			var conf := float(aviso.confianza)
			if mejor.is_empty() or conf > float(mejor.confianza) + 0.001 \
					or (absf(conf - float(mejor.confianza)) <= 0.001 and d < mejor_d):
				mejor = aviso
				mejor_d = d
		if not mejor.is_empty():
			z.recibir_alerta_jauria(mejor.pos, mejor.vel, float(mejor.confianza), int(mejor.saltos), int(mejor.gen))


func _pared_entre(a: Vector3, b: Vector3, mundo: World3D) -> bool:
	if mundo == null:
		return false
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return not mundo.direct_space_state.intersect_ray(q).is_empty()


## Reparte centro, flancos y corte según la posición del grupo y la huida observada.
func asignar_roles_jauria() -> void:
	var grupo: Array[Zombi] = []
	for z in _vivos():
		if z == null or not z.en_pie():
			continue
		if (z.estado == Zombi.Estado.PERSEGUIR or z.estado == Zombi.Estado.ATACAR) \
				and z.pista != null and z.pista.del_jugador:
			grupo.append(z)
		elif z.rol_corte:
			z.rol_corte = false
	_roles_activos = grupo.size() >= 1 or jauria_confianza > 0.02
	if grupo.size() < 2:
		if grupo.size() == 1:
			grupo[0].rol_corte = false
			grupo[0].flanco = 0
		return
	var presa := jauria_pos
	var vel := Rbx.flat(jauria_vel)
	if confianza_jauria() <= 0.05:
		# Sin memoria vigente, usa la última vista de quien aún persigue.
		for z in grupo:
			if z._visto:
				presa = z._ultima_vista_pos
				vel = Rbx.flat(z._ultima_vista_vel)
				break
			presa = z.pista.pos
	var eje := vel
	if eje.length() < 0.4:
		var centro := Vector3.ZERO
		for z in grupo:
			centro += z.global_position
		centro /= float(grupo.size())
		eje = Rbx.flat(presa - centro)
	if eje.length() < 0.1:
		eje = Vector3.FORWARD
	eje = eje.normalized()
	var lado := eje.cross(Vector3.UP)
	var orden: Array[Zombi] = grupo.duplicate()
	orden.sort_custom(func(a: Zombi, b: Zombi) -> bool:
		return (a.global_position - presa).dot(lado) < (b.global_position - presa).dot(lado)
	)
	var corte: Zombi = null
	if orden.size() >= 4 and vel.length() > 1.0:
		var mejor := -INF
		for z in orden:
			var adelanto := (z.global_position - presa).dot(eje)
			if adelanto > mejor:
				mejor = adelanto
				corte = z
	var resto: Array[Zombi] = []
	for z in orden:
		z.rol_corte = z == corte
		if z != corte:
			resto.append(z)
	if resto.is_empty():
		return
	if resto.size() == 1:
		resto[0].flanco = 0
		resto[0].rol_corte = false
		return
	resto[0].flanco = -1
	resto[resto.size() - 1].flanco = 1
	for i in range(1, resto.size() - 1):
		resto[i].flanco = 0
		resto[i].rol_corte = false
	resto[0].rol_corte = false
	resto[resto.size() - 1].rol_corte = false


## Reparte puntos de registro distintos alrededor de la última posición y la huida.
## Filtra muros cerrados y rutas desproporcionadas; prioriza lo que aún no está a la vista.
func asignar_busqueda(z: Zombi, base: Vector3, dir: Vector3, cuantos: int) -> Array[Vector3]:
	_limpiar_claims()
	liberar_busqueda(z)
	var salida: Array[Vector3] = []
	if z == null or cuantos <= 0:
		return salida
	var rumbo := Rbx.flat(dir)
	if rumbo.length() < 0.1:
		rumbo = Rbx.flat(base - z.global_position)
	if rumbo.length() < 0.1:
		rumbo = Vector3(sin(z._var), 0.0, cos(z._var))
	rumbo = rumbo.normalized()
	var radio := float(C.ZOMBI.BuscarRadio)
	var candidatos: Array[Vector3] = []
	for p in z.candidatos_busqueda_tactica(base, rumbo):
		candidatos.append(p)
	candidatos.append(base + rumbo * radio * 0.55)
	candidatos.append(base + rumbo.rotated(Vector3.UP, 0.9) * radio * 0.85)
	candidatos.append(base + rumbo.rotated(Vector3.UP, -0.9) * radio * 0.85)
	candidatos.append(base + rumbo.rotated(Vector3.UP, 1.7) * radio)
	candidatos.append(base + rumbo.rotated(Vector3.UP, -1.7) * radio)
	candidatos.append(base + rumbo * radio)
	candidatos.append(base + rumbo.rotated(Vector3.UP, 2.5) * radio * 0.7)
	candidatos.append(base + rumbo.rotated(Vector3.UP, -2.5) * radio * 0.7)
	var sep := float(C.ZOMBI.JauriaBusquedaSep)
	var puntuados: Array[Dictionary] = []
	for c in candidatos:
		var p := z._punto_navegable(c)
		if Rbx.flat(p - c).length() > float(C.ZOMBI.BusquedaSnapMax) and not z.ve_punto_busqueda(c):
			continue
		if not z.ruta_busqueda_ok(p):
			continue
		var score := 0.0
		if not z.ve_punto_busqueda(p):
			score += 4.0
		var hacia := Rbx.flat(p - base)
		if hacia.length() > 0.2:
			score += hacia.normalized().dot(rumbo)
		score -= Rbx.flat(p - z.global_position).length() * 0.01
		puntuados.append({"pos": p, "score": score})
	puntuados.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.score) > float(b.score)
	)
	for item in puntuados:
		if salida.size() >= cuantos:
			break
		var p: Vector3 = item.pos
		if _punto_reclamado(p, sep):
			continue
		if _demasiado_cerca(p, salida, sep):
			continue
		salida.append(p)
		_busqueda_claims.append({"zombi": z, "pos": p, "t": _ahora()})
	# Si el grupo ya ocupó el abanico, completa con un desplazamiento lateral propio.
	var intento := 0
	while salida.size() < cuantos and intento < 8:
		intento += 1
		var ang := 0.7 * float(intento) * (1.0 if intento % 2 == 1 else -1.0)
		var p := z._punto_navegable(base + rumbo.rotated(Vector3.UP, ang) * radio * (0.5 + 0.06 * intento))
		if not z.ruta_busqueda_ok(p):
			continue
		if _punto_reclamado(p, sep * 0.6) or _demasiado_cerca(p, salida, sep * 0.6):
			continue
		salida.append(p)
		_busqueda_claims.append({"zombi": z, "pos": p, "t": _ahora()})
	return salida


## Alerta corta por compañero herido: radio corto, confianza moderada, sin posición del jugador.
## Sin relevos: quien la recibe no reabre la cadena.
func avisar_herida(origen: Zombi, dir: Vector3) -> void:
	if origen == null or not origen.en_pie() or Zombi.sordos:
		return
	var rumbo := Rbx.flat(dir)
	if rumbo.length() < 0.05:
		return
	rumbo = rumbo.normalized()
	var mundo := get_world_3d()
	var radio_base := float(C.ZOMBI.HeridaAlertaRadio)
	var oclusion := float(C.RUIDO.Oclusion)
	var conf := float(C.ZOMBI.HeridaAlertaConfianza)
	var oreja_o := origen.global_position + Vector3(0, 1.9, 0)
	var amenaza := origen._punto_avance_herida(rumbo, minf(float(C.ZOMBI.HeridaRastro) * 0.45, 12.0))
	for z in _vivos():
		if z == null or z == origen or not z.en_pie() or z._visto:
			continue
		var oreja := z.global_position + Vector3(0, 1.9, 0)
		var d := oreja_o.distance_to(oreja)
		var radio_lleno := radio_base * z.oido
		var radio_pared := radio_lleno * oclusion
		if d > radio_lleno:
			continue
		if d > radio_pared and _pared_entre(oreja_o, oreja, mundo):
			continue
		z.recibir_alerta_herida(amenaza, rumbo, conf)


func marcar_busqueda_hecha(z: Zombi, punto: Vector3) -> void:
	for i in range(_busqueda_claims.size() - 1, -1, -1):
		var c: Dictionary = _busqueda_claims[i]
		if c.zombi == z and (c.pos as Vector3).distance_to(punto) < 2.5:
			_busqueda_claims.remove_at(i)


func liberar_busqueda(z: Zombi) -> void:
	for i in range(_busqueda_claims.size() - 1, -1, -1):
		if _busqueda_claims[i].zombi == z:
			_busqueda_claims.remove_at(i)


func puntos_reclamados() -> Array[Vector3]:
	_limpiar_claims()
	var pts: Array[Vector3] = []
	for c in _busqueda_claims:
		pts.append(c.pos)
	return pts


func _punto_reclamado(p: Vector3, sep: float) -> bool:
	for c in _busqueda_claims:
		if (c.pos as Vector3).distance_to(p) < sep:
			return true
	return false


func _demasiado_cerca(p: Vector3, lista: Array[Vector3], sep: float) -> bool:
	for q in lista:
		if q.distance_to(p) < sep:
			return true
	return false


## Un zombi oyó una distracción o un impacto sin ver al jugador. Se reparte al vaciar el aviso.
func notar_distraccion(z: Zombi, pos: Vector3, _fuerza: float) -> void:
	if z == null or not z.en_pie() or z._visto or Zombi.sordos:
		return
	if _dist_pendiente and _dist_foco.distance_to(pos) > 2.5:
		_coordinar_distraccion()
	_dist_foco = pos
	_dist_oyentes[z] = z.pista
	if not _dist_pendiente:
		_dist_pendiente = true
		call_deferred("_coordinar_distraccion")


func _coordinar_distraccion() -> void:
	_dist_pendiente = false
	var foco := _dist_foco
	var oyentes: Array[Zombi] = []
	for z in _dist_oyentes:
		if is_instance_valid(z) and z.en_pie() and not z._visto and z.pista == _dist_oyentes[z]:
			oyentes.append(z)
	_dist_oyentes.clear()
	if oyentes.size() <= 1:
		return
	oyentes.sort_custom(func(a: Zombi, b: Zombi) -> bool:
		var da := a.global_position.distance_squared_to(foco)
		var db := b.global_position.distance_squared_to(foco)
		if absf(da - db) > 0.04:
			return da < db
		return a.alerta > b.alerta
	)
	var cupo := maxi(1, int(C.ZOMBI.DistraccionCupo))
	var radio := float(C.ZOMBI.DistraccionPerimetro)
	var n_peri := oyentes.size() - mini(cupo, oyentes.size())
	var i_peri := 0
	for i in oyentes.size():
		var z := oyentes[i]
		if i < cupo:
			_asignar_destino_ruido(z, foco, foco)
			continue
		var ang := TAU * float(i_peri) / float(maxi(n_peri, 1)) + 0.35
		i_peri += 1
		var cand := foco + Vector3(cos(ang) * radio, 0.0, sin(ang) * radio)
		var punto := z._punto_navegable(cand)
		if Rbx.flat(punto - cand).length() > float(C.ZOMBI.BusquedaSnapMax) + 1.2:
			punto = z._punto_navegable(foco + Vector3(cos(ang + 0.7) * radio * 0.7, 0.0, sin(ang + 0.7) * radio * 0.7))
		_asignar_destino_ruido(z, punto, foco)


func _asignar_destino_ruido(z: Zombi, punto: Vector3, foco: Vector3) -> void:
	z.acudir_a_ruido(punto, foco)


## Un perseguidor dejó de ver: reparte buscadores y 1–2 vigías, sin leer al jugador.
func notar_perdida_vista(z: Zombi) -> void:
	if not is_instance_valid(z) or not z.en_pie() or z.pista == null or not z.pista.visual:
		return
	if _perdidas.is_empty():
		call_deferred("_repartir_contencion")
	_perdidas[z] = z.pista


func _repartir_contencion() -> void:
	# Un aviso más reciente puede haber sustituido la pista del primer testigo.
	# Solo se usan observaciones aún vigentes, una por grupo en este paso.
	var asignados := {}
	var pendientes := _perdidas
	_perdidas = {}
	for z in pendientes:
		if not is_instance_valid(z) or asignados.has(z) or not z.en_pie() or z._visto:
			continue
		if z.pista == pendientes[z]:
			_asignar_contencion(z, asignados)


func _asignar_contencion(origen: Zombi, asignados: Dictionary) -> void:
	# La salida se calcula con la observación que motivó esta pérdida.
	# Otra jauría puede haber actualizado la memoria global en el mismo tick.
	var presa := origen._ultima_vista_pos
	var vel := Rbx.flat(origen._ultima_vista_vel)
	var grupo: Array[Zombi] = []
	for z in _vivos():
		if z == null or asignados.has(z) or not z.en_pie() or z._visto or z.pista == null or not z.pista.visual:
			continue
		if z.reloj - z.pista.t > float(C.ZOMBI.JauriaMemoria):
			continue
		var mismo_aviso := origen._jauria_gen > 0 and z._jauria_gen == origen._jauria_gen
		# Dos testigos directos pueden haber visto la misma huida sin oírse.
		var testigo_local := z.reloj - z._ultima_vista_t <= float(C.ZOMBI.JauriaMemoria) \
				and z._ultima_vista_pos.distance_to(presa) <= float(C.ZOMBI.ContencionSalida) \
				and z.global_position.distance_to(origen.global_position) <= float(C.ZOMBI.JauriaRadio)
		if z != origen and not mismo_aviso and not testigo_local:
			continue
		if z.estado in [Zombi.Estado.INVESTIGAR, Zombi.Estado.PERSEGUIR, Zombi.Estado.BUSCAR]:
			grupo.append(z)
	if grupo.size() < int(C.ZOMBI.ContencionGrupoMin):
		return
	var eje := vel
	if eje.length() < 0.35:
		var centro := Vector3.ZERO
		for z in grupo:
			centro += z.global_position
		centro /= float(grupo.size())
		eje = Rbx.flat(presa - centro)
	if eje.length() < 0.1:
		eje = Vector3.FORWARD
	eje = eje.normalized()
	var lado := eje.cross(Vector3.UP)
	var salida := presa + eje * float(C.ZOMBI.ContencionSalida)
	var n_vigias := 1 if grupo.size() < 5 else mini(2, int(C.ZOMBI.ContencionVigias))
	n_vigias = mini(n_vigias, grupo.size() - 1)
	var orden: Array[Zombi] = grupo.duplicate()
	orden.sort_custom(func(a: Zombi, b: Zombi) -> bool:
		return a.global_position.distance_squared_to(salida) < b.global_position.distance_squared_to(salida)
	)
	_contencion_activa = true
	_contencion_t = _ahora()
	_roles_activos = true
	for i in orden.size():
		var z := orden[i]
		asignados[z] = true
		if i < n_vigias:
			var signo := -1.0 if i == 0 else 1.0
			if n_vigias == 1:
				signo = 0.0
			var cand := salida + lado * (4.2 * signo)
			var punto := z._punto_navegable(cand)
			liberar_busqueda(z)
			z.asignar_vigia(punto, eje)
			_busqueda_claims.append({"zombi": z, "pos": punto, "t": _ahora()})
		else:
			z.rol_vigia = false


func _soltar_contencion() -> void:
	_contencion_activa = false
	for z in _vivos():
		if z != null and z.rol_vigia and z.estado != Zombi.Estado.BUSCAR \
				and z.estado != Zombi.Estado.INVESTIGAR:
			z.rol_vigia = false


func _limpiar_claims() -> void:
	var ahora := _ahora()
	for i in range(_busqueda_claims.size() - 1, -1, -1):
		var ref = _busqueda_claims[i].zombi
		if ref == null or not is_instance_valid(ref):
			_busqueda_claims.remove_at(i)
			continue
		var z := ref as Zombi
		if z == null or not z.en_pie() or (z.estado != Zombi.Estado.BUSCAR \
				and not (z.rol_vigia and z.estado == Zombi.Estado.INVESTIGAR)):
			_busqueda_claims.remove_at(i)
			continue
		if ahora - float(_busqueda_claims[i].t) > float(C.ZOMBI.BuscarTiempo) + 2.0:
			_busqueda_claims.remove_at(i)



## ---------------------------------------------------------------- depuración
func _unhandled_input(e: InputEvent) -> void:
	if not OS.is_debug_build() or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	match (e as InputEventKey).physical_keycode:
		KEY_F6:
			Ruido.ver = not Ruido.ver
			_avisar("Ver ruido y zombis: " + ("SÍ" if Ruido.ver else "NO"))
		KEY_F7:
			Zombi.sordos = not Zombi.sordos
			_avisar("Zombis sordos: " + ("SÍ" if Zombi.sordos else "NO"))
		KEY_F8:
			Zombi.ciegos = not Zombi.ciegos
			_avisar("Zombis ciegos: " + ("SÍ" if Zombi.ciegos else "NO"))


func _avisar(txt: String) -> void:
	var j := get_tree().get_first_node_in_group("jugador")
	if j and j.has_method("notify"):
		j.call("notify", txt)
