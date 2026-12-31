class_name Arsenal
extends Node
## Armas del jugador (port de la parte de armas de ZClient + WeaponServer + InventoryServer):
## · Huecos de transporte: arma corta, arma larga, blanca corta, blanca larga. Cargamento inicial:
##   pistola, rifle, cuchillo y bate. Las que no están en la mano se ven en el cuerpo.
## · Cambiar de arma: se guarda la de la mano (0.42 s) y se saca la otra (tiempo de desenfundar).
## · Disparar (clic izq.), apuntar (clic der.), recargar (R), apoyar el arma (X), golpear con armas
##   blancas, recoger armas del suelo (F: coger otra del mismo tipo suelta la que llevabas).
## · Dispersión (apuntar, moverse, postura, en el aire, ráfaga), retroceso, caída de daño.
## Las animaciones las hace el Animador (poses, recarga, golpes, sacar/guardar).

const C = preload("res://scripts/config/zconfig.gd")

var J: Jugador
var anim: Animador

var inventario := {}            # hueco -> {name, mag, reserve}
var equipado := ""              # nombre del arma en la mano ("" = manos vacías)
var modelo_mano: Node3D = null
var enfundadas := {}            # nombre -> modelo en el cuerpo
var switching = null            # {t0, next}
var draw_until := 0.0
var recargando := 0.0           # hora en que termina la recarga (0 = no)
var last_shot := -9.0
var last_melee := -9.0
var spread_bloom := 0.0
var pending_shot = null
var mira_esc := 1.0             # tamaño de la mira (más pequeña con el arma apoyada)
var rest = null                 # arma apoyada {top, point, gap, ground, yaw0, stance, t0}
var rest_avail = null
var rest_scan_t := 0.0
var aim_blocked := false
var aim_block_reason := ""
var hit_t := -9.0
var hit_color := Color.WHITE
var rest_motivo := ""
var balas_infinitas := false      # F5: pruebas
var golpes_pendientes := []     # [hora, arma]
const PIXEL_RECOGIDA := 0.008
var suelo := []                 # armas en el suelo: {name, mag, reserve, nodo, etiqueta}
var _objetos_mapa: Array[Dictionary] = []
var _objeto_mochila: Dictionary = {}

var _hud := {}
var interfaz: CanvasLayer
var mochila_puesta := true
var mochila: Node3D
var cambio_mochila := {}
const TIEMPO_MOCHILA := 1.75
const POS_FUNDA_IZQUIERDA := Vector3(-0.45, 0.45, 0.16)
const CENTRO_MOCHILA := Vector3(0, 0, 0.65)
var impacto := ImpactoCC.new(self)   # sensación de impacto y ajuste del cuerpo al blanco (scripts/jugador/impacto_cc.gd)


func _exit_tree() -> void:
	if impacto:
		impacto.soltar()


func _ready() -> void:
	J = get_parent() as Jugador
	anim = J.get_node("Animador") as Animador
	_separar_mochila()
	_crear_funda_izquierda()
	for nombre in Armas.LOADOUT:
		dar_arma(nombre, false)
	_crear_hud()
	interfaz = preload("res://scripts/ui/inventario_armas.gd").new()
	interfaz.arsenal = self
	add_child(interfaz)
	# un machete en el suelo cerca del punto de partida (arma blanca larga: si lo coges, sueltas el bate)
	call_deferred("_soltar_inicial")


func _soltar_inicial() -> void:
	if not is_inside_tree():
		return
	var p := J.global_position + Vector3(6, 0, -4)
	var g := J.raycast(p + Vector3(0, 4, 0), Vector3(0, -60, 0))
	if not g.is_empty():
		p = g.position
	soltar_en_suelo({"name": "Machete", "mag": 0, "reserve": 0}, p, 0.6)


func ahora() -> float:
	return J.reloj


func cfg() -> Dictionary:
	return Armas.WEAPONS.get(equipado, {})


func armado() -> bool:
	return equipado != ""


func es_arma_fuego() -> bool:
	return armado() and cfg().Kind == "Gun"


func _hueco_de(nombre: String) -> String:
	for hueco in inventario:
		if inventario[hueco].name == nombre:
			return hueco
	return ""


func arma_en_hueco(id: String) -> String:
	var it = inventario.get(id)
	return it.name if it != null else ""


func datos_equipado() -> Dictionary:
	return inventario.get(_hueco_de(equipado), {}) if armado() else {}


## ---------------------------------------------------------------- inventario
func dar_arma(nombre: String, soltar_vieja: bool, mag := -1, reserve := -1) -> void:
	var w: Dictionary = Armas.WEAPONS[nombre]
	var hueco := _hueco_destino(nombre)
	var vieja = inventario.get(hueco)
	if vieja != null:
		if equipado == vieja.name:
			_desequipar_ya()
		if soltar_vieja:
			var root := J.root_cf()
			var p := J.global_position + Rbx.look(root) * 1.6 + Rbx.right(root) * 0.8
			var g := J.raycast(p + Vector3(0, 4, 0), Vector3(0, -60, 0))
			soltar_en_suelo(vieja, g.position if not g.is_empty() else p - Vector3(0, J.center_cur, 0), randf() * TAU)
	var m: int = mag if mag >= 0 else (w.get("Mag", 0) as int)
	var r: int = reserve if reserve >= 0 else (w.get("StartReserve", 0) as int)
	inventario[hueco] = {"name": nombre, "mag": m, "reserve": r}
	_refrescar_enfundadas()


func _separar_mochila() -> void:
	var torso: Node3D = J.rig.P.UpperTorso
	mochila = Node3D.new()
	mochila.name = "Mochila"
	torso.add_child(mochila)
	mochila.position = CENTRO_MOCHILA
	for pieza in torso.get_children():
		var nombre := String(pieza.name)
		if nombre.begins_with("M_Mochila_") or nombre.begins_with("M_CorreaMochila_") or nombre in ["M_Backpack", "M_BackpackPocket", "M_Bedroll", "M_StrapL", "M_StrapR"]:
			pieza.reparent(mochila)
	var aviso := Label3D.new()
	aviso.text = "F · Ponerse la mochila"
	_estilo_aviso_recogida(aviso)
	aviso.position = Vector3.UP * 0.62
	mochila.add_child(aviso)
	_objeto_mochila = {"nodo": mochila, "etiqueta": aviso}


func mochila_al_alcance() -> bool:
	return not mochila_puesta and is_instance_valid(mochila) and J.global_position.distance_to(mochila.global_position) < 4.3


func solicitar_mochila() -> bool:
	if not cambio_mochila.is_empty() or J.health <= 0 or J.ragdoll != null or J.L.knocked or J.L.gettingUp or J.stance != 0 or not J.en_suelo or J.moto != null or J.colgado != null or J.vaulting != null or J.levantando_moto != null or recogiendo != null or switching != null or recargando > 0.0 or cc.accion != null:
		J.notify("Ponte de pie y libera las manos para mover la mochila")
		return false
	if not mochila_puesta and not mochila_al_alcance():
		J.notify("Acércate a la mochila")
		return false
	var raiz := J.root_cf()
	var hacia_piso := Rbx.right(raiz) * 1.18 + Rbx.look(raiz) * 0.40
	var piso := J.global_position + hacia_piso
	var contacto := J.raycast(piso + Vector3.UP * 0.5, Vector3.DOWN * 7.0)
	if mochila_puesta and (contacto.is_empty() or not J.raycast(J.global_position, hacia_piso).is_empty()):
		J.notify("Busca suelo firme para dejar la mochila")
		return false
	var suelo_cf := mochila.global_transform
	if mochila_puesta:
		suelo_cf = Transform3D(raiz.basis, contacto.position + Vector3.UP * 0.77)
	elif mochila.get_parent() is ObjetoDinamico:
		var bolsa := mochila.get_parent() as ObjetoDinamico
		bolsa.entregar(J.get_parent())
	guardar_ya()
	ir_a_recoger = null
	cambio_mochila = {"t0": ahora(), "poner": not mochila_puesta, "suelo": suelo_cf}
	Efectos.sonido(J, "Cloth", mochila.global_position, 0.42)
	return true


func _soltar_mochila(destino: Transform3D) -> void:
	_correas_mochila(false)
	mochila.get_parent().remove_child(mochila)
	mochila.transform = Transform3D.IDENTITY
	var bolsa := ObjetoDinamico.crear(mochila, 1.65, "Rubber", 1.35)
	bolsa.name = "MochilaSuelta"
	bolsa.transform = J.get_parent().global_transform.affine_inverse() * destino * mochila.transform.affine_inverse()
	J.get_parent().add_child(bolsa)
	bolsa.add_collision_exception_with(J)
	bolsa.reset_physics_interpolation()


func _correas_mochila(visibles: bool) -> void:
	for pieza in mochila.get_children():
		var nombre := String(pieza.name)
		if nombre.begins_with("M_CorreaMochila_") or nombre in ["M_StrapL", "M_StrapR"]:
			pieza.visible = visibles


func _bajar_capacidad() -> void:
	var sobrantes: Array[String] = ["Corta3"]
	if inventario.has("Larga") and inventario.has("BlancaLarga"):
		sobrantes.append("BlancaLarga")
	var piso: Transform3D = cambio_mochila.suelo
	for hueco in sobrantes:
		if inventario.has(hueco):
			var lado := -0.72 if hueco == "Corta3" else 0.72
			var p := piso * Vector3(lado, -0.77, 0.42)
			var g := J.raycast(p + Vector3.UP, Vector3.DOWN * 3.0)
			soltar_en_suelo(inventario[hueco], g.position if not g.is_empty() else p, J.rotation.y)
			inventario.erase(hueco)

	if inventario.has("BlancaLarga") and not inventario.has("Larga"):
		inventario.Larga = inventario.BlancaLarga
		inventario.erase("BlancaLarga")


func progreso_mochila() -> float:
	return clampf((ahora() - float(cambio_mochila.t0)) / TIEMPO_MOCHILA, 0.0, 1.0)


func _paso_mochila() -> void:
	if cambio_mochila.is_empty():
		return
	var torso: Node3D = J.rig.P.UpperTorso
	var p := progreso_mochila()
	var poner: bool = cambio_mochila.poner
	var k := 1.0 - p if poner else p
	var espalda := torso.global_transform.translated_local(CENTRO_MOCHILA)
	var lado := torso.global_transform.translated_local(Vector3(1.45, 0.34, 0.44))
	lado.basis = lado.basis * Basis.from_euler(Vector3(-0.16, 0.85, -0.20))
	var frente := torso.global_transform.translated_local(Vector3(1.20, -0.57, -0.52))
	frente.basis = frente.basis * Basis.from_euler(Vector3(0.18, 0.38, -0.12))
	var destino: Transform3D = cambio_mochila.suelo
	if p >= 1.0:
		Efectos.sonido(J, "PackBuckle" if poner else "PackDrop", mochila.global_position, 0.58)
		mochila_puesta = poner
		if poner:
			mochila.reparent(torso, false)
			mochila.transform = Transform3D(Basis.IDENTITY, CENTRO_MOCHILA)
		else:
			_soltar_mochila(destino)
			_bajar_capacidad()
		_actualizar_equipo_mochila()
		cambio_mochila.clear()
		return
	if mochila.get_parent() == torso:
		mochila.reparent(J.get_parent())
	_correas_mochila(k < 0.17)
	if k < 0.27:
		mochila.global_transform = espalda.interpolate_with(lado, smoothstep(0.12, 0.27, k))
	elif k < 0.63:
		var t := smoothstep(0.27, 0.63, k)
		var arco := lado.origin + torso.global_basis * Vector3(0.17, -0.12, -0.93)
		var pose := lado.interpolate_with(frente, t)
		pose.origin = lado.origin.lerp(arco, t).lerp(arco.lerp(frente.origin, t), t)
		mochila.global_transform = pose
	else:
		mochila.global_transform = frente.interpolate_with(destino, smoothstep(0.63, 0.90, k))
	for hueco in ["Larga", "BlancaLarga"]:
		var nombre := arma_en_hueco(hueco)
		var modelo := enfundadas.get(nombre) as Node3D
		if not is_instance_valid(modelo):
			continue
		var puesto := _anclaje_larga(nombre, hueco, true)
		if hueco == "BlancaLarga" and inventario.has("Larga"):
			var local := puesto.translated(-CENTRO_MOCHILA)
			var movimiento := mochila.global_transform * local
			# El arma sobrante acompaña a la mochila durante todo el recorrido.
			modelo.global_transform = movimiento
		else:
			var libre := _anclaje_larga(nombre, "Larga", false)
			modelo.transform = puesto.interpolate_with(libre, smoothstep(0.12, 0.58, k))


func _actualizar_equipo_mochila() -> void:
	_correas_mochila(mochila_puesta)
	_refrescar_enfundadas()


func cancelar_mochila() -> void:
	if cambio_mochila.is_empty():
		return
	if mochila_puesta:
		if mochila.get_parent() != J.rig.P.UpperTorso:
			mochila.reparent(J.rig.P.UpperTorso, false)
		mochila.transform = Transform3D(Basis.IDENTITY, CENTRO_MOCHILA)
	else:
		_soltar_mochila(cambio_mochila.suelo)
	_actualizar_equipo_mochila()
	cambio_mochila.clear()


func capacidad() -> int:
	return 5 if mochila_puesta else 3


func _hueco_destino(nombre: String) -> String:
	var existente := _hueco_de(nombre)
	if not existente.is_empty():
		return existente
	var categoria: String = Armas.WEAPONS[nombre].Slot
	var corta := categoria in ["Corta", "BlancaCorta"]
	var huecos := ["Corta", "Corta2"] if corta else ["Larga"]
	if mochila_puesta:
		huecos.append("Corta3" if corta else "BlancaLarga")
	for hueco in huecos:
		if not inventario.has(hueco):
			return hueco
	return huecos[0]


func _anclaje_funda_izquierda() -> Transform3D:
	return Armas.at(POS_FUNDA_IZQUIERDA, Vector3.DOWN, Vector3.FORWARD)


func _crear_funda_izquierda() -> void:
	var funda := Node3D.new()
	funda.name = "FundaIzquierda"
	(J.rig.P.LeftUpperLeg as Node3D).add_child(funda)
	funda.transform = _anclaje_funda_izquierda()
	var cuero := Armas.material(Color8(52, 42, 34), "Leather")
	var correa := Armas.material(Color8(91, 77, 60), "Fabric")
	for pieza in [
		# La funda va por fuera del pantalón. Una placa estrecha la une a la correa.
		[Vector3(-0.187, 0.29, -0.43), Vector3(0.06, 0.43, 0.68), cuero],
		[Vector3(0.153, 0.29, -0.43), Vector3(0.06, 0.42, 0.64), cuero],
		[Vector3(-0.017, 0.501, -0.43), Vector3(0.29, 0.043, 0.63), cuero],
		[Vector3(-0.017, 0.087, -0.47), Vector3(0.29, 0.043, 0.57), cuero],
		[Vector3(0.174, 0.16, -0.47), Vector3(0.08, 0.27, 0.57), correa],
		[Vector3(0.44, -0.145, -0.56), Vector3(0.57, 0.045, 0.09), correa],
		[Vector3(0.44, 0.462, -0.56), Vector3(0.57, 0.045, 0.09), correa],
		[Vector3(0.734, 0.159, -0.56), Vector3(0.042, 0.59, 0.09), correa],
		[Vector3(0.145, 0.159, -0.56), Vector3(0.042, 0.59, 0.09), correa],
	]:
		var malla := BoxMesh.new()
		malla.size = pieza[1]
		malla.material = pieza[2]
		var nodo := MeshInstance3D.new()
		nodo.mesh = malla
		nodo.position = pieza[0]
		funda.add_child(nodo)


