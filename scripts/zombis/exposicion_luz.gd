class_name ExposicionLuz
extends RefCounted
## Exposición lumínica del jugador (y de un punto cualquiera) para la vista de los zombis
## y, más adelante, para temperatura y sombras.
##
## Sin CicloDiaNoche el factor es exactamente 1.0: la Zona de pruebas y sus tests no cambian.
## Con ciclo combina la luz del reloj (día, crepúsculo, luna) y una sombra geométrica
## por rayo hacia el astro dominante. El resultado se cachea una vez por tick de física.

const C = preload("res://scripts/config/zconfig.gd")

static var _cuadro := -1
static var _escena := 0
static var _factor_jugador := 1.0
static var _sombra_jugador := false
static var _sombra_k := 1.0
static var _tapado := false
static var _cuenta_sombra := 0
static var _listo := false
static var _sombra_iniciada := false
static var _ciclo_ref: CicloDiaNoche = null
static var _ciclo_buscado := false
static var _ciclo_escena := 0


## Factor 0..1 sobre el jugador. 1.0 exacto si no hay ciclo día/noche.
## La primera consulta del tick calcula; las siguientes reutilizan el valor.
static func factor_jugador(ctx: Node) -> float:
	if ctx == null or not ctx.is_inside_tree():
		return 1.0
	var arbol := ctx.get_tree()
	var escena := arbol.current_scene
	var id_escena := escena.get_instance_id() if escena != null else 0
	var cuadro := Engine.get_physics_frames()
	if _listo and cuadro == _cuadro and id_escena == _escena:
		return _factor_jugador
	if id_escena != _escena:
		_reiniciar_sombra()
		_ciclo_buscado = false
		_ciclo_ref = null
		_escena = id_escena
	_cuadro = cuadro
	_listo = true
	var ciclo := _ciclo(ctx)
	if ciclo == null:
		_factor_jugador = 1.0
		_sombra_jugador = false
		_sombra_k = 1.0
		return 1.0
	var jugador := arbol.get_first_node_in_group("jugador") as Node3D
	if jugador == null:
		_reiniciar_sombra()
		_factor_jugador = _cielo(ciclo)
		return _factor_jugador
	var excluir := _excluir_jugador(jugador)
	var cielo := _cielo(ciclo)
	var tapado := _rayo_tapado(ciclo, jugador.global_position, jugador.get_world_3d(), excluir)
	_actualizar_sombra(tapado)
	_sombra_jugador = _tapado
	_factor_jugador = cielo * _sombra_k
	return _factor_jugador


## Consulta instantánea en un punto (sin histéresis). Útil para pruebas y para
## sistemas que más adelante midan sombra o temperatura fuera del jugador.
static func factor_en(ctx: Node, punto: Vector3, excluir: Array[RID] = []) -> float:
	if ctx == null or not ctx.is_inside_tree():
		return 1.0
	var ciclo := _ciclo(ctx)
	if ciclo == null:
		return 1.0
	var cielo := _cielo(ciclo)
	if _rayo_tapado(ciclo, punto, ctx.get_world_3d(), excluir):
		return cielo * float(C.ZOMBI.LuzSombra)
	return cielo


static func en_sombra_jugador(ctx: Node) -> bool:
	factor_jugador(ctx)
	return _sombra_jugador


static func hay_ciclo(ctx: Node) -> bool:
	return _ciclo(ctx) != null


static func invalidar() -> void:
	_cuadro = -1
	_listo = false
	_escena = 0
	_ciclo_buscado = false
	_ciclo_ref = null
	_ciclo_escena = 0
	_reiniciar_sombra()
	_factor_jugador = 1.0


static func _reiniciar_sombra() -> void:
	_sombra_k = 1.0
	_tapado = false
	_cuenta_sombra = 0
	_sombra_jugador = false
	_sombra_iniciada = false


static func _ciclo(ctx: Node) -> CicloDiaNoche:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var escena := ctx.get_tree().current_scene
	var id_escena := escena.get_instance_id() if escena != null else 0
	if id_escena != _ciclo_escena:
		_ciclo_buscado = false
		_ciclo_ref = null
		_ciclo_escena = id_escena
	if _ciclo_buscado and is_instance_valid(_ciclo_ref):
		return _ciclo_ref
	# Si el ciclo entra tarde, hay que volver a buscarlo. Sin ciclo no se cachea
	# la ausencia: la prueba de ciclo tardío y el barrio dependen de ello.
	_ciclo_ref = ctx.get_tree().get_first_node_in_group(CicloDiaNoche.GRUPO) as CicloDiaNoche
	_ciclo_buscado = _ciclo_ref != null
	return _ciclo_ref