func anclaje_arma(nombre: String) -> Dictionary:
	var spot := Armas.holster(nombre)
	var hueco := _hueco_de(nombre)
	if hueco.is_empty():
		hueco = _hueco_destino(nombre)
	if nombre == "Cuchillo":
		return spot
	if hueco == "Corta3":
		return {"Part": "UpperTorso", "CF": Armas.at(Vector3(0.47, -0.23, -0.67), Vector3(0.16, -1, 0), Vector3.FORWARD)}
	if hueco == "Corta2":
		if nombre == "Subfusil":
			spot.CF = Armas.at(Vector3(-0.51, -0.43, -0.70), Vector3(0.37, -1, 0), Vector3.FORWARD)
		else:
			return {"Part": "LeftUpperLeg", "CF": _anclaje_funda_izquierda()}
	elif hueco in ["Larga", "BlancaLarga"]:
		spot.CF = _anclaje_larga(nombre, hueco, mochila_puesta)
	return spot


func _anclaje_larga(nombre: String, hueco: String, con_mochila: bool) -> Transform3D:
	if not con_mochila:
		if Armas.es_larga_blanca(nombre):
			return Armas.at(Vector3(0.38, 0.75, 0.55), Vector3(-0.16, -1, 0), Vector3.BACK)
		return Armas.at(Vector3(0.46, -0.45, 0.56), Vector3(-0.58, 0.82, 0), Vector3(0.82, 0.58, 0))
	# Dos carriles laterales. Se orienta la hoja hacia abajo y el cañón hacia arriba.
	var lado := -1.0 if hueco == "BlancaLarga" else 1.0
	if Armas.es_larga_blanca(nombre):
		return Armas.at(Vector3(lado * 0.52, 0.77, 0.84), Vector3(-lado * 0.09, -1, 0), Vector3.BACK)
	return Armas.at(Vector3(lado * 0.48, -0.18, 0.98), Vector3(lado * 0.09, 1, 0), Vector3.BACK)


func _refrescar_enfundadas() -> void:
	var tiene := {}
	for h in inventario:
		tiene[inventario[h].name] = true
	for n in enfundadas.keys():
		if not tiene.has(n):
			(enfundadas[n] as Node3D).queue_free()
			enfundadas.erase(n)
	for n in tiene:
		var spot := anclaje_arma(n)
		if enfundadas.has(n):
			(enfundadas[n] as Node3D).transform = spot.CF
		else:
			var parte: Node3D = J.rig.P.get(spot.Part)
			if parte == null:
				continue
			var mdl := Armas.construir_modelo(n)
			mdl.name = "Enfundada_" + n
			mdl.transform = spot.CF
			# funda de cuero para el cuchillo
			if n == "Cuchillo":
				var sh := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.08, 0.24, 0.72)
				sh.mesh = bm
				sh.material_override = Armas.material(Color8(55, 40, 28), "Leather")
				sh.position = Vector3(0, 0, -0.62)
				mdl.add_child(sh)
			parte.add_child(mdl)
			enfundadas[n] = mdl


## el Animador dice si el arma de la mano se ve (al ir a buscarla sigue en la funda)
func mostrar(arma_visible: bool) -> void:
	if modelo_mano:
		modelo_mano.visible = arma_visible
	for n in enfundadas:
		(enfundadas[n] as Node3D).visible = not (arma_visible and n == equipado)


func _equipar(nombre: String) -> void:
	if modelo_mano:
		modelo_mano.queue_free()
		modelo_mano = null
	equipado = nombre
	if nombre == "":
		return
	modelo_mano = Armas.construir_modelo(nombre)
	modelo_mano.name = "EnLaMano"
	modelo_mano.transform = Armas.handle_en_mano(nombre)
	(J.rig.P.RightHand as Node3D).add_child(modelo_mano)
	modelo_mano.visible = false
	draw_until = ahora() + float(Armas.WEAPONS[nombre].DrawTime)
	Efectos.sonido(J, "Draw", J.global_position, 0.4, 1.0)


func _desequipar_ya() -> void:
	recargando = 0.0
	anim.cancelar_recarga()
	_equipar("")
	J.L.holster = null
	switching = null


## trepar (encaramarse o colgarse): el arma se guarda para subir con las dos manos y al terminar se vuelve a sacar
var rearmar := ""


func recordar_para_trepar() -> void:
	if armado() and rearmar == "":
		rearmar = equipado if switching == null else String(switching.next)


func guardar_para_trepar() -> void:
	if not armado():
		return
	recordar_para_trepar()
	if recargando > 0.0:
		recargando = 0.0
		anim.cancelar_recarga()
	end_rest()
	J.firing = false
	J.aiming = false
	if switching == null:
		switching = {"t0": ahora(), "next": ""}
		J.L.holster = {"name": equipado, "t0": ahora()}
	else:
		switching.next = ""


func sacar_tras_trepar() -> void:
	var w := rearmar
	rearmar = ""
	if w == "" or armado() or switching != null or not Armas.WEAPONS.has(w):
		return
	if arma_en_hueco(_hueco_de(w)) != w:
		return
	for i in Armas.SLOTS.size():
		if Armas.SLOTS[i].Id == _hueco_de(w):
			select_slot(i)
			return


## Rueda de armas: guardar la de la mano y sacar la otra (o guardar si es la misma)
## guardar el arma de golpe (colgarse de una cornisa: hacen falta las dos manos)
func guardar_ya() -> void:
	if armado() or switching != null:
		_desequipar_ya()
	J.firing = false
	J.aiming = false
	end_rest()


func select_slot(i: int) -> bool:
	if recogiendo != null or not cambio_mochila.is_empty():
		return false
	if i < 0 or i >= Armas.SLOTS.size() or switching != null or J.health <= 0 or J.colgado != null:
		return false
	if J.L.knocked or J.L.gettingUp or J.vaulting != null:
		return false
	if recargando > 0.0 or cc.accion != null or J.ragdoll != null or J.levantando_moto != null:
		return false
	var target := arma_en_hueco(Armas.SLOTS[i].Id)
	# en la moto solo armas de una mano (la otra va en el manillar)
	if J.moto != null and target != "" and target != equipado and not Armas.en_moto(target):
		J.notify("En la moto solo puedes usar armas de una mano")
		return false
	# tumbado solo se puede sacar el cuchillo como arma blanca
	if target != "" and target != equipado and (J.stance == 2 or J.prone_p > 0.001) and Armas.es_larga_blanca(target):
		J.notify("Tumbado solo puedes usar el arma blanca corta")
		return false
	if armado():
		if target == equipado:
			target = ""
		switching = {"t0": ahora(), "next": target}
		J.L.holster = {"name": equipado, "t0": ahora()}
		J.firing = false
	elif target != "":
		_equipar(target)
	return true


## al tirarse al suelo con un arma blanca larga en la mano, se guarda primero
func al_cambiar_postura(n: int) -> void:
	if n == 2:
		if armado() and Armas.es_larga_blanca(equipado) and switching == null:
			switching = {"t0": ahora(), "next": ""}
			J.L.holster = {"name": equipado, "t0": ahora()}
			J.firing = false
		elif switching != null and Armas.es_larga_blanca(switching.next):
			switching.next = ""


## ---------------------------------------------------------------- armas en el suelo
func soltar_en_suelo(datos: Dictionary, pos: Vector3, yaw: float) -> void:
	var mdl := Armas.construir_modelo(datos.name)
	var larga := str(Armas.WEAPONS[datos.name].Slot).ends_with("Larga")
	var cuerpo := ObjetoDinamico.crear(mdl, 2.8 if larga else 0.85, "Metal", 0.22)
	cuerpo.name = "Suelo_" + datos.name
	var giro := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI / 2)
	cuerpo.transform = J.get_parent().global_transform.affine_inverse() * Transform3D(giro, pos + Vector3.UP * (cuerpo.semiejes.x + 0.025))
	J.get_parent().add_child(cuerpo)
	cuerpo.add_collision_exception_with(J)
	var et := Label3D.new()
	et.text = "F · " + Armas.WEAPONS[datos.name].Tip
	_estilo_aviso_recogida(et)
	J.get_parent().add_child(et)
	et.global_position = pos + Vector3(0, 0.62, 0)
	suelo.append({"name": datos.name, "mag": datos.mag, "reserve": datos.reserve, "nodo": cuerpo, "etiqueta": et})


## RECOGER (F): si el arma está un poco lejos, se acerca andando; luego se agacha (o, tumbado, estira
## el brazo), la coge con la mano libre, se incorpora y la lleva a donde se guarda (funda, espalda...).
const RECOGER_DUR := 1.25        # de pie / agachado
const RECOGER_DUR_TUMBADO := 0.9
const RECOGER_ALCANCE := 2.1     # distancia (horizontal) desde la que se agacha a cogerla

var recogiendo = null            # {t0, dur, item, mano, cogida}
var ir_a_recoger = null          # {item, t0}


func _estilo_aviso_recogida(et: Label3D) -> void:
	et.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	et.font = VisualHUD.CONDENSADA
	et.font_size = 24
	et.pixel_size = PIXEL_RECOGIDA
	et.modulate = VisualHUD.TINTA
	et.outline_modulate = Color(0.035, 0.039, 0.039, 0.95)
	et.outline_size = 5
	et.visible = false


## Los objetos del mapa conservan sus reglas de uso, pero compiten por F en un solo sitio.
func registrar_recogible(item: Dictionary, recoger: Callable) -> void:
	item.recoger = recoger
	_objetos_mapa.append(item)


## El aviso y la interacción comparten el mismo candidato. Descartar primero
## por distancia para no lanzar rayos hacia todos los objetos del barrio.
func _recogible() -> Dictionary:
	if J == null or not J.is_inside_tree() or J.get_world_3d() == null:
		return {}
	if J.moto != null or J.levantando_moto != null or J.colgado != null or J.vaulting != null or J.health <= 0:
		return {}
	if J.ragdoll != null or recogiendo != null or ir_a_recoger != null or interfaz.abierto() or not cambio_mochila.is_empty():
		return {}
	var pies := J.global_position - Vector3.UP * J.center_cur
	var cerca := {}
	var mejor := 9.0 * 9.0
	# La mochila tiene un alcance propio y gana los empates.
	if mochila_al_alcance():
		cerca = _objeto_mochila
		mejor = pies.distance_squared_to(mochila.global_position)
	for grupo in [suelo, _objetos_mapa]:
		for item in grupo:
			if item.get("cogido", false):
				continue
			var pos := (item.nodo as Node3D).global_position
			var d := pies.distance_squared_to(pos)
			if d < mejor and J.raycast(J.global_position, pos - J.global_position).is_empty():
				mejor = d
				cerca = item
	# El Jugador gestiona F junto a una moto.
	if not cerca.is_empty() and J.moto_cercana() != null:
		return {}
	return cerca


func _mostrar_aviso_recogida(etiqueta: Label3D, visible: bool) -> void:
	etiqueta.visible = visible and not J.mostrando_controles()
	if etiqueta.visible:
		# Cerca de la cámara la perspectiva ampliaría demasiado el texto.
		var distancia := J.camara.global_position.distance_to(etiqueta.global_position)
		etiqueta.pixel_size = PIXEL_RECOGIDA * clampf(distancia / 4.2, 0.44, 1.0)


func _actualizar_avisos_recogida() -> void:
	if J == null:
		return
	var candidato := _recogible()
	if not _objeto_mochila.is_empty():
		_mostrar_aviso_recogida(_objeto_mochila.etiqueta as Label3D, is_same(_objeto_mochila, candidato))
	for grupo in [suelo, _objetos_mapa]:
		for item in grupo:
			if not item.get("cogido", false):
				var elegido := is_same(item, candidato)
				if elegido and item.nodo is ObjetoDinamico:
					item.etiqueta.global_position = item.nodo.global_position + Vector3.UP * 0.54
				_mostrar_aviso_recogida(item.etiqueta as Label3D, elegido)


func _physics_process(_dt: float) -> void:
	# También se ocultan los avisos si el jugador cae o muere.
	_actualizar_avisos_recogida()


func _recoger() -> void:
	var cerca := _recogible()
	if cerca.is_empty():
		return
	if is_same(cerca, _objeto_mochila):
		solicitar_mochila()
	elif cerca.has("recoger"):
		cerca.recoger.call(cerca)
	else:
		ir_a_recoger = {"item": cerca, "t0": ahora()}
	get_viewport().set_input_as_handled()


func _dist_h(item: Dictionary) -> float:
	var p: Vector3 = (item.nodo as Node3D).global_position
	return Vector2(p.x - J.global_position.x, p.z - J.global_position.z).length()


## llamado por el jugador cada fotograma antes de moverse: lleva al personaje hasta el arma
func dirigir() -> void:
	if ir_a_recoger == null:
		return
	var item: Dictionary = ir_a_recoger.item
	if not suelo.has(item) or ahora() - float(ir_a_recoger.t0) > (10.0 if J.stance == 2 else 3.5) or J.colgado != null or J.vaulting != null:
		ir_a_recoger = null
		return
	# si el jugador se mueve por su cuenta, se cancela
	if J.move_direction.length() > 0.1:
		ir_a_recoger = null
		return
	var alcance := RECOGER_ALCANCE * (0.75 if J.stance == 2 else 1.0)
	if _dist_h(item) > alcance:
		var p: Vector3 = (item.nodo as Node3D).global_position
		J.move_direction = Rbx.flat(p - J.global_position).normalized()
		return
	ir_a_recoger = null
	_empezar_recoger(item)


func _empezar_recoger(item: Dictionary) -> void:
	# con un arma en la mano derecha se coge con la izquierda
	var mano := "L" if (armado() and switching == null) else "R"
	recogiendo = {"t0": ahora(), "dur": RECOGER_DUR_TUMBADO if J.stance == 2 else RECOGER_DUR, "item": item,
		"mano": mano, "cogida": false, "pos": (item.nodo as Node3D).global_position}
	J.firing = false
	J.aiming = false
	end_rest()
	(item.etiqueta as Node3D).visible = false


func _paso_recoger() -> void:
	var r: Dictionary = recogiendo
	var p := (ahora() - float(r.t0)) / float(r.dur)
	var item: Dictionary = r.item
	if not r.cogida:
		var destino: Vector3 = item.nodo.global_position
		if _dist_h(item) > RECOGER_ALCANCE + 0.45 or not J.raycast(J.global_position, destino - J.global_position).is_empty():
			recogiendo = null
			return
		r.pos = destino
	# la mano llega al arma: se queda pegada a la mano
	if not r.cogida and p >= 0.42:
		r.cogida = true
		var nodo := item.nodo as Node3D
		var mano_n: Node3D = J.rig.P.RightHand if r.mano == "R" else J.rig.P.LeftHand
		if nodo is ObjetoDinamico:
			item.nodo = nodo.entregar(mano_n)
		else:
			nodo.reparent(mano_n)
		suelo.erase(item)
		(item.etiqueta as Node3D).queue_free()
		Efectos.sonido(J, "PickupGear", J.global_position, 0.58)
	# al final se guarda (o sustituye a la del mismo hueco, que se suelta al suelo)
	if p >= 1.0:
		recogiendo = null
		if is_instance_valid(item.nodo):
			(item.nodo as Node3D).queue_free()
		dar_arma(item.name, true, item.mag, item.reserve)
		J.notify("Has cogido: " + Armas.WEAPONS[item.name].Tip)


## ---------------------------------------------------------------- entrada
func _unhandled_input(e: InputEvent) -> void:
	var botones := {JOY_BUTTON_X: KEY_R, JOY_BUTTON_Y: KEY_F}
	if J.moto == null:
		botones[JOY_BUTTON_DPAD_DOWN] = KEY_X
		botones[JOY_BUTTON_RIGHT_STICK] = KEY_G
	e = Mando.tecla_equivalente(e, botones)
	if interfaz.abierto() or not cambio_mochila.is_empty():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		accion_primaria(e.pressed)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R: reload()
			KEY_X: set_rest(rest == null)
			KEY_G: patada()
			KEY_F:
				_recoger()
			KEY_F5:
				if not OS.is_debug_build():
					return
				balas_infinitas = not balas_infinitas
				J.notify("Balas infinitas: " + ("SÍ" if balas_infinitas else "NO"))


func accion_primaria(presionada: bool) -> void:
	if not presionada:
		J.firing = false
		return
	if J.health <= 0.0 or J.ragdoll != null or interfaz.abierto() or not cambio_mochila.is_empty():
		return
	var w := cfg()
	if w.is_empty():
		punetazo()
	elif w.Kind == "Gun":
		J.firing = true
		shoot()
	elif J.stance == 2:
		J.notify("No puedes golpear tumbado")
	else:
		melee()


## ---------------------------------------------------------------- recarga
func reload() -> void:
	var w := cfg()
	if w.is_empty() or w.Kind != "Gun" or recargando > 0.0:
		return
	if switching != null or ahora() < draw_until:
		return
	var d := datos_equipado()
	if d.mag >= w.Mag or (d.reserve <= 0 and not balas_infinitas):
		return
	if w.has("ShellTime"):
		# cartucho a cartucho: tantos como falten (y queden)
		var faltan: int = int(w.Mag) - int(d.mag)
		if not balas_infinitas:
			faltan = mini(faltan, int(d.reserve))
		var dur := 0.35 + faltan * float(w.ShellTime) + 0.25
		_cartuchos = {"total": faltan, "metidos": 0}
		recargando = ahora() + dur
		anim.on_reload(equipado, dur, faltan)
		Ruido.emitir(J, J.global_position, C.RUIDO.Recarga, Ruido.ARMA, J)
		return
	recargando = ahora() + w.Reload
	anim.on_reload(equipado, w.Reload)
	Ruido.emitir(J, J.global_position, C.RUIDO.Recarga, Ruido.ARMA, J)
	# grabaciones reales: la del rifle dura ~3 s y la de la pistola ~2 s (se aceleran un poco si la recarga es más rápida)
	var larga := str(w.get("Slot", "")) == "Larga"
	Efectos.sonido(J, "ReloadRifle" if larga else "ReloadPistol", J.global_position, 0.9, (3.0 if larga else 1.9) / float(w.Reload))


func _terminar_recarga() -> void:
	var w := cfg()
	var d := datos_equipado()
	recargando = 0.0
	if w.is_empty() or d.is_empty():
		return
	if w.has("ShellTime"):
		# los cartuchos que la animación no llegó a meter (fotogramas perdidos), se meten ahora
		while not _cartuchos.is_empty() and int(_cartuchos.metidos) < int(_cartuchos.total):
			cartucho_metido()
		_cartuchos = {}
		return
	var take: int = mini(int(w.Mag) - int(d.mag), int(d.reserve))
	if balas_infinitas:
		take = int(w.Mag) - int(d.mag)
		d.mag += take
		return
	d.mag += take
	d.reserve -= take


## casquillo por la ventana de expulsión (a la derecha del arma, algo por detrás de la boca)
func expulsar_casquillo(mz_t: Transform3D, escopeta: bool) -> void:
	var atras := 0.45 if not cfg().get("Slot", "") == "Larga" else 1.0
	var p := mz_t * Vector3(0.08, 0.05, atras)
	var d := mz_t.basis * Vector3(1.0, 0.7, 0.25)
	Efectos.casquillo(J, p, d, escopeta, J.vel_real * 0.8)


## escopeta: la animación avisa cada vez que mete un cartucho (uno a uno, como de verdad)
var _cartuchos := {}


func cartucho_metido() -> void:
	var w := cfg()
	var d := datos_equipado()
	if w.is_empty() or d.is_empty() or _cartuchos.is_empty():
		return
	if int(_cartuchos.metidos) >= int(_cartuchos.total) or int(d.mag) >= int(w.Mag):
		return
	_cartuchos.metidos = int(_cartuchos.metidos) + 1
	d.mag += 1
	Efectos.sonido(J, "Empty", J.global_position, 0.35, 0.8)
	if not balas_infinitas:
		d.reserve = maxi(0, int(d.reserve) - 1)


## ---------------------------------------------------------------- ¿se puede disparar ahí?
## El cuerpo debe poder girar hacia la mira y el cañón no puede estar metido en una pared.
func aim_check() -> Array:
	var w := cfg()
	if w.is_empty() or w.Kind != "Gun":
		return [true, ""]
	var look := Rbx.look(J.camara.global_transform)
	var flat_cam := Vector3(look.x, 0, look.z)
	var bl := Rbx.look(J.root_cf())
	var flat_body := Vector3(bl.x, 0, bl.z)
	if J.moto != null:
		# en la moto (2026-10-30) se dispara en cualquier dirección: hacia la izquierda y detrás por la izquierda
		# el arma pasa a la mano izquierda (Animador). Solo mientras se cambia de mano no se puede disparar
		if anim != null and anim.moto_cambiando():
			return [false, "cambio"]
		return [true, ""]
	if flat_cam.length() > 0.05 and flat_body.length() > 0.05:
		var rel := acos(clampf(flat_cam.normalized().dot(flat_body.normalized()), -1, 1))
		# boca arriba se apunta por encima de los pies (el cuerpo mira al lado contrario)
		if J.stance == 2 and J.supine:
			rel = minf(rel, PI - rel)
		var lim := deg_to_rad(40) if J.stance == 2 else deg_to_rad(75)
		if rel > lim:
			return [false, "body"]
	# pegado a una pared NO se bloquea: la bala sale hacia donde apunta el cañón (ver shoot)
	return [true, ""]


## punto al que apunta la mira (rayo de la cámara, sin dispersión); se calcula una vez por fotograma
var _mira_f := -1
var _mira_p := Vector3.ZERO
func punto_mira() -> Vector3:
	var f := Engine.get_process_frames()
	if f == _mira_f:
		return _mira_p
	_mira_f = f
	var mira := _rayo_mira()
	_mira_p = mira.position
	return _mira_p


func _rayo_mira() -> Dictionary:
	var cam := J.camara.global_transform
	var look := Rbx.look(cam)
	var head: Vector3 = (J.rig.P.Head as Node3D).global_position
	var origin := cam.origin + look * maxf(0.0, (head - cam.origin).dot(look))
	var rango := float(cfg().get("Range", 1000.0))
	var r := _rayo_bala(origin, look, rango)
	return r if not r.is_empty() else {"position": origin + look * rango}


## por dónde sale la bala: del cañón, en la dirección del cañón. Si el cañón está metido en una pared
## (pegado a ella), la bala da en la pared ahí mismo. Devuelve [origen, dirección, impacto_forzado]
func salida_bala() -> Array:
	var mz_t := (modelo_mano.get_node("Muzzle") as Node3D).global_transform
	var dir := (-mz_t.basis.z).normalized()
	# ¿la boca del cañón está metida en una pared? Se mira A LO LARGO DEL ARMA (de la empuñadura a la boca),
	# no desde el pecho: con el arma apoyada sobre un muro, la línea pecho-boca rozaba el propio muro y
	# la bala "salía del torso" contra él
	var empu: Vector3 = modelo_mano.global_position
	var dentro := J.raycast(empu, mz_t.origin - empu)
	# el rayo de la bala empieza en la línea del cañón a la altura de la empuñadura, no en la boca: con
	# un zombi pegado, la boca del cañón queda DENTRO de él (el rayo cuenta los blancos desde dentro)
	var atras := maxf(0.0, (mz_t.origin - empu).dot(dir))
	return [mz_t.origin, dir, dentro, mz_t.origin - dir * atras, mz_t]


## Corrige el paralaje residual al apuntar a un blanco visible. Conserva la boca
## como origen habitual y el tramo posterior si el blanco ya está junto a ella.
func _alinear_tiro_apuntado(boca: Vector3, eje: Vector3, desde: Vector3) -> Array:
	var mira := _rayo_mira()
	var collider: Object = mira.get("collider")
	if collider == null or (not collider.has_meta("objetivo") and not collider is ObjetoDinamico):
		return [eje, desde]
	var punto: Vector3 = mira.position
	var hacia := punto - boca
	var origen := boca
	if hacia.dot(eje) < 0.15:
		origen = desde
		hacia = punto - desde
	if hacia.length_squared() < 0.0025:
		return [eje, desde]
	var cerca := 1.0 - smoothstep(2.0, 9.0, boca.distance_to(punto))
	if eje.angle_to(hacia) > deg_to_rad(lerpf(5.0, 16.0, cerca)):
		return [eje, desde]
	return [hacia.normalized(), origen]


## ---------------------------------------------------------------- apoyar el arma (X)
const LADO_ALCANCE := 2.0 # studs: hasta dónde puede estar la pared para apoyar el arma de lado
## Busca delante una superficie a la altura adecuada (muro bajo, barrera, alféizar...). Tumbado: el suelo.
## (2026-11-03, KangooG) qué apoyos valen con X: encima de superficies horizontales (muros, barreras, alféizares) SÍ;
## de lado contra superficies verticales (paredes, esquinas) NO (desactivado: poner APOYO_LATERAL = true lo vuelve a
## activar tal cual). Tumbado, en el suelo, siempre. El apoyo horizontal de delante también se busca al apuntar
## (apoyo_delante) para que el cuerpo se incorpore y el arma no atraviese la barrera.
const APOYO_HORIZONTAL := true
const APOYO_LATERAL := false
var apoyo_delante = null        # barrera / muro bajo delante al apuntar (solo para no atravesarlo)
const REST_DELANTE_PIE := 0.5        # altura de la parte de delante del arma al apuntar, sobre el centro del cuerpo
const REST_DELANTE_AGACHADO := 0.15


func find_rest():
	var w := cfg()
	if w.is_empty() or w.Kind != "Gun" or J.vaulting != null or J.L.knocked:
		return null
	if J.prone_p > 0.001 and J.prone_p < 0.999:
		return null
	var look := Rbx.look(J.camara.global_transform)
	var fwd := Vector3(look.x, 0, look.z)
	if fwd.length() < 0.1:
		return null
	fwd = fwd.normalized()
	var rp := J.global_position
	if J.stance == 2:
		# boca arriba no hay dónde apoyarla (se apunta por encima de los pies, en el aire)
		if J.supine or J.L.get("supine", false):
			return null
		return {"top": rp.y, "point": rp + fwd * 1.5, "gap": 0.0, "ground": true}
	# el arma solo se apoya en algo que esté a la altura a la que se lleva al apuntar (de pie, un
	# alféizar o un muro alto; agachado, una barrera o un muro bajo). Si el apoyo queda más bajo,
	# hay que agacharse; si queda más alto, no se puede disparar por encima.
	var gun_y := rp.y + J.eye_cur - 0.3 # altura del arma al apuntar
	var feet_y := rp.y - J.center_cur
	rest_motivo = ""
	if APOYO_HORIZONTAL:
		var rh = _apoyo_horizontal(rp, fwd, gun_y, feet_y)
		if rh != null:
			return rh
	if not APOYO_LATERAL:
		return null
	return _apoyo_lateral(rp, fwd, gun_y)


## superficie horizontal delante a la altura del arma (muro, barrera, alféizar), o null
func buscar_apoyo_horizontal():
	var w := cfg()
	if w.is_empty() or w.Kind != "Gun" or J.vaulting != null or J.L.knocked or J.stance == 2:
		return null
	var look := Rbx.look(J.camara.global_transform)
	var fwd := Vector3(look.x, 0, look.z)
	if fwd.length() < 0.1:
		return null
	var rp := J.global_position
	return _apoyo_horizontal(rp, fwd.normalized(), rp.y + J.eye_cur - 0.3, rp.y - J.center_cur)


func _apoyo_horizontal(rp: Vector3, fwd: Vector3, gun_y: float, feet_y: float):
	for d in [1.0, 1.35, 1.7, 2.05]:
		var probe: Vector3 = rp + fwd * d
		var hit := J.raycast(Vector3(probe.x, gun_y + 1.2, probe.z), Vector3(0, -(gun_y + 1.2 - feet_y - 1.0), 0))
		if hit.is_empty() or hit.normal.y < 0.7:
			continue
		var top: float = hit.position.y
		if top <= feet_y + 1.2:
			continue
		# nada en medio entre el cuerpo y el borde
		var from := Vector3(rp.x, top + 0.3, rp.z)
		if not J.raycast(from, fwd * (d - 0.1)).is_empty():
			continue
		# (2026-11-03) el cuerpo se ajusta a la altura del apoyo (Animador._arma_sobre_apoyo): de pie puede bajar
		# doblando las rodillas y los brazos subir un poco el arma; agachado, además, incorporarse. "sube" = cuánto
		# tiene que subir la parte de delante del arma (medida en el juego al apuntar) para quedar encima del apoyo
		var sube := top + 0.02 - (rp.y + (REST_DELANTE_PIE if J.stance == 0 else REST_DELANTE_AGACHADO))
		var sube_max := 0.35 if J.stance == 0 else 1.2
		var baja_max := 1.1 if J.stance == 0 else 0.6
		if sube < -baja_max:
			rest_motivo = "bajo"
			continue
		if sube > sube_max:
			rest_motivo = "alto"
			continue
		return {"top": top, "point": hit.position, "gap": -sube, "ground": false}
	return null


func _apoyo_lateral(rp: Vector3, fwd: Vector3, gun_y: float):
	# APOYO LATERAL: de lado a una pared (o al borde de una esquina), el arma se apoya contra ella.
	# Hace falta una pared vertical justo al lado del arma, más o menos paralela a donde se apunta
	var der := Vector3(-fwd.z, 0, fwd.x)
	for d: float in [0.4, 0.9, 1.4]:
		var base: Vector3 = Vector3(rp.x, gun_y, rp.z) + fwd * d
		for lado: float in [-1.0, 1.0]:
			var hl := J.raycast(base, der * lado * LADO_ALCANCE)
			if hl.is_empty():
				continue
			var n: Vector3 = hl.normal
			if absf(n.y) > 0.3 or absf(n.dot(fwd)) > 0.6:
				continue
			return {"top": gun_y, "point": hl.position, "gap": 0.0, "ground": false, "lado": true, "normal": n}
	return null


func end_rest() -> void:
	if rest == null:
		return
	rest = null
	# se sigue apuntando solo si se mantiene el clic derecho
	J.aiming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or J._mando_apuntando