## Luz del reloj, sin sombra: día soleado > crepúsculo > luna llena > luna nueva.
## El crepúsculo interpola hacia la noche de ESTA fase y nunca baja de ella:
## al ocaso y al amanecer la energía del ciclo cae, pero el cielo sigue al menos
## tan claro como la noche de luna llena cuando esa es la fase.
static func _cielo(ciclo: CicloDiaNoche) -> float:
	var dia := ciclo.fraccion_dia()
	var lunar := ciclo.iluminacion_lunar()
	var energia := ciclo.energia_luz()
	var noche_k := lerpf(float(C.ZOMBI.LuzLunaNueva), float(C.ZOMBI.LuzLunaLlena), lunar)
	var dia_k := lerpf(float(C.ZOMBI.LuzCrepusculo), float(C.ZOMBI.LuzDiaPlena),
		smoothstep(0.12, 0.92, dia))
	# La energía solo acerca el día pleno; no hunde el crepúsculo por debajo de la noche.
	dia_k *= lerpf(0.94, 1.0, clampf(energia / 1.04, 0.0, 1.0))
	dia_k = maxf(dia_k, float(C.ZOMBI.LuzCrepusculo) * 0.92)
	var cielo := lerpf(noche_k, dia_k, dia)
	return maxf(cielo, noche_k)


static func _actualizar_sombra(tapado_ahora: bool) -> void:
	var muestras := int(C.ZOMBI.LuzSombraMuestras)
	if not _sombra_iniciada:
		_tapado = tapado_ahora
		_cuenta_sombra = 0
		_sombra_iniciada = true
		_sombra_k = float(C.ZOMBI.LuzSombra) if _tapado else 1.0
		return
	if tapado_ahora == _tapado:
		_cuenta_sombra = 0
	else:
		_cuenta_sombra += 1
		if _cuenta_sombra >= muestras:
			_tapado = tapado_ahora
			_cuenta_sombra = 0
	var objetivo := float(C.ZOMBI.LuzSombra) if _tapado else 1.0
	var dt := 1.0 / float(maxi(Engine.physics_ticks_per_second, 1))
	var k := 1.0 - exp(-float(C.ZOMBI.LuzSombraSuavizado) * dt)
	_sombra_k = lerpf(_sombra_k, objetivo, k)


## Astro dominante: sol de día; de noche, la luna si tiene energía apreciable.
## Devuelve Vector3.ZERO si no hay astro sobre el horizonte con fuerza para sombra.
static func direccion_astro(ciclo: CicloDiaNoche) -> Vector3:
	if ciclo == null:
		return Vector3.ZERO
	var horizonte := float(C.ZOMBI.LuzSombraHorizonte)
	var energia_min := float(C.ZOMBI.LuzSombraEnergia)
	var sol := ciclo.direccion_sol()
	if sol.y > horizonte and ciclo.fraccion_dia() > 0.04:
		return sol
	var luna := ciclo.direccion_luna()
	if luna.y > horizonte and ciclo.energia_lunar() >= energia_min and ciclo.fraccion_noche() > 0.35:
		return luna
	return Vector3.ZERO


static func _rayo_tapado(ciclo: CicloDiaNoche, punto: Vector3, mundo: World3D, excluir: Array[RID]) -> bool:
	if mundo == null:
		return false
	var origen := punto + Vector3(0, 1.7, 0)
	var hacia := direccion_astro(ciclo)
	var destino: Vector3
	if hacia == Vector3.ZERO:
		# Sin astro con fuerza (luna nueva, ocaso tardío): el techo sigue tapando.
		destino = origen + Vector3.UP * float(C.ZOMBI.LuzTechoAlcance)
	else:
		destino = origen + hacia.normalized() * float(C.ZOMBI.LuzSombraAlcance)
	var q := PhysicsRayQueryParameters3D.create(origen, destino, 1)
	q.exclude = excluir
	return not mundo.direct_space_state.intersect_ray(q).is_empty()


static func _excluir_jugador(jugador: Node3D) -> Array[RID]:
	var excluir: Array[RID] = []
	if jugador is CollisionObject3D:
		excluir.append((jugador as CollisionObject3D).get_rid())
	var moto = jugador.get("moto")
	if moto is CollisionObject3D and is_instance_valid(moto):
		excluir.append((moto as CollisionObject3D).get_rid())
	return excluir