func set_rest(on: bool) -> void:
	if not on:
		end_rest()
		return
	if J.moto != null:
		return
	if J.move_direction.length() > 0.1:
		J.notify("Quédate quieto para apoyar el arma")
		return
	var r = find_rest()
	if r == null:
		var w := cfg()
		if w.is_empty() or w.Kind != "Gun":
			J.notify("Necesitas un arma de fuego")
		elif J.stance == 2 and J.supine:
			J.notify("Boca arriba no puedes apoyar el arma")
		elif rest_motivo == "bajo":
			J.notify("El apoyo está muy bajo para el arma: agáchate")
		elif rest_motivo == "alto":
			J.notify("El apoyo está demasiado alto para el arma")
		else:
			J.notify("No hay dónde apoyar el arma aquí")
		return
	r.yaw0 = J.yaw
	r.stance = J.stance
	r.t0 = ahora()
	rest = r
	J.aiming = true


## ---------------------------------------------------------------- disparar
func shoot() -> void:
	if recogiendo != null:
		return
	var w := cfg()
	if w.is_empty() or w.Kind != "Gun" or J.health <= 0 or J.vaulting != null or J.L.gettingUp or J.ragdoll != null:
		return
	if switching != null or ahora() < draw_until:
		return
	if cc.bloqueo or cc.accion != null:
		return
	# No disparar desde la cámara si el arma visual todavía no está disponible.
	if modelo_mano == null or not modelo_mano.visible or not modelo_mano.has_node("Muzzle"):
		return
	var now := ahora()
	# humanamente imposible disparar ahí: se bloquea (y se reintenta un instante mientras el arma se alinea)
	if not aim_check()[0]:
		if pending_shot == null:
			pending_shot = now
		return
	pending_shot = null
	if now - last_shot < 60.0 / w.RPM:
		return
	if recargando > 0.0:
		# la escopeta deja de recargar para disparar (con los cartuchos que ya ha metido)
		if w.has("ShellTime") and int(datos_equipado().mag) > 0:
			recargando = 0.0
			_cartuchos = {}
			anim.cancelar_recarga()
		else:
			return
	var d := datos_equipado()
	if d.mag <= 0:
		last_shot = now
		Efectos.sonido(J, "Empty", J.global_position, 0.4, 0.6)
		Ruido.emitir(J, J.global_position, C.RUIDO.Vacio, Ruido.ARMA, J)
		J.firing = false
		reload()
		return
	last_shot = now
	if not balas_infinitas:
		d.mag -= 1
	# el disparo se oye muy lejos (radio "Alert" del arma)
	Ruido.emitir(J, J.global_position, float(w.Alert), Ruido.DISPARO, J)

	# dispersión: apuntar, movimiento, saltar y ráfaga
	var move_speed := Vector3(J.vel_real.x, 0, J.vel_real.z).length()
	if J.moto != null:
		# en la moto se mueve el vehículo, no los pies: dispara bastante mejor que corriendo
		move_speed = minf(move_speed, 30.0) * 0.45
	var spread: float = ((w.AimSpread if J.aiming else w.HipSpread) * (1.0 + move_speed / 18.0) + spread_bloom) * C.STANCE[J.stance].Spread
	if not J.en_suelo:
		spread *= 2.5
	# apoyada: mucho más precisa y la ráfaga se abre menos
	if rest != null:
		spread *= C.REST.ProneSpread if rest.ground else C.REST.Spread
	spread_bloom = minf(6.0, spread_bloom + (0.45 if w.Auto else 0.9) * (0.4 if rest != null else 1.0))

	# la bala sale del CAÑÓN y en la dirección del CAÑÓN (el animador orienta el arma hacia la mira al
	# apuntar o disparar). Si entre el arma y lo que se ve en la mira hay algo (esquina, muro bajo,
	# la pared contra la que está pegado), la bala da ahí; el círculo rojo del HUD lo avisa.
	var sb := salida_bala()
	var origin: Vector3 = sb[0]
	var eje: Vector3 = sb[1]
	var forzado: Dictionary = sb[2]
	var desde: Vector3 = sb[3]
	if J.aiming and forzado.is_empty():
		var alineado := _alinear_tiro_apuntado(origin, eje, desde)
		eje = alineado[0]
		desde = alineado[1]
	# perdigones (escopeta): varios rayos con su propia dispersión; un solo marcador de impacto
	var n_balas := int(w.get("Pellets", 1))
	var pell := float(w.get("PelletSpread", 0.0))
	var mz_t: Transform3D = sb[4]
	var mato := false
	var cabeza := false
	var acerto := false
	var impacto_superficie := Vector3.INF
	var impactos_audibles := 0
	var agua := J.get_tree().get_first_node_in_group("volumen_agua")
	var r0 := deg_to_rad(spread) * sqrt(randf())
	var a0 := randf() * TAU
	var eje0 := Rbx.look(Rbx.look_at(Vector3.ZERO, eje) * Rbx.ang(cos(a0) * r0, sin(a0) * r0, 0))
	for nb in n_balas:
		var dir := eje0
		if n_balas > 1:
			var rp := deg_to_rad(pell) * sqrt(randf())
			var ap := randf() * TAU
			dir = Rbx.look(Rbx.look_at(Vector3.ZERO, eje0) * Rbx.ang(cos(ap) * rp, sin(ap) * rp, 0))
		var rango := float(w.Range) + desde.distance_to(origin)
		var fin_aire := desde + dir * rango
		var entrada := float(agua.entrada_gota(desde, fin_aire)) if agua != null and forzado.is_empty() else -1.0
		var cruce := desde.lerp(fin_aire, entrada) if entrada >= 0.0 else fin_aire
		var alcance_agua := float(agua.alcance_sumergido(n_balas > 1)) if entrada >= 0.0 else 0.0
		var recorrido := minf(rango, desde.distance_to(cruce) + alcance_agua)
		var res := forzado if not forzado.is_empty() else _rayo_bala(desde, dir, recorrido)
		var punto_bala := desde + dir * recorrido if res.is_empty() else Vector3(res.position)
		var incide_agua := entrada >= 0.0 and (punto_bala - cruce).dot(dir) >= -0.001
		var energia := 1.0
		if incide_agua:
			var distancia := maxf(0.0, (punto_bala - cruce).dot(dir))
			energia = 0.38 * exp(-3.1 * distancia / alcance_agua)
			if entrada > 0.0:
				agua.impacto_agua(cruce, dir, 0.26 if n_balas > 1 else 0.37)
		var tipo_superficie := "none"
		var intensidad := clampf(sqrt(float(w.Damage) / 28.0) * (0.67 if n_balas > 1 else 1.0), 0.35, 1.55)
		var normal := Vector3.UP
		if not res.is_empty():
			punto_bala = res.position
			intensidad *= lerpf(1.0, 0.72, clampf(origin.distance_to(punto_bala) / float(w.Range), 0.0, 1.0))
			normal = res.normal
			if normal.length() < 0.1: # el rayo empezó dentro (blanco pegado al arma)
				normal = -dir
			tipo_superficie = "surface"
			var col: Object = res.collider
			if col is RigidBody3D and not col.has_meta("objetivo"):
				ObjetoDinamico.impactar(col, punto_bala, dir * ImpactoBalistico.impulso(equipado) * energia * 4.0)
			# zonas de impacto de un blanco (maniquí o zombi): ver "contrato de objetivo" en docs/RUIDO_Y_ZOMBIS.md
			if col and col.has_meta("objetivo"):
				tipo_superficie = "flesh"
				var obj = col.get_meta("objetivo")
				var pieza: String = res.pieza if res.has("pieza") else col.get_meta("pieza")
				var dmg: float = w.Damage * Maniqui.mult_pieza(pieza, w) * energia
				# caída de daño con la distancia
				if punto_bala.distance_to(origin) > float(w.Range) * 0.5:
					dmg *= 0.75
				intensidad = clampf(sqrt(dmg / 30.0), 0.45, 1.65)
				var energia_impacto: float = dmg / float(w.HeadMult) if pieza == "Head" else dmg
				if not obj is Zombi:
					Efectos.blood_at(J, punto_bala, normal, intensidad)
				var estaba_vivo: bool = obj.vivo()
				var killed := false
				if obj.has_method("recibir_disparo"):
					var factor := 0.75 if punto_bala.distance_to(origin) > float(w.Range) * 0.5 else 1.0
					var impulso := dir * ImpactoBalistico.impulso(equipado) * factor * energia
					if obj is Zombi:
						killed = obj.recibir_disparo(dmg, pieza, impulso, punto_bala, energia_impacto)
					else:
						killed = obj.recibir_disparo(dmg, pieza, impulso, punto_bala)
				elif estaba_vivo:
					killed = obj.recibir_danio(dmg, pieza, dir * (45.0 if n_balas == 1 else 12.0) * energia)
				if obj is Zombi and not incide_agua:
					var fractura := 1.0 if equipado == "Francotirador" else (0.47 if n_balas > 1 else 0.28)
					obj.trauma_cortante(pieza, energia_impacto * fractura, dir, punto_bala)
				if estaba_vivo:
					acerto = true
					mato = mato or killed
					cabeza = cabeza or pieza == "Head"
			elif impacto_superficie == Vector3.INF and not incide_agua:
				impacto_superficie = punto_bala
		# trazadoras: todas las balas; de los perdigones, solo algunas
		var fin_trazadora := cruce if incide_agua else punto_bala
		if (n_balas == 1 or nb % 3 == 0) and (fin_trazadora - origin).dot(dir) > 0.0:
			Efectos.tracer(J, origin, fin_trazadora)
		if tipo_superficie == "flesh" or (tipo_superficie == "surface" and not incide_agua):
			var audible := impactos_audibles < 3
			Efectos.impacto(J, punto_bala, normal, tipo_superficie, intensidad, res.get("collider"),
				dir, int(res.get("shape", -1)), audible)
			if audible:
				impactos_audibles += 1
		if not forzado.is_empty():
			break
	if acerto:
		_confirmar(mato, cabeza)

	# efectos
	Efectos.sonido(J, w.Sound, J.global_position, 1.3, 0.95 + randf() * 0.1)
	var fuerza := {"Pistola": 0.8, "Revolver": 1.1, "Subfusil": 0.75, "Escopeta": 1.5, "Francotirador": 1.4}.get(equipado, 1.0) as float
	Efectos.muzzle_flash(J, mz_t, fuerza)
	# casquillo (las de corredera y cerrojo lo sueltan al accionarlas; el revólver no expulsa)
	if not w.get("Pump", false) and not w.get("Bolt", false) and equipado != "Revolver":
		expulsar_casquillo(mz_t, false)
	var tipo := "surface" if impacto_superficie != Vector3.INF else "none"
	var hit_pos := impacto_superficie
	# la bala que golpea una superficie también suena allí (sin "fuente": los zombis van a mirar ese
	# sitio, no saben que ha sido el jugador). Disparar a una pared lejana sirve para distraerlos.
	if tipo == "surface":
		Ruido.emitir(J, hit_pos, C.RUIDO.Impacto, Ruido.IMPACTO, null)
	anim.on_shot(equipado)

	# retroceso
	var k: float = (0.65 if J.aiming else 1.0) * C.STANCE[J.stance].Recoil * (C.REST.Recoil if rest != null else 1.0)
	J.pitch = clampf(J.pitch + deg_to_rad(w.Recoil * k * (0.8 + randf() * 0.4)), -1.35, 1.2)
	J.yaw += deg_to_rad((randf() - 0.5) * 2.0 * w.RecoilYaw * k)
	J.shake = minf(1.0, J.shake + (0.12 if w.Auto else 0.25) * (0.35 if rest != null else 1.0))


## rayo de una bala (escenario y zonas de impacto de los blancos). Un blanco con un único cuerpo de
## impacto (el zombi) dice qué pieza ha tocado la bala; si pasa sin tocar ninguna (entre los brazos),
## la bala sigue (ver "contrato de objetivo" en docs/RUIDO_Y_ZOMBIS.md)
func _rayo_bala(origin: Vector3, dir: Vector3, rango: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * rango, 1 | 2 | ObjetoDinamico.CAPA)
	q.hit_from_inside = true # un blanco pegado al arma también cuenta
	var excluir: Array[RID] = [J.get_rid()]
	if J.moto != null:
		excluir.append(J.moto.get_rid()) # la moto que conduce no para sus balas
	var res := {}
	for intento in 4:
		q.exclude = excluir
		res = J.get_world_3d().direct_space_state.intersect_ray(q)
		var c: Object = res.get("collider")
		if res.is_empty() or c == null or not c.has_meta("objetivo"):
			break
		var objetivo = c.get_meta("objetivo")
		if c.has_meta("pieza"):
			var nombre: String = c.get_meta("pieza")
			if not (objetivo is Zombi) or not objetivo._piezas_rotas.has(nombre):
				break
			var t: float = objetivo.distancia_impacto_pieza(nombre, origin, dir)
			if t >= 0.0 and t <= rango:
				res.position = origin + dir * t
				break
		else:
			var imp: Dictionary = objetivo.impacto_bala(origin, dir)
			if not imp.is_empty() and (Vector3(imp.punto) - origin).dot(dir) <= rango:
				res.position = imp.punto
				res.pieza = imp.pieza
				break
		excluir.append(res.rid)
		res = {}
	return res


func _confirmar(killed: bool, headshot: bool) -> void:
	hit_t = ahora()
	hit_color = Color8(230, 40, 40) if killed else (Color8(255, 210, 80) if headshot else Color.WHITE)
	Efectos.sonido(J, "Hit", null, 0.5, 1.6 if headshot else 1.2)
	if killed:
		J.notify("DISPARO A LA CABEZA" if headshot else "BAJA")


## ---------------------------------------------------------------- cuerpo a cuerpo
var _golpe_tras_frenar := ""
var _golpe_caduca := -9.0

func _esperar_frenada(tipo: String) -> bool:
	if J.moto != null:
		return false
	if J.L.sprinting or (Rbx.flat(J.vel_real).length() > C.PLAYER.WalkSpeed * 1.1):
		_golpe_tras_frenar = tipo
		_golpe_caduca = ahora() + 0.7
		J._frenar_combate_hasta = ahora() + 0.25
		return true
	return false


var _siguiente_golpe := ""
const VENTANA_COMBO := 0.18

func cancelar_pedidos() -> void:
	_siguiente_golpe = ""
	_golpe_tras_frenar = ""
	_puno_pedido = -9.0


func melee() -> void:
	if _esperar_frenada("arma"):
		return
	if recogiendo != null:
		return
	var w := cfg()
	if w.is_empty() or w.Kind != "Melee" or J.health <= 0 or J.vaulting != null or J.ragdoll != null or J.L.gettingUp:
		return
	if switching != null or ahora() < draw_until:
		return
	var now := ahora()
	if J.moto == null:
		if not cc_puede() or not CombateCC.GOLPES.has(equipado):
			return
	elif not Armas.en_moto(equipado):
		return
	var disponible := last_melee + float(w.Cooldown)
	if cc.accion != null:
		if cc.accion.tipo != "golpe":
			return
		disponible = maxf(disponible, float(cc.accion.t0) + float(cc.accion.dur))
	if now < disponible or cc.accion != null:
		if disponible - now <= VENTANA_COMBO and cc_puede():
			_siguiente_golpe = equipado
		return
	_siguiente_golpe = ""
	if J.stamina < w.Stamina * 0.5 and not J.estamina_infinita:
		J.notify("Estás agotado")
		return
	var seguido := now - last_melee < float(w.Cooldown) + 0.85
	last_melee = now
	if not J.estamina_infinita:
		J.stamina = maxf(0.0, J.stamina - w.Stamina)
	if J.moto == null:
		var nuevos: Array = CombateCC.GOLPES[equipado]
		var blanco := cc_blanco(4.6)
		var bajo: bool = not blanco.is_empty() and not blanco[1].en_pie() and blanco[0] < CC_PISOTON.alcance
		var vg := _arco_arma(blanco, seguido)
		var ag: Dictionary = nuevos[vg]
		if bajo:
			ag = CombateCC.SUELO
		var dur_g: float = float(ag.dur)
		cc.accion = {"tipo": "golpe", "clase": cc_clase(), "base": equipado, "bajo": bajo, "var": vg, "t0": now, "dur": dur_g,
			"avance_prev": 0.0, "extra": _cc_extra(float(w.Range) * 0.55) * 0.5}
		cc_golpes.append([now + dur_g * float(ag.golpe), "golpe", {"arma": equipado}])
		J.shake = minf(1.0, J.shake + 0.15)
		impacto.preparar(cc.accion, ag)
		_anunciar_ataque()
		return
	Ruido.emitir(J, J.global_position, C.RUIDO.GolpeAire, Ruido.GOLPE, J)
	anim.on_melee(equipado)
	golpes_pendientes.append([now + float(w.HitTime) * 0.6, equipado])
	J.shake = minf(1.0, J.shake + 0.15)


func _lado_blanco(blanco: Array) -> float:
	if blanco.is_empty():
		return 0.0
	return J.root_cf().basis.x.dot(blanco[1].global_position - J.global_position)


func _arco_arma(blanco: Array, seguido: bool) -> int:
	# El golpe parte del lado abierto. El reverso aprovecha la salida del anterior.
	var clave := "golpe_" + equipado
	var v := 1 if _lado_blanco(blanco) < -0.45 else 0
	if not blanco.is_empty() and ((equipado == "Cuchillo" and blanco[0] > 3.0) or J.duelo.vulnerable(blanco[1], ahora())):
		v = 2
	if seguido and _cc_ultima.has(clave):
		v = (int(_cc_ultima[clave]) + 1) % 3
	_cc_ultima[clave] = v
	return v


# Segmentos locales del filo o cuerpo contundente, medidos sobre ModelosArmas (studs).
const CONTACTO_ARMA := {
	"Cuchillo": [Vector3(0, 0, -0.25), Vector3(0, 0, -0.93), 0.08],
	"Machete": [Vector3(0, 0, -0.30), Vector3(0, 0, -1.67), 0.13],
	"Bate": [Vector3(0, 0, -0.39), Vector3(0, 0, -2.28), 0.17],
	"Hacha": [Vector3(0, 0.42, -1.68), Vector3(0, -0.52, -1.68), 0.13],
	"Palanca": [Vector3(0, 0, -0.18), Vector3(0, 0, -1.65), 0.06],
}


## Solo consume el golpe si el segmento animado toca un cuerpo que se puede mover.
func _golpear_objeto(desde: Vector3, hasta: Vector3, impulso: Vector3) -> bool:
	if desde.is_equal_approx(hasta):
		return false
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, 1 | ObjetoDinamico.CAPA, [J.get_rid()])
	q.hit_from_inside = true
	var res := J.get_world_3d().direct_space_state.intersect_ray(q)
	var cuerpo := res.get("collider") as RigidBody3D
	if cuerpo == null or cuerpo.has_meta("objetivo"):
		return false
	if not J.raycast(J.root_cf().origin, res.position - J.root_cf().origin).is_empty():
		return false
	return ObjetoDinamico.impactar(cuerpo, res.position, impulso)


func _resolver_golpe(arma: String) -> bool:
	if modelo_mano == null or not modelo_mano.visible or not CONTACTO_ARMA.has(arma):
		return false
	var perfil: Array = CONTACTO_ARMA[arma]
	var inicio := modelo_mano.to_global(perfil[0])
	var fin := modelo_mano.to_global(perfil[1])
	var trayectos: Array[Vector3] = [inicio, fin]
	var barrido := Vector3.ZERO
	if is_instance_valid(_cc_arma_muestreada) and _cc_arma_muestreada == modelo_mano:
		var previo_i: Vector3 = _cc_arma_previa * perfil[0]
		var previo_f: Vector3 = _cc_arma_previa * perfil[1]
		if maxf(previo_i.distance_squared_to(inicio), previo_f.distance_squared_to(fin)) < 6.25:
			barrido = fin - previo_f
			for fraccion in [0.0, 0.5, 1.0]:
				trayectos.append(previo_i.lerp(previo_f, fraccion))
				trayectos.append(inicio.lerp(fin, fraccion))
	var w: Dictionary = Armas.WEAPONS[arma]
	for blanco in _cc_blancos(float(w.Range) + 1.5):
		var man = blanco[1]
		if J.moto == null and cc.accion != null and cc.accion.get("bajo", false) == man.en_pie():
			continue
		for pn in man.rig.P:
			if pn == "HumanoidRootPart":
				continue
			var parte: Node3D = man.rig.P[pn]
			var tam: Vector3 = parte.get_meta("size")
			var caja := AABB(-tam * 0.5, tam).grow(perfil[2])
			var inversa := parte.global_transform.affine_inverse()
			for i in range(0, trayectos.size(), 2):
				var local := inversa * trayectos[i]
				var contacto = local if caja.has_point(local) else caja.intersects_segment(local, inversa * trayectos[i + 1])
				if contacto == null:
					continue
				var punto := parte.to_global(contacto)
				if not J.raycast(J.root_cf().origin, punto - J.root_cf().origin).is_empty():
					continue
				_aplicar_contacto_arma(man, pn, punto, w, barrido)
				return true
	var direccion := (Rbx.look(J.root_cf()) + barrido.normalized() * 0.6).normalized()
	for i in range(0, trayectos.size(), 2):
		if _golpear_objeto(trayectos[i], trayectos[i + 1], direccion * 7.0):
			return true
	return false


func _aplicar_contacto_arma(man, pieza: String, ppos: Vector3, w: Dictionary, barrido := Vector3.ZERO) -> void:
	var look := Rbx.look(J.root_cf())
	var crit := pieza == "Head"
	var contra := J.moto == null and J.duelo.consumir(man, ahora())
	var sorpresa := _emboscada(man)
	var bonus := 1.75 if sorpresa else (1.55 if contra else 1.0)
	if J.moto != null:
		bonus += clampf(absf(J.moto.velocidad()) / 60.0, 0.0, 0.7)
	var dmg: float = w.Damage * (w.HeadMult if crit else 1.0) * bonus
	# (al que está en el suelo, el golpe va hacia abajo y sacude su ragdoll)
	var imp_v: Vector3 = look * float(w.Knockback) if man.en_pie() else (look * 0.4 + Vector3.DOWN).normalized() * float(w.Knockback) * 2.5
	var contundente: bool = str(w.get("Sound", "Flesh")) == "Blunt"
	var fuerza := clampf(dmg / 45.0, 0.5, 1.5)
	var rotura := false
	var patron := Efectos.Patron.GOLPE if contundente else Efectos.Patron.CORTE
	var sesgo := barrido.slide(look).normalized() * (0.57 if contundente else 1.05)
	var salida := (-look + sesgo).normalized()
	if man is Zombi:
		var entrada := look if man.en_pie() else imp_v.normalized()
		var factor := 1.52 if equipado in ["Machete", "Hacha"] else 1.20
		rotura = man.romper_bloques(pieza, ppos, entrada, dmg * factor, sesgo, patron)
		if not rotura and (not contundente or crit):
			Efectos.herida(man.rig.P[pieza], ppos, -look, 0.35 * fuerza, not contundente)
	# Registrar la postura al tocar, antes de que el propio impacto lo derribe.
	impacto.golpe("golpe", man, pieza, ppos, clampf(dmg / 3.0, 5.0, 18.0), look)
	var killed: bool = man.recibir_danio(dmg, pieza, imp_v, true) if man is Zombi else man.recibir_danio(dmg, pieza, imp_v)
	if man is Zombi and equipado in ["Machete", "Hacha"]:
		man.trauma_cortante(pieza, float(w.Damage) if crit else dmg, look, ppos)
	Ruido.emitir(J, ppos, C.RUIDO.GolpeContundente if contundente else C.RUIDO.GolpeCarne, Ruido.GOLPE, J)
	_confirmar(killed, crit)
	if not killed and man.en_pie():
		var p_derribo := float(w.get("Derriba", 0.0))
		var rompe := false
		if man is Zombi and J.moto == null:
			rompe = man.ceder_equilibrio(0.35 + p_derribo * 0.6 + (0.32 if crit else 0.0), sorpresa or contra or (crit and p_derribo > 0.0))
		else:
			rompe = p_derribo > 0.0 and (crit or randf() < p_derribo)
		if rompe:
			# batazo: lo derriba y luego se levanta
			man.derribar(look * 38 + Vector3(0, 12, 0), 2.2)
		else:
			man.empujar(look * float(w.Knockback) * 0.8, float(w.get("Stagger", 0.45)))
	# La propia rotura ya emite el chorro y el abanico principal.
	if not rotura:
		Efectos.blood_at(J, ppos, salida, fuerza * (1.05 if contundente else 1.45), 1.25, 1.16 if contundente else 0.58, patron, barrido)
		if man is Zombi:
			var parte: Node3D = man.rig.P[pieza]
			Efectos.chorro(parte, parte.to_local(ppos), parte.global_basis.inverse() * salida, fuerza,
				0.27 if contundente else 0.59, 0.16 if contundente else 0.095)
	Efectos.sonido(J, "BatHit" if contundente else "Blade", ppos, 0.85)


## ---------------------------------------------------------------- combate cuerpo a cuerpo (2026-11-08, KangooG)
## Clic derecho mantenido: con arma blanca o sin arma, GUARDIA (con arma de fuego sigue siendo apuntar).
## Con el clic derecho mantenido: Espacio mantenido = BLOQUEO (si se pone justo antes del golpe, PARADA: no hace daño
## y el zombi se tambalea) y doble Espacio = EMPUJÓN (con las manos si el arma es corta; con el arma si es larga).
## G = PATADA frontal (con cualquier arma, de pie): hace daño, empuja y puede tirarlo; gasta estamina.
## Las animaciones salen de Blender (CombateCC, animaciones/blender/combate/); el Animador las pone (_paso_cc).
const CC_DOBLE := 0.32            # s entre las dos pulsaciones de Espacio para el empujón
const CC_PARADA := 0.28           # s: bloqueo puesto como mucho tanto antes del golpe = parada
const CC_BLOQUEO_DANIO := 0.25    # parte del daño que pasa bloqueando
const CC_BLOQUEO_GASTO := 0.9     # estamina por punto de daño parado
const CC_EMPUJON := {"estamina": 8.0, "espera": 0.7, "alcance": 3.3, "empuje": 46.0, "tambaleo": 1.2, "danio": 0.0}
const CC_EMPUJON_ARMA := {"estamina": 10.0, "espera": 0.8, "alcance": 3.5, "empuje": 50.0, "tambaleo": 1.2, "danio": 4.0}
const CC_PATADA := {"estamina": 14.0, "espera": 0.9, "alcance": 3.6}
const CC_PISOTON := {"estamina": 12.0, "espera": 0.85, "alcance": 4.2, "cabeza": 1.8}
const CC_PUNO := {"estamina": 4.0, "espera": 0.08, "alcance": 3.4, "seguido": 1.0}
const CC_ACERCA := 0.7            # studs: si el blanco está algo más lejos, el cuerpo avanza algo más para llegar
const CC_CONO := 0.45             # coseno: lo que está delante (unos 63° a cada lado)
var paso_puno := Vector3.ZERO
var cc := {"guardia": false, "bloqueo": false, "bloqueo_t0": -9.0, "accion": null}
var _cc_espacio := false          # Espacio mantenido (con el clic derecho)
var _cc_espacio_t := -9.0         # última pulsación de Espacio
var _cc_listo_t := -9.0           # hasta cuándo no se puede empezar otra acción
var _cc_roto_t := -9.0            # guardia rota (sin estamina): hasta cuándo no se puede bloquear
var _cc_ultima := {}              # tipo -> última variante (para no repetir)
var cc_golpes := []               # impactos pendientes [hora, tipo, datos]
var _puno_n := 0                  # puñetazos seguidos (directo, cruzado, gancho, gancho de abajo)
var _puno_t := -9.0
var _puno_ult := 0                 # último puñetazo (y el de antes): Arsenal.punetazo no los repite
var _puno_ult2 := -1
var _puno_pedido := -9.0          # clic durante un puñetazo: el siguiente sale en cuanto termine (si fue hace poco)


## animación (CombateCC) de una acción en curso
func cc_anim(ac: Dictionary) -> Dictionary:
	if ac.get("bajo", false):
		return CombateCC.SUELO
	match str(ac.tipo):
		"empujon":
			return CombateCC.EMPUJON[ac.clase][ac["var"]]
		"golpe":
			return CombateCC.GOLPES[ac.base][ac["var"]]
		"puno":
			return CombateCC.PUNOS[ac["var"]]
		"pisoton":
			return CombateCC.PISOTON[ac["var"]]
	return CombateCC.PATADA[ac["var"]]


## clase de combate del arma en la mano (CombateCC): manos, corta, larga, fuego_corta, fuego_larga
func cc_clase() -> String:
	var w := cfg()
	if w.is_empty():
		return "manos"
	if w.Kind == "Gun":
		return "fuego_corta" if w.Slot == "Corta" else "fuego_larga"
	return "corta" if w.Slot == "BlancaCorta" else "larga"


## ¿puede pelear ahora? (de pie o agachado, en el suelo, sin estar ocupado)
func cc_puede(de_pie := false) -> bool:
	if J.health <= 0 or J.moto != null or J.vaulting != null or J.colgado != null or J.ragdoll != null:
		return false
	if J.L.get("knocked", false) or J.L.get("gettingUp", false) or J.levantando_moto != null:
		return false
	if J.stance == 2 or J.prone_p > 0.01 or (de_pie and J.stance != 0) or not J.en_suelo:
		return false
	if switching != null or ahora() < draw_until or recogiendo != null or rest != null:
		return false
	return true


## Espacio con el clic derecho mantenido: el Jugador pregunta antes de saltar
func cc_quiere_espacio() -> bool:
	return J.aiming and cc_puede()


func cc_espacio(pulsado: bool) -> void:
	var now := ahora()
	if not pulsado:
		_cc_espacio = false
		return
	_cc_espacio = true
	if now - _cc_espacio_t < CC_DOBLE:
		_cc_espacio_t = -9.0
		empujon()
		return
	_cc_espacio_t = now
	if now >= _cc_roto_t:
		cc.bloqueo_t0 = now


func _cc_variante(tipo: String, n: int) -> int:
	# "bolsa": salen todas las variantes en orden al azar antes de repetir ninguna (y nunca la misma dos veces seguidas)
	if n <= 1:
		return 0
	var bolsa: Array = _cc_ultima.get(tipo + "_bolsa", [])
	if bolsa.is_empty():
		for i in n:
			bolsa.append(i)
		bolsa.shuffle()
		if int(bolsa[0]) == int(_cc_ultima.get(tipo, -1)):
			bolsa.push_back(bolsa.pop_front())
	var v: int = bolsa.pop_front()
	_cc_ultima[tipo + "_bolsa"] = bolsa
	_cc_ultima[tipo] = v
	return v


func _cc_empezar(_tipo: String, coste: float, espera: float) -> bool:
	var now := ahora()
	if now < _cc_listo_t or cc.accion != null or now - last_melee < 0.35:
		return false
	if J.stamina < coste * 0.5 and not J.estamina_infinita:
		J.notify("Estás agotado")
		return false
	if not J.estamina_infinita:
		J.stamina = maxf(0.0, J.stamina - coste)
	_cc_listo_t = now + espera
	if recargando > 0.0:
		recargando = 0.0
		anim.cancelar_recarga()
	return true


func empujon() -> void:
	if not cc_puede():
		return
	var clase := cc_clase()
	var lista: Array = CombateCC.EMPUJON[clase]
	var con_arma := clase in ["larga", "fuego_larga"]
	var p: Dictionary = CC_EMPUJON_ARMA if con_arma else CC_EMPUJON
	if not _cc_empezar("empujon", p.estamina, p.espera):
		return
	var v := _cc_variante("empujon_" + clase, lista.size())
	var a: Dictionary = lista[v]
	var now := ahora()
	cc.accion = {"tipo": "empujon", "clase": clase, "var": v, "t0": now, "dur": float(a.dur), "avance_prev": 0.0,
		"extra": _cc_extra(float(p.alcance))}
	cc_golpes.append([now + float(a.dur) * float(a.golpe), "empujon", p])
	impacto.preparar(cc.accion, a)
	Efectos.sonido(J, "Swing", J.global_position, 0.6, 0.75 + randf() * 0.15)


func _blanco_caido() -> bool:
	var bl := cc_blanco(CC_PISOTON.alcance)
	return not bl.is_empty() and not bl[1].en_pie()


func patada() -> void:
	# Comprobar también la entrada actual: G puede llegar antes de actualizar L.sprinting.
	if J.L.sprinting or ((Input.is_physical_key_pressed(KEY_SHIFT) or J._correr_mando) and J._leer_movimiento().length() > 0.1 and not J.aiming and not J.firing and not J.exhausted):
		return
	if not cc_puede(true):
		return
	# con el blanco en el suelo delante, pisotón
	if _blanco_caido():
		pisoton()
		return
	if not _cc_empezar("patada", CC_PATADA.estamina, CC_PATADA.espera):
		return
	var v := _cc_variante("patada", CombateCC.PATADA.size())
	var a: Dictionary = CombateCC.PATADA[v]
	var now := ahora()
	cc.accion = {"tipo": "patada", "clase": cc_clase(), "var": v, "t0": now, "dur": float(a.dur), "avance_prev": 0.0,
		"extra": _cc_extra(float(CC_PATADA.alcance))}
	cc_golpes.append([now + float(a.dur) * float(a.golpe), "patada", a])
	impacto.preparar(cc.accion, a)
	Efectos.sonido(J, "Swing", J.global_position, 0.7, 0.65 + randf() * 0.15)


## G con un zombi (o muñeco) en el suelo delante: PISOTÓN (sube la rodilla y baja el pie con todo el peso)
func pisoton() -> void:
	if not _cc_empezar("pisoton", CC_PISOTON.estamina, CC_PISOTON.espera):
		return
	var v := _cc_variante("pisoton", CombateCC.PISOTON.size())
	var a: Dictionary = CombateCC.PISOTON[v]
	var now := ahora()
	cc.accion = {"tipo": "pisoton", "clase": cc_clase(), "var": v, "t0": now, "dur": float(a.dur), "avance_prev": 0.0,
		"extra": _cc_extra(CC_PISOTON.alcance - 1.2)}
	cc_golpes.append([now + float(a.dur) * float(a.golpe), "pisoton", a])
	impacto.preparar(cc.accion, a)
	Efectos.sonido(J, "Swing", J.global_position, 0.6, 0.6 + randf() * 0.1)


## SIN ARMA, clic izquierdo: puñetazos encadenados (directo, cruzado, gancho, gancho de abajo; si pasa un rato, vuelve
## a empezar por el directo)
func punetazo() -> void:
	if _esperar_frenada("puno"):
		return
	if equipado != "" or not cc_puede():
		return
	var now := ahora()
	if cc.accion != null:
		if cc.accion.tipo == "puno":
			_puno_pedido = now
		return
	if not _cc_empezar("puno", CC_PUNO.estamina, CC_PUNO.espera):
		return
	if now - _puno_t > float(CC_PUNO.seguido):
		_puno_n = 0
	# Los pares L/R de Blender son directos, ganchos y golpes de abajo.
	# Alternar el apoyo incluso si el adversario cambia de lado en el combo.
	var blanco := cc_blanco(4.6)
	var mano := 1 if _lado_blanco(blanco) > 0.35 else 0
	if _puno_n > 0:
		mano = 1 - _puno_ult % 2
	var familia := 0
	if not blanco.is_empty() and J.duelo.vulnerable(blanco[1], now):
		familia = 2
	elif not blanco.is_empty() and blanco[0] < 2.55:
		familia = 1 if _puno_n % 3 != 2 else 2
	elif _puno_n % 3 == 2:
		familia = 1
	var v := familia * 2 + mano
	if _puno_n >= 2 and v == _puno_ult2:
		v = (v + 2) % CombateCC.PUNOS.size()
	_puno_ult2 = _puno_ult
	_puno_ult = v
	_puno_n += 1
	_puno_t = now
	var bajo: bool = not blanco.is_empty() and not blanco[1].en_pie() and blanco[0] < CC_PISOTON.alcance
	var a: Dictionary = CombateCC.SUELO if bajo else CombateCC.PUNOS[v]
	cc.accion = {"tipo": "puno", "clase": "manos", "bajo": bajo, "var": v, "t0": now, "dur": float(a.dur), "avance_prev": 0.0,
		"extra": _cc_extra(float(CC_PUNO.alcance)) * 0.5 if bajo else 0.0}
	var d := a.duplicate()
	d["alcance"] = CC_PUNO.alcance
	cc_golpes.append([now + float(a.dur) * float(a.golpe), "puno", d])
	impacto.preparar(cc.accion, a)
	last_melee = now
	Efectos.sonido(J, "Swing", J.global_position, 0.5, 1.1 + randf() * 0.2)
	_anunciar_ataque()


func _anunciar_ataque() -> void:
	# Comprobar la espalda antes de emitir el ruido que alerta al objetivo.
	var objetivo = impacto.blanco_de_pie()
	if objetivo is Zombi and objetivo.espalda_expuesta(J):
		cc.accion.emboscada = objetivo.get_instance_id()
		return
	Ruido.emitir(J, J.global_position, C.RUIDO.GolpeAire, Ruido.GOLPE, J)


func _emboscada(man) -> bool:
	return cc.accion != null and cc.accion.get("emboscada", 0) == man.get_instance_id() \
		and man is Zombi and man.espalda_expuesta(J)


## si hay un blanco delante un poco más lejos de lo que llega la animación, el cuerpo avanzará lo que falte
func _cc_extra(alcance: float) -> float:
	var b := cc_blanco(alcance + CC_ACERCA)
	if b.is_empty():
		return 0.0
	return clampf(float(b[0]) - alcance + 0.4, 0.0, CC_ACERCA)


## la animación de la acción en curso (Animador): avance del cuerpo y fin
func _cc_paso(dt: float) -> void:
	paso_puno = Vector3.ZERO
	var now := ahora()
	_cc_seguir_miembros(dt)
	# (sin arma, después de un puñetazo se queda un momento en guardia: los puños no bajan entre golpe y golpe)
	cc.guardia = (J.aiming or (equipado == "" and now - _puno_t < 1.3)) and cc_clase() in ["manos", "corta", "larga"] and cc_puede()
	cc.bloqueo = J.aiming and _cc_espacio and cc_puede() and now >= _cc_roto_t and cc.accion == null \
		and now - last_melee > 0.3 and (J.stamina > 0.5 or J.estamina_infinita)
	if not cc.bloqueo and not _cc_espacio:
		cc.bloqueo_t0 = -9.0
	var ac = cc.accion
	if ac != null:
		var u := ImpactoCC.fase(ac, now)
		if u >= 1.0 or not cc_puede(ac.tipo == "patada" or ac.tipo == "pisoton"):
			cc.accion = null
			cc_golpes.clear()
			if u < 1.0 or not cc_puede():
				cancelar_pedidos()
			# puñetazo pedido mientras daba el anterior: sale ya (combinación)
			if ac.tipo == "puno" and now - _puno_pedido < 0.4:
				_puno_pedido = -9.0
				last_melee = -9.0
				punetazo()
		else:
			# el cuerpo avanza lo que diga la animación (medio paso al empujar, la cadera al patear)
			var a: Dictionary = cc_anim(ac)
			var c: Dictionary = a.canales
			if c.has("avance"):
				# (más avance si el blanco está algo más lejos: el extra se reparte hasta el impacto)
				var av := CombateCC._abierta(c.avance, u) + float(ac.extra) * Rbx.smooth(u / maxf(0.05, float(a.golpe)))
				# Un cambio de apoyo no debe volver a sumar el avance anterior.
				var dv := av - float(ac.avance_prev)
				ac.avance_prev = maxf(float(ac.avance_prev), av)
				if dv > 0.0 and ac.has("rumbo_paso"):
					paso_puno = ac.rumbo_paso * (dv / maxf(dt, 1e-3))
				elif dv > 0.0:
					# (se fija la velocidad hacia delante, no se acumula: J.empuje se gasta y se apaga cada fotograma)
					var lk := Rbx.flat(Rbx.look(J.root_cf())).normalized()
					J.empuje += lk * (dv / maxf(dt, 1e-3) - J.empuje.dot(lk))
	impacto.paso(now)
	# impactos: desde un poco antes del momento del golpe hasta un poco después, en cuanto el pie / la mano toca
	for g in cc_golpes.duplicate():
		var ventana := 0.16
		if now >= float(g[0]) - 0.05:
			var sigue: bool = cc.accion != null and cc.accion.tipo == g[1]
			if not sigue:
				cc_golpes.erase(g)
			elif _cc_resolver(g[1], g[2]) or now >= float(g[0]) + ventana:
				cc_golpes.erase(g)


## blancos delante (zombis y muñecos): [distancia, nodo], el más cercano primero; nunca a través de paredes
## (2026-11-08, 8) también los que están en el suelo, vivos o MUERTOS (cadáveres: se les puede pegar y pisar, el
## ragdoll se sacude). Con uno tumbado la distancia es a la pieza suya más cercana (no al pecho: tumbado, el cuerpo
## mide ~5 studs y muchas veces se tiene delante las piernas).
func _cc_blancos(alcance: float) -> Array:
	var root := J.root_cf()
	var look := Rbx.flat(Rbx.look(root)).normalized()
	var pecho := root.origin + Vector3(0, 1.0, 0)
	var res := []
	for man in J.get_tree().get_nodes_in_group("objetivos"):
		if not is_instance_valid(man) or man.is_queued_for_deletion():
			continue
		var de_pie: bool = man.vivo() and man.en_pie()
		var punto: Vector3 = man.centro()
		if not de_pie:
			var md := INF
			for pn in ["Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]:
				var nd: Node3D = man.rig.P.get(pn)
				if nd:
					var dd := Rbx.flat(nd.global_position - root.origin).length()
					if dd < md:
						md = dd
						punto = nd.global_position
		var off: Vector3 = punto - root.origin
		var flat := Rbx.flat(off)
		if flat.length() < alcance and absf(off.y) < 5.0 and (J.moto != null or flat.length() < 1.6 or flat.normalized().dot(look) > CC_CONO):
			if not J.raycast(pecho, punto + Vector3(0, 0.6, 0) - pecho).is_empty():
				continue
			res.append([flat.length(), man])
	res.sort_custom(func(a, b): return a[0] < b[0])
	return res


## (2026-11-08, 9: "si vienen en grupo el personaje se confunde y pega al suelo") EL blanco de una acción: primero los
## que están DE PIE (son los que atacan); uno del suelo solo si no hay nadie de pie a tiro, o si se mira claramente
## hacia abajo (la cámara apunta al suelo: así se puede rematar a uno caído aunque haya otros cerca).
## [distancia, nodo] o [] si no hay nadie.
const CC_MIRA_SUELO := -0.45      # componente vertical de la mirada de la cámara a partir de la cual se busca el suelo
func cc_blanco(alcance: float) -> Array:
	var todos := _cc_blancos(alcance)
	if todos.is_empty():
		return []
	var de_pie := todos.filter(func(b): return b[1].vivo() and b[1].en_pie())
	var caidos := todos.filter(func(b): return not (b[1].vivo() and b[1].en_pie()))
	var mira_abajo := J.camara != null and Rbx.look(J.camara.global_transform).y < CC_MIRA_SUELO
	if J.duelo.anclado():
		for b in de_pie:
			if b[1] == J.duelo.objetivo:
				return b
		return []
	if mira_abajo and not caidos.is_empty():
		return caidos[0]
	if not de_pie.is_empty():
		for b in de_pie:
			if J.duelo.vulnerable(b[1], ahora()):
				return b
		return de_pie[0]
	return caidos[0]


func _cc_resolver(tipo: String, d: Dictionary) -> bool:
	if tipo == "golpe":
		# golpe con arma blanca de los nuevos (CombateCC.GOLPES): el daño, como el de siempre
		if equipado == d.arma:
			return _resolver_golpe(d.arma)
		return true
	return _cc_impacto(tipo, d)


## ---- IMPACTO CON FÍSICA (2026-11-08, 3: "que la patada y el empujón tengan física real al impactar")
## Solo hay impacto si el pie / la mano que golpea LLEGA al cuerpo del otro (a una de sus piezas). Lo que le pasa sale
## de la cantidad de movimiento: Δv = parte de la masa del jugador que va en el golpe · (velocidad del pie o la mano +
## lo que el otro venía hacia él) / masa del otro. Con eso se echa hacia atrás y retrocede (empujar: frena solo), y
## puede perder el equilibrio y caer (más cuanto más fuerte, más abajo le den y si ya iba tambaleándose); al caer, el
## ragdoll sale con ese mismo impulso desde la pieza golpeada. El jugador nota un poco el retroceso.
const CC_MASA_JUGADOR := 80.0
const CC_MASA_BLANCO := 70.0
# parte de la masa del jugador que va en el golpe (el empujón lleva el peso del cuerpo; la patada, la pierna y la
# cadera; el puñetazo, el brazo y algo de hombro) y velocidad máxima real de la mano / el pie (studs/s: empujón ~4 m/s,
# patada ~10 m/s, puñetazo ~9 m/s; la animación es más rápida que eso en el último instante)
const CC_MASA_GOLPE := {"empujon": 0.55, "empujon_arma": 0.6, "patada": 0.34, "puno": 0.1, "pisoton": 0.8}
const CC_VEL_MAX := {"empujon": 14.0, "empujon_arma": 15.0, "patada": 32.0, "puno": 28.0, "pisoton": 24.0}
# cuánto tiempo va tambaleándose hacia atrás a esa velocidad antes de recuperar los pies (distancia = Δv · esto)
const CC_TROPIEZO := {"empujon": 0.3, "empujon_arma": 0.32, "patada": 0.42, "puno": 0.22}
const CC_FRENADO := 6.0           # lo que frenan solos los zombis y los muñecos al ser empujados (1/s)
const CC_CAIDA_UMBRAL := 5.0      # studs/s de Δv por debajo de los cuales no se cae nunca
const CC_CAIDA_RANGO := 15.0      # cuánto más hace falta para la probabilidad máxima
const CC_CAIDA_MAX := 0.8
const CC_ALTURA_CAIDA := {"Head": 0.7, "UpperTorso": 0.9, "LowerTorso": 1.0, "LeftUpperLeg": 1.3, "RightUpperLeg": 1.3,
	"LeftLowerLeg": 1.4, "RightLowerLeg": 1.4}
const CC_MIEMBROS := ["RightHand", "LeftHand", "RightFoot", "LeftFoot"]
var _cc_arma_muestreada: Node3D
var _cc_arma_previa := Transform3D.IDENTITY
var _cc_miembro := {}             # pieza -> {pos, vels: [[hora, v]]}
var _cc_desequilibrio := {}       # id del blanco -> hasta cuándo va tambaleándose (un segundo empujón lo tira antes)
var cc_ultimo_impacto := {}       # (para las pruebas)


func _cc_seguir_miembros(dt: float) -> void:
	var now := ahora()
	for n in CC_MIEMBROS:
		var nd: Node3D = J.rig.P.get(n)
		if nd == null:
			continue
		var p := nd.global_position
		var m: Dictionary = _cc_miembro.get(n, {"pos": p, "vels": []})
		var v: Vector3 = (p - (m.pos as Vector3)) / maxf(dt, 1e-3)
		m.previa = m.pos
		m.pos = p
		var vs: Array = m.vels
		vs.append([now, v])
		while vs.size() > 0 and now - float(vs[0][0]) > 0.14:
			vs.pop_front()
		_cc_miembro[n] = m


## velocidad del miembro hacia delante (lo más rápido de lo que lleva recorrido en el último instante)
func _cc_vel_miembro(n: String, dir: Vector3) -> float:
	var mx := 0.0
	for e in (_cc_miembro.get(n, {}).get("vels", []) as Array):
		mx = maxf(mx, (e[1] as Vector3).dot(dir))
	return mx


## Buscar contacto a lo largo del barrido. Intersectar solo la
## caja aumentada pierde contactos en las esquinas y con pasos físicos largos.
static func _contacto_miembro(desde: Vector3, hasta: Vector3, mitad: Vector3, radio: float) -> Vector3:
	var radio2 := radio * radio
	var piel := hasta.clamp(-mitad, mitad)
	if hasta.distance_squared_to(piel) <= radio2:
		return hasta
	var tramo := hasta - desde
	if tramo.is_zero_approx():
		return Vector3.INF
	var caja := AABB(-mitad, mitad * 2.0).grow(radio)
	if not caja.has_point(desde) and caja.intersects_segment(desde, hasta) == null:
		return Vector3.INF
	# La distancia al cuadrado es convexa. El signo de su derivada indica
	# en qué mitad queda el punto más cercano.
	var izq := 0.0
	var der := 1.0
	for i in 10:
		var t := (izq + der) * 0.5
		var punto := desde + tramo * t
		var fuera := punto - punto.clamp(-mitad, mitad)
		if fuera.length_squared() <= radio2:
			return punto
		if fuera.dot(tramo) > 0.0:
			der = t
		else:
			izq = t
	return Vector3.INF


func _cc_impacto(tipo: String, d: Dictionary) -> bool:
	var look := Rbx.flat(Rbx.look(J.root_cf())).normalized()
	# qué golpea: el pie de la patada; si no, la mano (o el arma) más adelantada
	var miembros: Array = []
	if tipo == "patada" or tipo == "pisoton":
		miembros = ["LeftFoot" if str(d.get("lado", "R")) == "L" else "RightFoot"]
	elif tipo == "puno":
		miembros = ["LeftHand" if d.get("lado") == "L" else "RightHand"]
	else:
		miembros = ["RightHand", "LeftHand"]
	var origen := J.root_cf().origin
	var mejor := ""
	var mejor_d := -INF
	for n in miembros:
		var nd: Node3D = J.rig.P.get(n)
		if nd and (nd.global_position - origen).dot(look) > mejor_d:
			mejor_d = (nd.global_position - origen).dot(look)
			mejor = n
	if mejor == "":
		return false
	var punto: Vector3 = (J.rig.P[mejor] as Node3D).global_position
	if modelo_mano and tipo == "empujon" and cc_clase() in ["larga", "fuego_larga"]:
		punto = modelo_mano.global_position.lerp(punto, 0.5)
	# ¿llega al cuerpo de alguien? (la pieza más cercana al punto de contacto)
	var man = null
	var pieza := ""
	# contacto de verdad: la distancia del pie / la mano a la caja de cada pieza (radio del pie o del puño + margen)
	var dist := 0.6 if tipo == "pisoton" else (0.55 if tipo == "patada" else (0.24 if tipo == "puno" else 0.45))
	var al_suelo: bool = tipo == "pisoton" or (cc.accion != null and cc.accion.get("bajo", false))
	var anterior: Vector3 = _cc_miembro.get(mejor, {}).get("previa", punto)
	if anterior.distance_squared_to(punto) > 4.0:
		anterior = punto
	if modelo_mano and tipo == "empujon" and cc_clase() in ["larga", "fuego_larga"]:
		anterior = modelo_mano.global_position.lerp(anterior, 0.5)
	var punto_contacto := punto
	for b in _cc_blancos(float(d.get("alcance", CC_PATADA.alcance)) + 1.5):
		var o = b[1]
		if al_suelo == (o.vivo() and o.en_pie()):
			continue # Un remate solo puede tocar caídos. Un golpe alto solo toca rivales de pie.
		for pn in o.rig.P:
			# (los brazos del otro no cuentan: se le da en el cuerpo, las piernas o la cabeza)
			if pn == "HumanoidRootPart" or "Arm" in pn or "Hand" in pn:
				continue
			var nd: Node3D = o.rig.P[pn]
			var sz: Vector3 = nd.get_meta("size", Vector3.ONE)
			var inversa := nd.global_transform.affine_inverse()
			var mitad := sz * 0.5
			var lp := _contacto_miembro(inversa * anterior, inversa * punto, mitad, dist)
			if not lp.is_finite():
				continue
			var dd := lp.distance_to(lp.clamp(-mitad, mitad))
			var candidato := nd.to_global(lp)
			if dd <= dist and J.raycast(origen, candidato - origen).is_empty():
				dist = dd
				man = o
				pieza = pn
				punto_contacto = candidato
	if man == null:
		var dir_objeto := Vector3.DOWN if tipo == "pisoton" else look
		return _golpear_objeto(anterior, punto + dir_objeto * dist, dir_objeto * (4.0 if tipo == "puno" else 8.0))
	punto = punto_contacto
	# Δv por la cantidad de movimiento
	# (el pisotón va hacia abajo; lo demás, hacia delante)
	var dir_g := Vector3.DOWN if tipo == "pisoton" else look
	var v_golpe := maxf(_cc_vel_miembro(mejor, dir_g), 0.0) + maxf(Rbx.flat(J.vel_real).dot(look), 0.0) * 0.5
	var v_suya := 0.0
	var vb = man.get("velocity")
	if vb == null:
		vb = man.get("_vel")
	if vb is Vector3:
		v_suya = maxf(-(vb as Vector3).dot(look), 0.0)
	var clave := "empujon_arma" if (tipo == "empujon" and float(d.get("danio", 0.0)) > 0.0) else tipo
	v_golpe = minf(v_golpe, float(CC_VEL_MAX.get(clave, 20.0)))
	var dv := clampf(float(CC_MASA_GOLPE.get(clave, 0.3)) * CC_MASA_JUGADOR * (v_golpe + v_suya) / CC_MASA_BLANCO, 0.0, 20.0)
	var sorpresa := tipo == "puno" and _emboscada(man)
	var contra := sorpresa or (tipo != "pisoton" and J.duelo.consumir(man, ahora()))
	if contra:
		dv = clampf(dv * 1.32, 10.0, 22.0)
	var ppos: Vector3 = (man.rig.P[pieza] as Node3D).global_position
	# la sensación del golpe: parón, el miembro se detiene y rebota, la pieza se hunde, cámara (ImpactoCC)
	var dir_imp := (look * 0.35 + Vector3.DOWN).normalized() if tipo == "pisoton" else look
	impacto.golpe(tipo, man, pieza, punto, dv, dir_imp)
	Ruido.emitir(J, ppos, C.RUIDO.GolpeContundente, Ruido.GOLPE, J)
	var sonido_contacto: String = {"puno": "Punch", "patada": "Kick", "pisoton": "Stomp"}.get(tipo, "BatHit" if clave == "empujon_arma" else "Punch")
	Efectos.sonido(J, sonido_contacto, punto, clampf(0.45 + dv * 0.035, 0.5, 1.15))
	# retroceso para el jugador (empujar a alguien también te echa un poco atrás)
	J.empuje -= look * minf(dv * CC_MASA_BLANCO / CC_MASA_JUGADOR * 0.12, 2.5)
	# daño (patadas, puñetazos, empujón con el arma)
	var danio := float(d.get("danio", 0.0)) * (1.65 if contra else 1.0)
	if tipo == "pisoton" and pieza == "Head":
		danio *= float(CC_PISOTON.cabeza)
	if danio > 0.0:
		if man is Zombi and tipo in ["puno", "patada", "pisoton"]:
			var parte: Node3D = man.rig.P[pieza]
			var mitad: Vector3 = parte.get_meta("size") * 0.5
			var piel := parte.to_global(parte.to_local(punto).clamp(-mitad, mitad))
			var energia := danio * (1.85 if tipo == "pisoton" else (1.48 if tipo == "patada" else 1.0))
			var sesgo := (punto - anterior).slide(dir_imp).normalized() * 0.66
			if not man.romper_bloques(pieza, piel, dir_imp, energia, sesgo, Efectos.Patron.GOLPE):
				var salida := (-dir_imp + sesgo).normalized()
				var intensidad := clampf(energia / 18.0, 0.66, 1.35)
				Efectos.blood_at(J, piel, salida, intensidad, 1.05, 1.25 if tipo == "pisoton" else 0.91, Efectos.Patron.GOLPE)
				Efectos.chorro(parte, parte.to_local(piel), parte.global_basis.inverse() * salida,
					intensidad, 0.21 if tipo == "puno" else 0.36, 0.13)
				if not parte.has_node("BloquesRestantes"):
					Efectos.herida(parte, piel, -dir_imp, 0.30, false)
		# (al que está en el suelo, el golpe sacude su cuerpo desde la pieza: hacia abajo si es un pisotón)
		var impulso := dir_imp * dv * (4.0 if not man.en_pie() else 1.0)
		var killed: bool = man.recibir_danio(danio, pieza, impulso, true) if man is Zombi and tipo in ["puno", "patada", "pisoton"] else man.recibir_danio(danio, pieza, impulso)
		_confirmar(killed, false)
		if killed:
			cc_ultimo_impacto = {"tipo": tipo, "dv": dv, "pieza": pieza, "cae": false, "muere": true, "danio": danio, "t": ahora()}
			return true
	if not man.en_pie():
		cc_ultimo_impacto = {"tipo": tipo, "dv": dv, "pieza": pieza, "cae": false, "suelo": true, "danio": danio, "t": ahora()}
		return true
	# ¿pierde el equilibrio?
	var id: int = man.get_instance_id()
	var now := ahora()
	var cae: bool
	var p_caer := 0.0
	if man is Zombi:
		var carga := 0.22 if tipo == "puno" else (0.42 if tipo == "patada" else 0.32)
		cae = man.ceder_equilibrio(carga + dv * 0.014, contra)
		p_caer = 1.0 if cae else 0.0
	else:
		# Los objetivos de práctica conservan la caída probabilística.
		p_caer = clampf((dv - CC_CAIDA_UMBRAL) / CC_CAIDA_RANGO, 0.0, 1.0) * CC_CAIDA_MAX * float(CC_ALTURA_CAIDA.get(pieza, 1.0))
		if tipo == "patada":
			p_caer *= float(d.get("derribo", 0.3)) / 0.3
		if now < float(_cc_desequilibrio.get(id, -9.0)):
			p_caer += 0.3
		p_caer = clampf(p_caer, 0.0, 0.9)
		cae = randf() < p_caer
	if cae:
		# cae con el impulso del golpe (el ragdoll sale desde la pieza golpeada)
		man.derribar((look * dv + Vector3(0, 1.5 + dv * 0.08, 0)) / 0.3, 1.6 + dv * 0.03)
		_cc_desequilibrio.erase(id)
	else:
		# se echa hacia atrás y retrocede tambaleándose (lo que dure depende de lo fuerte que haya sido)
		var tambaleo := 0.35 + dv * 0.06
		man.empujar(look * dv * float(CC_TROPIEZO.get(clave, 0.3)) * CC_FRENADO, tambaleo)
		if not man is Zombi:
			_cc_desequilibrio[id] = now + tambaleo + 0.6
	cc_ultimo_impacto = {"tipo": tipo, "dv": dv, "pieza": pieza, "cae": cae, "p": p_caer, "v_golpe": v_golpe,
		"danio": danio, "emboscada": sorpresa, "contraataque": contra and not sorpresa, "t": now}
	return true


## lo llama Jugador.recibir_danio: ¿para el golpe? Devuelve la parte del daño que pasa (1 = no bloquea)
func cc_bloquear(cantidad: float, desde: Vector3) -> float:
	if not cc.bloqueo or desde == Vector3.ZERO:
		return 1.0
	var a_mi := Rbx.flat(desde - J.global_position)
	if a_mi.length() > 0.01 and a_mi.normalized().dot(Rbx.flat(Rbx.look(J.root_cf())).normalized()) < 0.2:
		return 1.0 # por detrás o de lado no se para
	var now := ahora()
	var atacante = _cc_atacante(desde)
	if now - float(cc.bloqueo_t0) <= CC_PARADA:
		# PARADA: a tiempo, no pasa nada y el zombi se queda vendido
		J.notify("¡Parada!")
		Efectos.sonido(J, "Block", J.global_position + Vector3(0, 1.5, 0), 0.9, 1.25)
		if atacante != null:
			atacante.empujar(-a_mi.normalized() * (5.0 if atacante is Zombi else 26.0), 1.1)
			if atacante is Zombi:
				J.duelo.abrir(J, atacante)
		cc.bloqueo_t0 = -9.0
		return 0.0
	var gasto := cantidad * CC_BLOQUEO_GASTO
	if J.stamina < gasto and not J.estamina_infinita:
		# sin fuerza para aguantarlo: la guardia se rompe
		J.stamina = 0.0
		_cc_roto_t = now + 1.2
		J.notify("Guardia rota")
		return 0.75
	if not J.estamina_infinita:
		J.stamina -= gasto
	Efectos.sonido(J, "Block", J.global_position + Vector3(0, 1.5, 0), 0.7, 0.9)
	return CC_BLOQUEO_DANIO


func _cc_atacante(desde: Vector3):
	var mejor = null
	var md := 1.5
	for man in J.get_tree().get_nodes_in_group("objetivos"):
		var dd: float = Rbx.flat((man as Node3D).global_position - desde).length()
		if dd < md:
			md = dd
			mejor = man
	return mejor


## ---------------------------------------------------------------- cada fotograma
func actualizar(dt: float) -> void:
	var now := ahora()
	if J.health > 0:
		_paso_mochila()
	else:
		cancelar_mochila()
	if _golpe_tras_frenar != "":
		if now > _golpe_caduca or not cambio_mochila.is_empty() or J.health <= 0 or J.ragdoll != null or J.moto != null:
			_golpe_tras_frenar = ""
		else:
			J._frenar_combate_hasta = now + 0.25
			if not J.L.sprinting and Rbx.flat(J.vel_real).length() <= C.PLAYER.WalkSpeed * 1.1:
				var pedido := _golpe_tras_frenar
				_golpe_tras_frenar = ""
				if pedido == "arma": melee()
				else: punetazo()
	_cc_paso(dt)
	if _siguiente_golpe != "":
		if equipado != _siguiente_golpe or not cc_puede() or interfaz.abierto() or not cambio_mochila.is_empty():
			_siguiente_golpe = ""
		elif cc.accion == null and now >= last_melee + float(cfg().Cooldown):
			melee()
	if J.health <= 0 or J.ragdoll != null or switching != null or J.vaulting != null or J.L.gettingUp:
		golpes_pendientes.clear()
	if recogiendo != null:
		_paso_recoger()
	# terminar de guardar el arma y sacar la siguiente
	if switching != null and now - float(switching.t0) >= Armas.HOLSTER_TIME:
		var nt: String = switching.next
		switching = null
		J.L.holster = null
		recargando = 0.0
		_equipar("")
		if nt != "" and J.health > 0 and arma_en_hueco(_hueco_de(nt)) == nt and not (J.stance == 2 and Armas.es_larga_blanca(nt)):
			_equipar(nt)
	if recargando > 0.0 and now >= recargando:
		_terminar_recarga()
	# Desmontar cancela el barrido lateral de la moto.
	if J.moto == null:
		golpes_pendientes.clear()
	for g in golpes_pendientes.duplicate():
		if now >= g[0] - 0.04:
			var contacto: bool = equipado == g[1] and _resolver_golpe(g[1])
			if contacto or now >= g[0] + 0.12 or equipado != g[1]:
				golpes_pendientes.erase(g)
	_cc_arma_muestreada = modelo_mano if is_instance_valid(modelo_mano) and CONTACTO_ARMA.has(equipado) else null
	if _cc_arma_muestreada != null:
		_cc_arma_previa = _cc_arma_muestreada.global_transform
	var w := cfg()
	var moving := J.move_direction.length() > 0.1
	# arma apoyada: se suelta al moverse, cambiar de postura o de arma, caer...
	if rest != null:
		if w.is_empty() or w.Kind != "Gun" or moving or J.moto != null or J.stance != rest.stance or J.vaulting != null or (J.stance == 2 and J.supine) \
				or J.L.knocked or switching != null or not J.en_suelo:
			end_rest()
		else:
			J.aiming = true
			# el apoyo sigue ahí
			if not rest.ground and now - float(rest.get("checkT", 0.0)) > 0.4:
				rest.checkT = now
				var r2 = find_rest()
				if r2 != null:
					rest.top = r2.top
					rest.point = r2.point
					rest.gap += (r2.gap - rest.gap) * 0.5
				elif now - float(rest.t0) > 0.5:
					end_rest()
	# (la cámara baja con el cuerpo: el Animador lo agacha lo justo para que el arma quede encima del apoyo)
	# (también apuntando junto a una barrera: el cuerpo se incorpora para pasar el arma por encima)
	var baja_c: float = anim.rest_baja if anim != null else 0.0
	J.rest_lower_cur += (baja_c - J.rest_lower_cur) * minf(1.0, dt * 6.0)
	# ¿hay dónde apoyar el arma? (solo al apuntar con un arma de fuego, para el aviso)
	if rest == null and J.aiming and now - rest_scan_t > 0.2:
		rest_scan_t = now
		rest_avail = find_rest() if not moving else null
		apoyo_delante = buscar_apoyo_horizontal() if not moving else null
	elif not J.aiming:
		rest_avail = null
		apoyo_delante = null
	J.L.rested = rest != null
	J.L.restGap = rest.gap if (rest != null and not rest.ground) else null

	# disparo automático
	if J.firing and not w.is_empty() and w.Kind == "Gun" and w.Auto:
		shoot()
	# disparo pendiente: el arma se está alineando con la mira (si tarda demasiado, se cancela)
	if pending_shot != null:
		if now - float(pending_shot) > (0.75 if J.moto != null else 0.35) or w.is_empty() or w.Kind != "Gun":
			pending_shot = null
		elif not (J.firing and w.Auto):
			shoot()
	aim_blocked = false
	if not w.is_empty() and w.Kind == "Gun" and (J.aiming or J.firing or pending_shot != null):
		var ac := aim_check()
		aim_blocked = not ac[0] and ac[1] != "cambio" # (pasar el arma de mano es un instante: sin mira roja)
		aim_block_reason = ac[1]
	spread_bloom = maxf(0.0, spread_bloom - dt * (2.0 if J.firing else 7.0))
	_actualizar_avisos_recogida()
	_actualizar_hud()


## ---------------------------------------------------------------- HUD de armas
const VisualHUD := preload("res://scripts/ui/hud_visual.gd")
const MIRA_TELE_SHADER := """
shader_type canvas_item;
void fragment() {
	vec2 px = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - 0.5) * px / px.y; // coordenadas con el alto = 1
	float r = length(p);
	float borde = smoothstep(0.43, 0.445, r);
	vec4 c = vec4(0.0, 0.0, 0.0, borde);
	// retícula: líneas finas, gruesas lejos del centro, y puntos cada 0.04
	float fino = 0.0012;
	float grueso = 0.004;
	float lx = abs(p.y) < (abs(p.x) > 0.12 ? grueso : fino) ? 1.0 : 0.0;
	float ly = abs(p.x) < (abs(p.y) > 0.12 ? grueso : fino) ? 1.0 : 0.0;
	float puntos = 0.0;
	if (abs(p.y) < 0.004 && abs(fract(p.x / 0.04 + 0.5) - 0.5) < 0.08 && abs(p.x) > 0.01 && abs(p.x) < 0.12) puntos = 1.0;
	if (abs(p.x) < 0.004 && abs(fract(p.y / 0.04 + 0.5) - 0.5) < 0.08 && abs(p.y) > 0.01 && abs(p.y) < 0.12) puntos = 1.0;
	float ret = max(max(lx, ly), puntos) * (1.0 - borde);
	// viñeta suave dentro del círculo
	float vig = smoothstep(0.28, 0.43, r) * 0.45;
	c = mix(vec4(0.0, 0.0, 0.0, vig), vec4(0.0, 0.0, 0.0, 1.0), max(borde, ret));
	COLOR = c;
}
"""


## círculo rojo del HUD: pegado a una estructura (pared, esquina, muro) el cañón no da donde marca la
## mira: marca el punto donde daría la bala. Solo si lo que tapa el cañón está a menos de CIRCULO_CERCA
const CIRCULO_CERCA := 3.0   # studs
const CIRCULO_PX := 12.0     # tamaño del círculo
const CIRCULO_MIN_PX := 28.0 # solo si en pantalla se separa al menos esto de la mira
func _actualizar_circulo(gun: bool) -> void:
	var circ: Panel = _hud.impacto
	circ.visible = false
	if not gun or modelo_mano == null or not modelo_mano.has_node("Muzzle") or not modelo_mano.visible:
		return
	if recargando > 0.0 or switching != null or ahora() < draw_until or J.colgado != null or rest != null or J.mira_tele:
		return
	var sb := salida_bala()
	var imp: Dictionary = sb[2]
	if imp.is_empty():
		# solo pegado a una estructura: lo que tapa el cañón tiene que estar muy cerca
		imp = _rayo_bala(sb[0], sb[1], CIRCULO_CERCA)
	if imp.is_empty():
		return
	# un muñeco o un zombi no es una estructura
	var col: Object = imp.get("collider")
	if col != null and col.has_meta("objetivo"):
		return
	var p: Vector3 = imp.position
	if J.camara.is_position_behind(p):
		return
	# solo si en pantalla no coincide con la mira (al centro)
	var sp := J.camara.unproject_position(p)
	var centro := J.camara.get_viewport().get_visible_rect().size * 0.5
	if sp.distance_to(centro) < CIRCULO_MIN_PX:
		return
	circ.visible = true
	circ.position = sp - circ.size * 0.5


## la interfaz nunca recibe el ratón (no debe bloquear la cámara ni los clics)
static func _ignorar_raton(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignorar_raton(c)


class MarcaRival extends Control:
	func _draw() -> void:
		draw_arc(Vector2.ZERO, 6.0, 0, TAU, 24, Color(0, 0, 0, 0.68), 3.8, true)
		draw_arc(Vector2.ZERO, 6.0, 0, TAU, 24, Color("ffe9bb"), 1.8, true)


func _crear_hud() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	var mira := preload("res://scripts/ui/reticula.gd").new()
	mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mira.anchor_left = 0.5
	mira.anchor_top = 0.5
	mira.anchor_right = 0.5
	mira.anchor_bottom = 0.5
	capa.add_child(mira)
	_hud.mira = mira
	var marca := MarcaRival.new()
	marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marca.hide()
	capa.add_child(marca)
	_hud.marca = marca
	_hud.hit = []
	for i in 4:
		var h := ColorRect.new()
		h.size = Vector2(9, 2)
		h.pivot_offset = Vector2(4.5, 1)
		h.rotation = deg_to_rad(45 + 90 * i)
		var ang := deg_to_rad(45 + 90 * i)
		h.position = Vector2(cos(ang), sin(ang)) * 11 - Vector2(4.5, 1)
		mira.add_child(h)
		_hud.hit.append(h)
	var bx := Label.new()
	bx.text = "✕"
	bx.add_theme_font_size_override("font_size", 26)
	bx.add_theme_color_override("font_color", Color8(230, 60, 50))
	bx.position = Vector2(-9, -19)
	mira.add_child(bx)
	_hud.bloqueo = bx
	# círculo rojo: dónde va a dar de verdad la bala cuando no es donde marca la mira (pared, esquina)
	var circ := Panel.new()
	var sbx := StyleBoxFlat.new()
	sbx.bg_color = Color(0, 0, 0, 0)
	sbx.border_color = Color8(235, 50, 40)
	sbx.set_border_width_all(2)
	sbx.set_corner_radius_all(int(CIRCULO_PX * 0.5))
	circ.add_theme_stylebox_override("panel", sbx)
	circ.size = Vector2(CIRCULO_PX, CIRCULO_PX)
	circ.visible = false
	capa.add_child(circ)
	_hud.impacto = circ
	# mira telescópica: círculo negro alrededor, retícula con puntos (shader, sin texturas)
	var tele := ColorRect.new()
	tele.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MIRA_TELE_SHADER
	sm.shader = sh
	tele.material = sm
	tele.visible = false
	capa.add_child(tele)
	capa.move_child(tele, 0)
	_hud.tele = tele
	# Ficha ligera del arma activa, con un solo renglón para la munición.
	var panel := VBoxContainer.new()
	capa.add_child(panel)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -226
	panel.offset_right = -20
	panel.offset_top = -116
	panel.offset_bottom = -20
	panel.alignment = BoxContainer.ALIGNMENT_END
	panel.add_theme_constant_override("separation", 0)
	VisualHUD.compactar(panel, Vector2.ONE)
	var nom := VisualHUD.texto(18, VisualHUD.TINTA, true)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Jugador._contorno(nom, 4)
	panel.add_child(nom)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_END
	fila.add_theme_constant_override("separation", 7)
	panel.add_child(fila)
	var mag := VisualHUD.texto(43, VisualHUD.TINTA, true)
	Jugador._contorno(mag, 5)
	fila.add_child(mag)
	var res := VisualHUD.texto(24, VisualHUD.SUAVE, true)
	res.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Jugador._contorno(res, 5)
	fila.add_child(res)
	var rec := VisualHUD.texto(13, VisualHUD.OCRE, true)
	rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Jugador._contorno(rec, 4)
	panel.add_child(rec)
	_hud.panel = panel
	_hud.nombre = nom
	_hud.municion = fila
	_hud.mag = mag
	_hud.res = res
	_hud.rec = rec
	# aviso de apoyar el arma
	var rh := Label.new()
	rh.anchor_left = 0.5
	rh.anchor_right = 0.5
	rh.anchor_top = 0.5
	rh.offset_left = -200
	rh.offset_right = 200
	rh.offset_top = 40
	rh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rh.add_theme_font_size_override("font_size", 15)
	Jugador._contorno(rh, 5)
	capa.add_child(rh)
	_hud.rest = rh
	_ignorar_raton(capa)


func _actualizar_hud() -> void:
	var w := cfg()
	var vivo := J.health > 0
	var gun: bool = not w.is_empty() and w.Kind == "Gun"
	var panel: VBoxContainer = _hud.panel
	panel.visible = vivo and not w.is_empty() and not J.mostrando_controles()
	_hud.municion.visible = gun
	if not gun:
		_hud.rec.hide()
	var altura := 89 if gun else 26
	if panel.visible and gun and (recargando > 0.0 or int(datos_equipado().mag) == 0):
		altura += 18
	panel.offset_top = -20 - altura
	if panel.visible:
		_hud.nombre.text = String(w.Tip).to_upper()
	if panel.visible and gun:
		var d := datos_equipado()
		var baja: bool = d.mag <= int(floor(w.Mag * 0.25))
		var tono := VisualHUD.ALERTA if baja else VisualHUD.TINTA
		_hud.mag.text = "%02d" % int(d.mag)
		if _hud.mag.get_theme_color("font_color") != tono:
			_hud.mag.add_theme_color_override("font_color", tono)
		_hud.res.text = "/ ∞" if balas_infinitas else "/ %d" % int(d.reserve)
		_hud.rec.text = "RECARGANDO…" if recargando > 0.0 else ("CARGADOR VACÍO" if int(d.mag) == 0 else "")
		_hud.rec.visible = not _hud.rec.text.is_empty()
	# mira
	_hud.marca.visible = vivo and J.duelo.anclado() and not gun and not interfaz.abierto()
	if _hud.marca.visible:
		var punto: Vector3 = J.duelo.objetivo.centro()
		_hud.marca.visible = J.camara.is_position_in_frustum(punto)
		if _hud.marca.visible:
			_hud.marca.position = J.camara.unproject_position(punto)
	_hud.mira.visible = vivo and not _hud.marca.visible
	var gap := 0.0
	if gun:
		var rmul := 1.0
		if rest != null:
			rmul = C.REST.ProneSpread if rest.ground else C.REST.Spread
		gap = 6.0 + ((w.AimSpread if J.aiming else w.HipSpread) + spread_bloom) * 3.2 * rmul
	# arma apoyada: la mira se hace más pequeña (rayitas más cortas y más juntas), poco a poco
	mira_esc = lerpf(mira_esc, 0.55 if (gun and rest != null) else 1.0, 1.0 - exp(-8.0 * get_process_delta_time()))
	gap *= lerpf(1.0, 0.6, (1.0 - mira_esc) / 0.45)
	_hud.mira.actualizar(equipado, gap, mira_esc, gun and aim_blocked)
	_hud.bloqueo.visible = gun and aim_blocked
	var tele_on: bool = J.mira_tele and J.cam_fov < 30.0
	(_hud.tele as ColorRect).visible = tele_on
	if tele_on:
		_hud.mira.visible = false
	_actualizar_circulo(gun and vivo)
	var ht := clampf(1.0 - (ahora() - hit_t) / 0.25, 0, 1)
	for h in _hud.hit:
		(h as ColorRect).color = Color(hit_color, ht)
	# apoyar el arma
	if gun and vivo and rest != null:
		_hud.rest.text = "ARMA APOYADA · [X] soltar"
		_hud.rest.add_theme_color_override("font_color", Color8(150, 230, 140))
	elif gun and vivo and rest_avail != null:
		_hud.rest.text = "[X] apoyar el arma"
		_hud.rest.add_theme_color_override("font_color", Color8(235, 235, 235))
	else:
		_hud.rest.text = ""
