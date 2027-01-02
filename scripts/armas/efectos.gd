class_name Efectos
## Efectos de combate (port de las funciones de ZClient: burst, splat, bloodAt, tracer, muzzleFlash), fogonazo con
## humo, casquillos y sonidos: grabaciones CC0 en `res://sonidos/` (ver `sonido`) o, si falta el archivo, sintetizados.

static var _decals := 0
static var _manchas: Array[MeshInstance3D] = []
const CAPA_CASQUILLOS := ObjetoDinamico.RESTOS
const Patron := ParticulasLiquidas.Patron
const Pelicula := preload("res://scripts/fisica/pelicula_sangre.gd")
const SANGRE_HUMEDA := preload("res://scripts/armas/sangre_humeda.gdshader")
const PERFORACION := preload("res://scripts/armas/perforacion.gdshader")
const FRAGMENTOS := preload("res://modelos/efectos/fragmentos.glb")
const AudioSuperficies := preload("res://scripts/armas/audio_superficies.gd")
static var _sonidos := {}
static var _mat_cache := {}
static var _vigilando := false


## las cachés estáticas (materiales, texturas, sonidos) se vacían al cerrar el juego; si no, Godot avisa de
## "resources still in use at exit"
static func _vigilar() -> void:
	if _vigilando:
		return
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null or arbol.root == null:
		return
	_vigilando = true
	arbol.root.tree_exiting.connect(limpiar)


static func limpiar() -> void:
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol:
		for n in arbol.get_nodes_in_group("efectos_audio"):
			n.stop()
			n.stream = null
	_sonidos.clear()
	_mat_cache.clear()
	_variantes.clear()
	_ultima.clear()
	_bolsas.clear()
	_tex_destello = null
	_tex_humo = null
	_casquillos.clear()
	_manchas.clear()
	_vigilando = false


static func _raiz(nodo: Node) -> Node:
	var arbol := nodo.get_tree()
	var fx := arbol.root.get_node_or_null("FX_Combate")
	if fx == null:
		fx = Node3D.new()
		fx.name = "FX_Combate"
		arbol.root.add_child(fx)
	return fx


static func _mat_unshaded(c: Color, emit := false) -> StandardMaterial3D:
	var k := c.to_html() + str(emit)
	if _mat_cache.has(k):
		return _mat_cache[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit:
		m.emission_enabled = true
		m.emission = c
	_vigilar()
	_mat_cache[k] = m
	return m


static func _borrar_en(nodo: Node, t: float) -> void:
	# (referencia débil: si el nodo ya se borró antes, p. ej. el casquillo nº 31, la lambda no avisa de un error)
	var ref: WeakRef = weakref(nodo)
	nodo.get_tree().create_timer(t).timeout.connect(func():
		var n = ref.get_ref()
		if n != null:
			(n as Node).queue_free())


## chispas / salpicaduras: count partículas en un cono alrededor de la normal
static func burst(ctx: Node, pos: Vector3, normal: Vector3, color: Color, count: int, speed: float, size: float, life: float, gravity: float, agua := false) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(1, count)
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = normal.normalized() if normal.length() > 0.01 else Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.damping_min = 3.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var curva := Curve.new()
	curva.add_point(Vector2(0, 1))
	curva.add_point(Vector2(1, 0.3))
	p.scale_amount_curve = curva
	# gotitas / esquirlas pequeñas (esferas de pocos polígonos)
	var q := SphereMesh.new()
	q.radius = size * 0.22
	q.height = size * 0.44
	q.radial_segments = 6
	q.rings = 3
	if agua:
		if not _mat_cache.has("gotas_agua"):
			_vigilar()
			var material_agua := StandardMaterial3D.new()
			material_agua.albedo_color = Color(0.57, 0.76, 0.74, 0.58)
			material_agua.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material_agua.roughness = 0.14
			_mat_cache["gotas_agua"] = material_agua
		q.material = _mat_cache["gotas_agua"]
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		q.material = _mat_unshaded(color)
	p.mesh = q
	_raiz(ctx).add_child(p)
	p.global_position = pos
	p.emitting = true
	_borrar_en(p, life + 0.5)


## mancha plana sobre una superficie (agujero de bala, charco de sangre)
static func splat(ctx: Node, pos: Vector3, normal: Vector3, color: Color, size: float, life: float, superficie: Node3D = null, sangre := false, velocidad := Vector3.ZERO) -> void:
	var padre: Node = superficie if superficie != null else _raiz(ctx)
	if sangre:
		for i in range(_manchas.size() - 1, -1, -1):
			var marca := _manchas[i]
			if marca.get_parent() != padre or marca.global_position.distance_squared_to(pos) > 1.45:
				continue
			var tam: float = marca.get_meta("tamano")
			var delta := pos - marca.global_position
			if absf(delta.dot(normal)) < 0.024 and delta.length_squared() < (tam + size) * (tam + size) * 0.0841 and marca.global_basis.y.normalized().dot(normal) >= 0.94:
				# Sumar área a la mancha en vez de dibujar dos superficies coplanares.
				var nuevo := minf(2.05, sqrt(tam * tam + size * size))
				if nuevo <= tam + 0.02:
					return
				marca.set_meta("tamano", nuevo)
				_animar_mancha(marca, Vector3(nuevo, 1.0, nuevo * float(marca.get_meta("oval"))), life)
				return
		if _manchas.size() >= 84:
			var antigua: MeshInstance3D = _manchas.pop_front()
			antigua.queue_free()
	elif _decals - _manchas.size() >= 44:
		return
	_decals += 1
	var mi := MeshInstance3D.new()
	# mancha redonda (disco muy fino) pegada a la superficie. Material OPACO y compartido por color (antes era uno
	# transparente por mancha: hasta 70 materiales distintos que dibujar); al final se encoge en vez de desvanecerse
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if sangre:
		mi.material_override = _material_sangre()
		mi.mesh = _mat_cache["plano_sangre"]
	else:
		var q := CylinderMesh.new()
		q.top_radius = size * 0.5
		q.bottom_radius = size * 0.5
		q.height = 0.004
		q.radial_segments = 12
		q.rings = 1
		mi.mesh = q
		var k := "splat" + color.to_html()
		if not _mat_cache.has(k):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(color.r, color.g, color.b, 1.0)
			mat.roughness = 0.6
			_vigilar()
			_mat_cache[k] = mat
		mi.material_override = _mat_cache[k]
	padre.add_child(mi)
	var n := normal.normalized()
	var ref := Vector3.FORWARD if absf(n.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(n).normalized()
	var z := x.cross(n).normalized()
	var b := Basis(x, n, z).rotated(n, randf() * TAU)
	var oval := randf_range(0.72, 1.18)
	if sangre:
		var rasante := velocidad.slide(n)
		if rasante.length_squared() > 0.5:
			var eje := rasante.normalized()
			b = Basis(n.cross(eje), n, eje)
			oval = lerpf(1.04, 2.25, smoothstep(0.05, 0.98, rasante.length() / velocidad.length()))
		mi.set_instance_shader_parameter("forma", randf())
	var ancho := size if sangre else 1.0
	mi.global_transform = Transform3D(b * Basis.from_scale(Vector3(ancho, 1.0, ancho * oval)), pos + n * (0.004 if sangre else 0.009))
	mi.tree_exiting.connect(func():
		_decals -= 1
		_manchas.erase(mi))
	var final := mi.scale
	if sangre:
		if padre is RigidBody3D:
			padre.set_meta("manchas_lavables", true)
			mi.set_meta("sangre_lavable", true)
		_manchas.append(mi)
		mi.set_meta("tamano", size)
		mi.set_meta("oval", final.z / final.x)
		mi.scale = final * Vector3(0.44, 1.0, 0.44)
	_animar_mancha(mi, final, life)


static func _material_sangre() -> ShaderMaterial:
	_vigilar()
	if not _mat_cache.has("sangre_humeda"):
		var malla := PlaneMesh.new()
		malla.size = Vector2.ONE
		_mat_cache["plano_sangre"] = malla
		var material := ShaderMaterial.new()
		material.shader = SANGRE_HUMEDA
		_mat_cache["sangre_humeda"] = material
	return _mat_cache["sangre_humeda"]


static func _animar_mancha(marca: MeshInstance3D, final: Vector3, vida: float) -> void:
	if marca.has_meta("tween_mancha"):
		(marca.get_meta("tween_mancha") as Tween).kill()
	var tw := marca.create_tween()
	marca.set_meta("tween_mancha", tw)
	tw.tween_property(marca, "scale", final, 0.19).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if marca.has_meta("tamano"):
		marca.set_instance_shader_parameter("secado", 0.0)
		tw.tween_method(func(t: float): marca.set_instance_shader_parameter("secado", t), 0.0, 1.0, vida * 0.75)
		tw.tween_interval(vida * 0.25)
	else:
		tw.tween_interval(vida)
	tw.tween_property(marca, "scale", final * Vector3(0.01, 1.0, 0.01), 1.5)
	tw.tween_callback(marca.queue_free)


## La cara sale del volumen de la pieza, no de la caja general del zombi.
static func perforar(parte: Node3D, punto: Vector3, direccion: Vector3, fuerza: float, zona: String) -> void:
	var mitad: Vector3 = parte.get_meta("size") * 0.5
	var local := parte.to_local(punto).clamp(-mitad, mitad)
	var distancias := mitad - local.abs()
	var eje := distancias.min_axis_index()
	var normal := Vector3.ZERO
	normal[eje] = -1.0 if local[eje] < 0.0 else 1.0
	local[eje] = normal[eje] * mitad[eje]
	local = _superficie_visible(parte, local, normal) + normal * 0.012
	var marca := MeshInstance3D.new()
	marca.name = "Perforacion"
	marca.transform = Transform3D(Basis.looking_at(-normal,
		Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP), local)
	marca.rotate_object_local(Vector3.FORWARD, randf_range(-0.55, 0.55))
	var ancho := lerpf(0.26, 0.59, clampf(fuerza / 1.7, 0.0, 1.0))
	marca.scale = Vector3(ancho, ancho * randf_range(0.81, 1.19), 1.0)
	marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vigilar()
	if not _mat_cache.has("perforacion"):
		var malla := QuadMesh.new()
		malla.size = Vector2.ONE
		var mat := ShaderMaterial.new()
		mat.shader = PERFORACION
		malla.material = mat
		_mat_cache["perforacion"] = malla
	marca.mesh = _mat_cache["perforacion"]
	_agregar_herida(parte, marca)
	marca.set_instance_shader_parameter("semilla", randf() * TAU)
	var afuera := (parte.global_basis * normal).normalized()
	var salida := (afuera - direccion * 0.18).normalized()
	var perfil := Vector3(0.90, 0.39, 0.10)
	if zona == "Head":
		perfil = Vector3(1.12, 0.26, 0.065)
	elif "Torso" in zona:
		perfil = Vector3(0.95, 0.62, 0.13)
	elif "Hand" in zona or "Foot" in zona:
		perfil = Vector3(0.63, 0.24, 0.11)
	blood_at(parte, marca.global_position, salida, fuerza * perfil.x, 0.89, 0.58, Patron.BALA)
	chorro(parte, local, normal, fuerza * perfil.x, perfil.y, perfil.z)


## Ajustar el impacto a la ropa del GLB, que sobresale de la caja de combate.
static func _superficie_visible(parte: Node3D, punto: Vector3, normal: Vector3) -> Vector3:
	var mejor := -INF
	var contacto := punto
	var inicio := punto + normal * 0.28
	var fin := punto - normal * 0.20
	for hijo in parte.get_children():
		var visual := hijo as MeshInstance3D
		if visual == null or visual.mesh == null or not visual.visible:
			continue
		var inversa := visual.transform.affine_inverse()
		var a := inversa * inicio
		var b := inversa * fin
		if visual.mesh.get_aabb().intersects_segment(a, b) == null:
			continue
		if not visual.mesh.has_meta("caras_impacto"):
			visual.mesh.set_meta("caras_impacto", visual.mesh.get_faces())
		var caras: PackedVector3Array = visual.mesh.get_meta("caras_impacto")
		for i in range(0, caras.size(), 3):
			var hit = Geometry3D.segment_intersects_triangle(a, b, caras[i], caras[i + 1], caras[i + 2])
			if hit == null:
				continue
			var muestra: Vector3 = visual.transform * hit
			var profundidad := normal.dot(muestra - punto)
			if profundidad > mejor:
				mejor = profundidad
				contacto = muestra
	return contacto


static func _agregar_herida(parte: Node3D, marca: Node3D) -> void:
	var marcas := parte.get_node_or_null("Heridas")
	if marcas == null:
		marcas = Node3D.new()
		marcas.name = "Heridas"
		parte.add_child(marcas)
	if marcas.get_child_count() >= 5:
		for antigua in marcas.get_children():
			if antigua.has_meta("seccion_abierta"):
				continue
			marcas.remove_child(antigua)
			antigua.queue_free()
			break
	marcas.add_child(marca, true)


class ChorroSangre extends Node3D:
	var direccion := Vector3.UP
	var fuerza := 1.0
	var vida := 0.5
	var intervalo := 0.1
	var siguiente := 0.0
	var fase := 0.0

	var origen_pulso := 0.0
	var torsion := 0.0
	var apertura := 0.0
	var presion := 1.0
	var deposito: Node
	var restantes := 0
	var anterior := Vector3.ZERO
	var arrastre := Vector3.ZERO
	var azar := RandomNumberGenerator.new()

	func iniciar(normal: Vector3, intensidad: float, duracion: float, periodo: float) -> void:
		# Las heridas del mismo rig comparten la reserva aunque estén en miembros distintos.
		deposito = get_parent()
		while deposito != null and not deposito.get_parent() is RigPersonaje:
			deposito = deposito.get_parent()
		direccion = normal.normalized() if not normal.is_zero_approx() else Vector3.UP
		restantes = 0
		if deposito != null and deposito.get_parent().get_parent() is Zombi and duracion > 0.3:
			restantes = azar.randi_range(3, 6) if duracion >= 0.6 else azar.randi_range(1, 3)
		fuerza = intensidad
		vida = duracion * azar.randf_range(1.14, 1.56)
		intervalo = maxf(0.035, periodo * azar.randf_range(0.84, 1.16))
		fase = 0.0
		siguiente = 0.0
		origen_pulso = azar.randf_range(-0.8, 0.8)
		torsion = azar.randf_range(0.0, TAU)
		apertura = azar.randf_range(0.11, 0.48)
		presion = azar.randf_range(0.91, 1.32)
		anterior = global_position
		arrastre = Vector3.ZERO

	func _physics_process(dt: float) -> void:
		vida -= dt
		if vida <= 0.0:
			# El goteo residual sigue a la pieza incluso cuando el ragdoll ya se ha asentado.
			if restantes > 0 and is_instance_valid(deposito):
				siguiente -= dt
				if siguiente <= 0.0:
					var reserva := float(deposito.get_meta("reserva_sangre", 1.0))
					if reserva > 0.005:
						var agua := get_tree().get_first_node_in_group("volumen_agua")
						var diametro := azar.randf_range(0.108, 0.17) * sqrt(reserva)
						var pos := global_position + global_basis * direccion * 0.045
						Efectos._crear_gota(self, pos, Vector3.DOWN * 0.6 + arrastre.limit_length(1.6) * 0.24, diametro, agua, true)
						deposito.set_meta("reserva_sangre", maxf(0.0, reserva - pow(diametro, 3)))
					restantes -= 1
					siguiente = azar.randf_range(0.16, 0.43)
				return
			queue_free()
			return
		# La herida hereda parte de la velocidad de la pieza al caer.
		var movimiento := (global_position - anterior) / maxf(dt, 0.001)
		arrastre = arrastre.lerp(movimiento.limit_length(14.0), 1.0 - exp(-18.0 * dt))
		anterior = global_position
		siguiente -= dt
		fase += dt
		if siguiente > 0.0:
			return
		var carga := smoothstep(36.0, 88.0, GotaSangre.activas)
		siguiente = maxf(0.0, siguiente + lerpf(0.024, 0.098, carga) * azar.randf_range(0.83, 1.17))
		var onda := origen_pulso + fase * TAU / intervalo
		var pulso := 0.55 + 0.63 * pow(0.5 + 0.5 * cos(onda + 0.4 * sin(onda * 0.63)), 2.0)
		var caudal := fuerza * presion * exp(-fase * 0.62) * pulso * lerpf(0.23, 1.0, smoothstep(0.0, 0.29, vida))
		if is_instance_valid(deposito):
			var reserva := float(deposito.get_meta("reserva_sangre", 1.0))
			caudal *= sqrt(reserva)
			deposito.set_meta("reserva_sangre", maxf(0.0, reserva - caudal * siguiente * 0.20))
			if reserva <= 0.001:
				queue_free()
				return
		var eje := direccion.cross(Vector3.UP if absf(direccion.y) < 0.95 else Vector3.RIGHT).normalized()
		var giro := torsion + fase * 6.3 + 0.43 * sin(onda * 0.61)
		var lateral := eje.rotated(direccion, giro) * apertura * (0.68 + 0.32 * sin(onda))
		var dir := (global_basis * (direccion + lateral)).normalized()
		var pos := global_position + dir * 0.08
		var agua := get_tree().get_first_node_in_group("volumen_agua")
		if agua != null and bool(agua.call("contiene", pos)):
			agua.call("disolver_sangre", pos, caudal * 0.065)
			return
		if GotaSangre.activas >= GotaSangre.MAXIMAS:
			return
		var velocidad := dir * minf(25.0, 1.7 + caudal * 8.6) + arrastre * 0.48
		Efectos._crear_gota(self, pos, velocidad, clampf(caudal * 0.15, 0.052, 0.22), agua, true, true)
		if caudal > 0.62 and carga < 0.55 and azar.randf() < 0.54:
			var rama := velocidad * 0.68 - global_basis * lateral * 13.0
			Efectos._crear_gota(self, pos, rama, clampf(caudal * 0.078, 0.04, 0.12), agua, true, true)


## Reutilizar el emisor, pero comenzar un pulso nuevo en cada contacto.
static func chorro(parte: Node3D, punto: Vector3, normal: Vector3, fuerza: float, vida: float, intervalo: float) -> void:
	var nodo := parte.get_node_or_null("ChorroSangre") as ChorroSangre
	if nodo != null and nodo.is_queued_for_deletion():
		parte.remove_child(nodo)
		nodo = null
	if nodo == null:
		nodo = ChorroSangre.new()
		nodo.name = "ChorroSangre"
		parte.add_child(nodo)
	nodo.position = punto
	nodo.iniciar(normal, fuerza, vida, intervalo)


static func fragmentar(ctx: Node3D, punto: Vector3, direccion: Vector3, ancho: float) -> void:
	var arbol := ctx.get_tree()
	var padre: Node = arbol.current_scene if arbol.current_scene != null else ctx
	if not _mat_cache.has("fragmentos"):
		_vigilar()
		var fuente := FRAGMENTOS.instantiate()
		var mallas: Array[Mesh] = []
		for nodo in fuente.find_children("*", "MeshInstance3D", true, false):
			mallas.append(nodo.mesh)
		fuente.free()
		_mat_cache["fragmentos"] = mallas
	var mallas: Array = _mat_cache["fragmentos"]
	if mallas.is_empty():
		return
	var activos := arbol.get_node_count_in_group("fragmentos_gore")
	for i in mini(4, 42 - activos):
		var pieza := RigidBody3D.new()
		pieza.add_to_group("fragmentos_gore")
		pieza.collision_layer = ObjetoDinamico.RESTOS
		pieza.collision_mask = 1 | ObjetoDinamico.CAPA
		pieza.continuous_cd = true
		pieza.mass = 0.06
		var tam := clampf(ancho * randf_range(0.19, 0.42), 0.09, 0.42)
		pieza.set_meta("radio_agua", tam * 0.5)
		pieza.set_meta("flotabilidad", 0.94)
		var visual := MeshInstance3D.new()
		visual.mesh = mallas.pick_random()
		visual.scale = Vector3.ONE * tam
		pieza.add_child(visual)
		var col := CollisionShape3D.new()
		var caja := BoxShape3D.new()
		caja.size = Vector3.ONE * tam * 0.83
		col.shape = caja
		pieza.add_child(col)
		padre.add_child(pieza)
		pieza.global_position = punto + direccion * randf_range(0.08, 0.19)
		pieza.linear_velocity = direccion * randf_range(2.2, 5.2) + Vector3(randf_range(-2, 2), randf_range(1, 4), randf_range(-2, 2))
		pieza.angular_velocity = Vector3(randf(), randf(), randf()) * 11.0
		pieza.reset_physics_interpolation()
		_borrar_en(pieza, 9.0)


## Marca adherida a la pieza animada. El mismo nodo acompaña al cuerpo al pasar a ragdoll.
static func herida(parte: Node3D, punto: Vector3, normal: Vector3, tamano: float, corte: bool, seccion := false) -> void:
	var mitad: Vector3 = parte.get_meta("size", Vector3.ONE) * 0.5
	var local := parte.to_local(punto)
	var n := (parte.global_basis.inverse() * normal).normalized()
	var eje := n.abs().max_axis_index()
	local = local.clamp(-mitad, mitad)
	local[eje] = mitad[eje] * (1.0 if n[eje] >= 0.0 else -1.0)
	n = Vector3.ZERO
	n[eje] = signf(local[eje])
	var superficie := Node3D.new()
	superficie.name = "Seccion" if seccion else "Marca"
	if seccion:
		superficie.set_meta("seccion_abierta", true)
	_agregar_herida(parte, superficie)
	superficie.position = local
	superficie.basis = Basis.looking_at(-n, Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP)
	if not seccion:
		superficie.basis = superficie.basis.rotated(n, randf() * TAU)
	if seccion:
		var nombre := str(parte.name)
		var perfil := "cuello" if nombre == "Head" or (nombre == "UpperTorso" and eje == 1 and n.y > 0) else "miembro"
		if perfil == "miembro" and "Torso" in nombre and eje == 1:
			perfil = "tronco"
		var cap := MeshInstance3D.new()
		cap.mesh = _malla_seccion(perfil)
		cap.scale = Vector3.ONE * tamano
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		superficie.add_child(cap)
		return
	for i in 3:
		var capa := MeshInstance3D.new()
		var malla := BoxMesh.new()
		var k := 1.0 - i * 0.24
		malla.size = Vector3(tamano * k, tamano * k * (0.20 if corte else 0.88), 0.008)
		capa.mesh = malla
		capa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		capa.material_override = _mat_unshaded([Color8(92, 25, 24), Color8(53, 8, 9), Color8(27, 5, 7)][i])
		superficie.add_child(capa)
		capa.position.z = 0.01 + i * 0.006


static func _malla_seccion(perfil: String) -> ArrayMesh:
	var clave := "seccion_" + perfil
	if _mat_cache.has(clave):
		return _mat_cache[clave]
	_vigilar()
	var cajas := [
		[Vector3(0, 0, 0.006), Vector3(0.96, 0.95, 0.024), Color("65303a")],
		[Vector3(0, 0, 0.022), Vector3(0.87, 0.83, 0.044), Color("b28668")],
		[Vector3(0, 0, 0.040), Vector3(0.75, 0.71, 0.07), Color("701e30")],
		[Vector3(-0.25, 0.17, 0.065), Vector3(0.18, 0.26, 0.07), Color("90434d")],
		[Vector3(0.25, -0.16, 0.063), Vector3(0.16, 0.28, 0.05), Color("87404a")],
	]
	var hueso_y := 0.20 if perfil == "cuello" else (0.27 if perfil == "tronco" else 0.0)
	cajas.append([Vector3(0, hueso_y, 0.081), Vector3(0.23, 0.20, 0.092), Color("cab29b")])
	cajas.append([Vector3(0, hueso_y, 0.132), Vector3(0.105, 0.095, 0.022), Color("84594a")])
	if perfil == "cuello":
		cajas.append([Vector3(0, -0.15, 0.065), Vector3(0.25, 0.21, 0.09), Color("af9b8f")])
		cajas.append([Vector3(0, -0.15, 0.111), Vector3(0.13, 0.10, 0.012), Color("321921")])
	elif perfil == "tronco":
		cajas.append([Vector3(-0.13, -0.15, 0.070), Vector3(0.22, 0.30, 0.115), Color("94625d")])
		cajas.append([Vector3(0.16, -0.08, 0.073), Vector3(0.18, 0.29, 0.108), Color("683c45")])
	else:
		cajas.append([Vector3(0.17, 0.19, 0.065), Vector3(0.067, 0.16, 0.09), Color("b3a391")])
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE
	var vertices := SurfaceTool.new()
	vertices.begin(Mesh.PRIMITIVE_TRIANGLES)
	var datos := cubo.get_mesh_arrays()
	for caja in cajas:
		for i in datos[Mesh.ARRAY_INDEX]:
			vertices.set_color(caja[2])
			vertices.set_normal(datos[Mesh.ARRAY_NORMAL][i])
			vertices.add_vertex(caja[0] + datos[Mesh.ARRAY_VERTEX][i] * caja[1])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.59
	vertices.set_material(mat)
	var resultado := vertices.commit()
	_mat_cache[clave] = resultado
	return resultado


class RegueroSangre extends MeshInstance3D:
	const MAXIMOS := 12
	const GRUPO := &"regueros_sangre"
	const RASTROS := &"rastros_sangre"
	const MUESTREO := 0.095
	var velocidad: Vector3
	var normal: Vector3
	var suelo: StaticBody3D
	var agua: Node
	var diametro: float
	var tiempo := 0.0
	var _proximo_dibujo := 0.0
	var puntos: PackedVector3Array
	var normales: PackedVector3Array
	var punta: Vector3
	var _geometria := ImmediateMesh.new()
	var _rayo := PhysicsRayQueryParameters3D.new()

	func iniciar(pos: Vector3) -> void:
		global_transform = Transform3D(Basis.IDENTITY, pos)
		punta = pos
		puntos.append(pos)
		normales.append(normal)
		mesh = _geometria
		material_override = Efectos._material_sangre()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		set_instance_shader_parameter("reguero", true)
		add_to_group(GRUPO)
		add_to_group(RASTROS)

	func _physics_process(dt: float) -> void:
		tiempo += dt
		if not is_instance_valid(suelo):
			queue_free()
			return
		velocidad = (velocidad.slide(normal) + (Vector3.DOWN * 16.0).slide(normal) * dt) * exp(-4.8 * dt)
		var proximo := punta + velocidad * dt
		var espacio := get_world_3d().direct_space_state
		_rayo.collision_mask = 1
		_rayo.from = punta + normal * 0.028
		_rayo.to = proximo + normal * 0.028
		var pared := espacio.intersect_ray(_rayo)
		if pared.get("collider") is StaticBody3D:
			if normal.y < 0.31 and Vector3(pared.normal).y > 0.7:
				punta = pared.position
				normal = pared.normal
				suelo = pared.collider
				_terminar()
				return
			# Desviar la corriente a lo largo del obstáculo.
			velocidad = velocidad.slide(pared.normal)
			proximo = punta + velocidad * dt
		_rayo.from = proximo + normal * 0.085
		_rayo.to = proximo - normal * 0.11
		var apoyo := espacio.intersect_ray(_rayo)
		if not apoyo.get("collider") is StaticBody3D or Vector3(apoyo.normal).dot(normal) < 0.85:
			Efectos._crear_gota(self, proximo + normal * 0.02, velocidad + Vector3.DOWN, diametro, agua, false)
			_terminar(false)
			return
		if is_instance_valid(agua) and agua.call("contiene", apoyo.position):
			agua.call("disolver_sangre", apoyo.position, pow(diametro, 3.0) * 13.0)
			_terminar(false)
			return
		punta = apoyo.position
		normal = apoyo.normal
		suelo = apoyo.collider
		if puntos[-1].distance_to(punta) > MUESTREO:
			puntos.append(punta)
			normales.append(normal)
		if tiempo >= _proximo_dibujo:
			_proximo_dibujo = tiempo + 1.0 / 30.0
			_dibujar()
		if tiempo > 1.12 or puntos.size() >= 24 or (velocidad.length_squared() < 0.035 and normal.y > 0.96):
			_terminar()

	func _dibujar() -> void:
		if puntos[0].distance_squared_to(punta) < 0.0003:
			return
		_geometria.clear_surfaces()
		_geometria.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in range(puntos.size() + 1):
			var p := puntos[i] if i < puntos.size() else punta
			var n := normales[i] if i < normales.size() else normal
			var antes := puntos[maxi(0, i - 1)]
			var despues := puntos[i + 1] if i + 1 < puntos.size() else punta
			var avance := (despues - antes).slide(n).normalized()
			if avance.is_zero_approx():
				avance = velocidad.slide(n).normalized()
			var k := float(i) / puntos.size()
			var ancho := diametro * (0.54 + 0.33 * k + 0.04 * sin(i * 1.5))
			ancho *= 0.53 + 0.47 * sin(k * PI)
			var lado := avance.cross(n) * ancho
			var centro := p - global_position + n * 0.007
			for signo in [-1.0, 1.0]:
				_geometria.surface_set_normal(n)
				_geometria.surface_set_uv(Vector2(0.5 + 0.5 * signo, k))
				_geometria.surface_add_vertex(centro + lado * signo)
		_geometria.surface_end()

	func _terminar(charco := true) -> void:
		_dibujar()
		set_physics_process(false)
		remove_from_group(GRUPO)
		if charco and normal.y < 0.31:
			Efectos._crear_gota(self, punta + normal * 0.04, velocidad, diametro, agua, false)
		elif charco and (normal.y < 0.993 or not Pelicula.verter(suelo, punta, normal, pow(diametro, 3), agua)):
			Efectos.splat(self, punta, normal, Color8(59, 6, 9), diametro * 2.8, 44, suelo, true)
		Efectos._borrar_en(self, 44.0)


## Relajación local de pares. La separación proyectada corrige solapes y la
## viscosidad amortigua la velocidad relativa. Jolt barre el avance corregido.
static func _par_gotas(a: GotaSangre, b: GotaSangre, dt: float) -> void:
	var delta := b.global_position - a.global_position
	var contacto := 0.5 * (a.diametro + b.diametro)
	var d2 := delta.length_squared()
	var alcance := contacto * 1.95
	if d2 > alcance * alcance or d2 < 0.00000001:
		return
	var relativa := b.velocidad - a.velocidad
	var velocidad2 := relativa.length_squared()
	if velocidad2 > 36.0:
		return
	var d := sqrt(d2)
	var ma := a.diametro * a.diametro * a.diametro
	var mb := b.diametro * b.diametro * b.diametro
	var peso := mb / (ma + mb)
	if d < contacto * 0.78 and velocidad2 < 1.44 and ma + mb < 0.018:
		# Dos gotas a ambos lados de una chapa fina no pueden fusionarse.
		var q := PhysicsRayQueryParameters3D.create(a.global_position, b.global_position, 1 | ObjetoDinamico.CAPA)
		if not a.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return
		a.diametro = pow(ma + mb, 1.0 / 3.0)
		a.velocidad += relativa * peso
		b.queue_free()
		return
	var eje := delta / d
	var proyeccion := d + relativa.dot(eje) * dt
	var kernel := 1.0 - smoothstep(contacto, 1.95 * contacto, d)
	var separacion := clampf((contacto - proyeccion) / dt, -0.26, 1.2)
	var correccion := (relativa * (1.0 - exp(-9.0 * dt)) - eje * separacion * 0.42) * kernel
	a.velocidad += correccion * peso
	b.velocidad -= correccion * (1.0 - peso)


static var _paso_gotas := -1

static func _interaccion_gotas(arbol: SceneTree, dt: float) -> void:
	var cuadro := Engine.get_physics_frames()
	if cuadro == _paso_gotas:
		return
	_paso_gotas = cuadro
	# Desplazar la rejilla entre pasos evita separar permanentemente dos
	# vecinas a uno y otro lado de una frontera. Limitar el trabajo por celda.
	var desfase := Vector3(cuadro & 1, (cuadro >> 1) & 1, (cuadro >> 2) & 1) * 0.5
	var celdas := {}
	for gota: GotaSangre in arbol.get_nodes_in_group(&"gotas_cohesivas"):
		if gota.is_queued_for_deletion() or gota.tiempo < 0.018:
			continue
		var clave := Vector3i((gota.global_position * 2.1 + desfase).floor())
		if not celdas.has(clave):
			celdas[clave] = [gota]
			continue
		var grupo: Array = celdas[clave]
		for vecina in grupo:
			_par_gotas(vecina, gota, dt)
			if gota.is_queued_for_deletion():
				break
		if grupo.size() < 3 and not gota.is_queued_for_deletion():
			grupo.append(gota)


class GotaSangre extends MeshInstance3D:
	static var activas := 0
	const MAXIMAS := 128
	var velocidad := Vector3.ZERO
	var tiempo := 0.0
	var diametro := 0.1
	var excluir: Array[RID] = []
	var agua: Node
	var corre := true
	var filamento := false
	var _rayo := PhysicsRayQueryParameters3D.new()

	func _physics_process(dt: float) -> void:
		if activas > 1 and is_in_group(&"gotas_cohesivas"):
			Efectos._interaccion_gotas(get_tree(), dt)
		if is_queued_for_deletion():
			return
		tiempo += dt
		if tiempo > 4.0:
			queue_free()
			return
		var desde := global_position
		var gravedad := Vector3.DOWN * 35.0
		var hasta := desde + velocidad * dt + gravedad * (0.5 * dt * dt)
		velocidad = (velocidad + gravedad * dt) * exp(-0.8 * dt)
		var entrada := -1.0
		if is_instance_valid(agua):
			entrada = float(agua.call("entrada_gota", desde, hasta))
		var agua_pos := desde.lerp(hasta, entrada) if entrada >= 0.0 else Vector3.ZERO
		var espacio := get_world_3d().direct_space_state
		while true:
			_rayo.from = desde
			_rayo.to = hasta
			_rayo.collision_mask = 1 | ObjetoDinamico.CAPA
			_rayo.exclude = excluir
			var golpe := espacio.intersect_ray(_rayo)
			var agua_primero := entrada >= 0.0 and (golpe.is_empty() or
				desde.distance_squared_to(agua_pos) <= desde.distance_squared_to(golpe.position))
			if agua_primero:
				agua.call("recibir_gota_sangre", agua_pos, diametro, velocidad, entrada > 0.0)
				queue_free()
				return
			if golpe.is_empty():
				global_position = hasta
				if mesh != null and velocidad.length_squared() > 0.05:
					var eje := velocidad.normalized()
					var base := Basis.looking_at(eje, Vector3.RIGHT if absf(eje.y) > 0.97 else Vector3.UP)
					var rapidez := velocidad.length()
					var largo := diametro * clampf(rapidez * 0.17, 1.0, 2.75)
					if filamento:
						var cohesion := 1.0 - smoothstep(0.08, 0.25, tiempo)
						largo = lerpf(largo, maxf(largo, rapidez * 0.039), cohesion)
					global_basis = base.scaled_local(Vector3(diametro, diametro, largo))
				return
			var suelo := golpe.collider as PhysicsBody3D
			if suelo is StaticBody3D or suelo is RigidBody3D:
				var normal: Vector3 = golpe.normal
				var presion := maxf(0.0, -normal.dot(velocidad))
				var expansion := clampf(1.0 + presion * 0.06, 1.0, 2.4)
				var tamano := clampf(diametro * expansion * 2.05, 0.09, 0.82)
				var arranque := velocidad.slide(normal).limit_length(6.0) * 0.52
				var volumen := diametro * diametro * diametro
				if corre and diametro > 0.12 and suelo is StaticBody3D and normal.y <= 0.993 and normal.y >= -0.1 and (arranque.length_squared() > 1.5 or normal.y < 0.969):
					var caudal := diametro * 0.82
					if Efectos._iniciar_reguero(self, suelo, golpe.position, normal, arranque, caudal, agua):
						volumen -= caudal * caudal * caudal
				var charco := suelo is StaticBody3D and normal.y > 0.993
				if not charco or not Pelicula.verter(suelo, golpe.position, normal, volumen, agua, velocidad):
					Efectos.splat(self, golpe.position, normal, Color8(59, 6, 9), tamano, 49, suelo, true, velocidad)
				queue_free()
				return
			# Jugador y moto también usan la capa 1. La gota atraviesa sus cajas de juego.
			excluir.append(golpe.rid)


static func _iniciar_reguero(ctx: Node, suelo: StaticBody3D, pos: Vector3, normal: Vector3, velocidad: Vector3, diametro: float, agua: Node) -> bool:
	var arbol := ctx.get_tree()
	var activos := arbol.get_nodes_in_group(RegueroSangre.GRUPO)
	for activo in activos:
		var r := activo as RegueroSangre
		if r.suelo == suelo and r.normal.dot(normal) > 0.98 and r.punta.distance_squared_to(pos) < 0.09:
			r.diametro = pow(pow(r.diametro, 3) + pow(diametro, 3), 1.0 / 3.0)
			r.velocidad = r.velocidad.lerp(velocidad, 0.22)
			return true
	if activos.size() >= RegueroSangre.MAXIMOS:
		return false
	var rastros := arbol.get_nodes_in_group(RegueroSangre.RASTROS)
	if rastros.size() >= 40:
		for anterior in rastros:
			if not anterior.is_in_group(RegueroSangre.GRUPO) and not anterior.is_queued_for_deletion():
				anterior.queue_free()
				break
	var reguero := RegueroSangre.new()
	reguero.suelo = suelo
	reguero.agua = agua
	reguero.normal = normal
	reguero.velocidad = velocidad
	reguero.diametro = diametro
	var escena := arbol.current_scene
	(escena if escena != null else _raiz(ctx)).add_child(reguero)
	reguero.iniciar(pos)
	return true


## Los dos líquidos comparten la generación de lotes y la calidad por distancia.
const Abanico := preload("res://scripts/fisica/particulas_liquidas.gd")


static func _abanico(ctx: Node, pos: Vector3, salida: Vector3, fuerza: float, apertura: float, densidad: float) -> void:
	Abanico.sangre(ctx, pos, salida, fuerza, apertura, densidad)


static func blood_at(ctx: Node, pos: Vector3, normal: Vector3, fuerza := 1.0, densidad := 1.0, apertura := 0.58,
		patron := Patron.LIBRE, barrido := Vector3.ZERO) -> void:
	var agua := ctx.get_tree().get_first_node_in_group("volumen_agua")
	if agua != null and bool(agua.call("contiene", pos)):
		agua.call("disolver_sangre", pos, clampf(fuerza * sqrt(maxf(0.0, densidad)) * 0.72, 0.06, 2.0))
		return
	var salida := normal.normalized()
	if fuerza >= 0.35 and densidad > 0.0:
		Abanico.sangre(ctx, pos, salida, fuerza, apertura, densidad, patron, barrido)
	var tangente := barrido.slide(salida).normalized()
	if tangente.is_zero_approx():
		tangente = salida.cross(Vector3.UP if absf(salida.y) < 0.93 else Vector3.RIGHT).normalized()
	var inclinacion := randf_range(-0.38, 0.38)
	# Las gotas finas se dibujan junto a la principal, sin rayos adicionales.
	var carga := smoothstep(32.0, 84.0, GotaSangre.activas)
	var cam := ctx.get_viewport().get_camera_3d()
	var distancia := pos.distance_to(cam.global_position) if cam else 0.0
	var detalle := 1.0 - 0.78 * smoothstep(32.0, 96.0, distancia)
	var cantidad := roundi(lerpf(10.0, 3.0, carga) * fuerza * densidad * detalle)
	for i in mini(cantidad, GotaSangre.MAXIMAS - GotaSangre.activas):
		var escala := randf_range(0.055, 0.155) if i % 3 == 0 else randf_range(0.038, 0.087)
		var diametro := escala * clampf(fuerza, 0.70, 1.70) * 1.34
		var dispersion := Vector3(randf_range(-apertura, apertura), randf_range(-apertura, apertura), randf_range(-apertura, apertura))
		var rapidez := randf_range(3.0, 12.0) * minf(fuerza, 2.2)
		match patron:
			Patron.BALA:
				dispersion = dispersion * (0.39 if i % 3 else 1.24) + tangente * inclinacion
				rapidez *= 1.16
			Patron.CORTE:
				dispersion = tangente * randf_range(-0.62, 2.2) + dispersion * 0.22
			Patron.GOLPE:
				dispersion += Vector3.DOWN * 0.74 + tangente * inclinacion
				rapidez *= 0.56
				diametro *= 1.18
			Patron.ATROPELLO:
				dispersion.y = absf(dispersion.y) * 0.62
				rapidez *= 1.23
		var velocidad := (salida + dispersion).normalized() * rapidez
		_crear_gota(ctx, pos + salida * 0.025, velocidad, diametro, agua)


static func _crear_gota(ctx: Node, pos: Vector3, velocidad: Vector3, diametro: float, agua: Node, corre := true, filamento := false) -> void:
	if GotaSangre.activas >= GotaSangre.MAXIMAS:
		return
	_vigilar()
	if not _mat_cache.has("gota_malla"):
		var esfera := SphereMesh.new()
		esfera.radius = 0.5
		esfera.height = 1.0
		esfera.radial_segments = 6
		esfera.rings = 2
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("930b16")
		material.roughness = 0.33
		material.metallic_specular = 0.32
		esfera.material = material
		_mat_cache["gota_malla"] = esfera
		# Una malla compartida por las salpicaduras. +Z queda a la cola del
		# movimiento porque la gota orienta -Z hacia su velocidad.
		var racimo := SurfaceTool.new()
		racimo.begin(Mesh.PRIMITIVE_TRIANGLES)
		racimo.append_from(esfera, 0, Transform3D.IDENTITY)
		for offset in [Vector3(0.64, 0.38, 0.55), Vector3(-0.52, 0.24, 0.83), Vector3(0.13, -0.82, 0.34)]:
			var escala := Basis.from_scale(Vector3(0.30, 0.30, 0.43))
			racimo.append_from(esfera, 0, Transform3D(escala, offset))
		racimo.set_material(material)
		_mat_cache["salpicadura"] = racimo.commit()
	var gota := GotaSangre.new()
	gota.diametro = diametro
	gota.mesh = _mat_cache["salpicadura" if not filamento and diametro >= 0.075 else "gota_malla"]
	gota.agua = agua
	gota.corre = corre
	gota.filamento = filamento
	gota.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gota.scale = Vector3.ONE * diametro
	gota.velocidad = velocidad
	var escena := ctx.get_tree().current_scene
	(escena if escena != null else _raiz(ctx)).add_child(gota)
	GotaSangre.activas += 1
	gota.tree_exiting.connect(func(): GotaSangre.activas -= 1)
	gota.global_position = pos
	var cam := ctx.get_viewport().get_camera_3d()
	if cam == null or pos.distance_squared_to(cam.global_position) <= 32.0 * 32.0:
		gota.add_to_group(&"gotas_cohesivas")
	gota.reset_physics_interpolation()


## trazadora: un trazo luminoso que viaja de la boca del cañón al impacto
static func tracer(ctx: Node, from: Vector3, to: Vector3) -> void:
	var tramo := to - from
	var dist := tramo.length()
	if dist < 2.0 or not tramo.is_finite():
		return
	var dir := tramo / dist
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var base := Basis.looking_at(dir, up)
	var mi := MeshInstance3D.new()
	mi.name = "Trazadora"
	mi.top_level = true
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(0.046, 0.046, 1.0)
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _mat_unshaded(Color8(255, 210, 140), true)
	# La escena puede dibujar el nodo antes de que empiece el tween.
	mi.transform = Transform3D(base.scaled_local(Vector3(1.0, 1.0, 0.08)), from + dir * 0.04)
	_raiz(ctx).add_child(mi)
	var largo := minf(11.0, dist * 0.6)
	var viaje := maxf(dist / 900.0, 0.025)
	var tw := mi.create_tween()
	tw.tween_method(func(a: float):
		var cabeza := dist * a
		var cola := maxf(0.0, cabeza - largo)
		var longitud := maxf(0.08, cabeza - cola)
		mi.global_transform = Transform3D(base.scaled_local(Vector3(1.0, 1.0, longitud)), from + dir * (cola + longitud * 0.5)),
		0.0, 1.0, viaje)
	tw.tween_callback(mi.queue_free)


## fogonazo: destello en estrella con brillo (dos planos: uno de frente y otro a lo largo del cañón), luz muy breve
## y una bocanada de humo que sale por la boca y se queda flotando
static var _tex_destello: Texture2D
static var _tex_humo: Texture2D


static func _textura_destello() -> Texture2D:
	if _tex_destello == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
				var r := d.length()
				var ang := atan2(d.y, d.x)
				# núcleo redondo + 5 puntas irregulares
				var puntas := pow(absf(cos(ang * 2.5 + 0.3)), 6.0) * 0.75 + pow(absf(cos(ang * 4.0)), 10.0) * 0.35
				var a := clampf(1.0 - r / (0.28 + puntas), 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, Color(1.0, 0.85 + 0.15 * (1.0 - r), 0.55 + 0.45 * maxf(0.0, 1.0 - r * 2.5), a))
		_vigilar()
		_tex_destello = ImageTexture.create_from_image(img)
	return _tex_destello


static func _textura_humo() -> Texture2D:
	if _tex_humo == null:
		var n := 48
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var ruido := FastNoiseLite.new()
		ruido.frequency = 0.09
		for y in n:
			for x in n:
				var r := Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5)
				var a := clampf(1.0 - r, 0.0, 1.0)
				a = a * a * (0.6 + 0.4 * (ruido.get_noise_2d(x, y) * 0.5 + 0.5))
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_vigilar()
		_tex_humo = ImageTexture.create_from_image(img)
	return _tex_humo


static func _mat_destello() -> StandardMaterial3D:
	if not _mat_cache.has("destello"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = _textura_destello()
		m.albedo_color = Color(1.0, 0.8, 0.5)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		_vigilar()
		_mat_cache["destello"] = m
	return _mat_cache["destello"]


static func muzzle_flash(ctx: Node, mz: Transform3D, fuerza := 1.0) -> void:
	var raiz := _raiz(ctx)
	var luz := OmniLight3D.new()
	luz.light_color = Color8(255, 185, 105)
	luz.omni_range = 11
	luz.light_energy = 4.5 * fuerza
	luz.top_level = true
	luz.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	luz.position = mz * Vector3(0, 0, -0.3)
	raiz.add_child(luz)
	var t := 0.25 * fuerza * (0.85 + randf() * 0.4)
	# de frente (siempre mirando a la cámara)
	var f := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(t * 4.0, t * 4.0)
	f.mesh = qm
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _mat_cache.has("destello_bb"):
		var mf := _mat_destello().duplicate() as StandardMaterial3D
		mf.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_vigilar()
		_mat_cache["destello_bb"] = mf
	f.material_override = _mat_cache["destello_bb"]
	f.top_level = true
	f.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	f.position = mz * Vector3(0, 0, -0.35 * fuerza)
	f.rotation.z = randf() * TAU
	raiz.add_child(f)
	# a lo largo del cañón (se ve bien de lado): dos planos cruzados alargados
	for k in 2:
		var l := MeshInstance3D.new()
		var ql := QuadMesh.new()
		ql.size = Vector2(t * 2.4, t * 6.0)
		l.mesh = ql
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.material_override = _mat_destello()
		l.top_level = true
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		l.transform = mz * Transform3D(Basis(Vector3.BACK, k * PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, -t * 3.0))
		raiz.add_child(l)
		_borrar_en(l, 0.035)
	_borrar_en(luz, 0.045)
	_borrar_en(f, 0.04)
	humo(ctx, mz, fuerza)


static func humo(ctx: Node, mz: Transform3D, fuerza := 1.0) -> void:
	# unas bocanadas (planos que miran a la cámara) que salen por la boca, crecen, suben y se desvanecen
	if not _mat_cache.has("humo"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _textura_humo()
		m.albedo_color = Color(0.93, 0.92, 0.9, 0.55)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vigilar()
		_mat_cache["humo"] = m
	var raiz := _raiz(ctx)
	var adelante := -mz.basis.z.normalized()
	for k in int(2 + 2 * fuerza):
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.7, 0.7)
		mi.mesh = q
		mi.material_override = _mat_cache["humo"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p0 := mz.origin + adelante * (0.2 + k * 0.35)
		mi.top_level = true
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.position = p0
		mi.transparency = 0.35
		raiz.add_child(mi)
		var dur := 0.8 + randf() * 0.5
		var deriva := adelante * (0.6 + randf() * 0.8) * fuerza + Vector3((randf() - 0.5) * 0.4, 0.5 + randf() * 0.5, (randf() - 0.5) * 0.4)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "global_position", p0 + deriva, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(mi, "scale", Vector3.ONE * (2.2 + randf()) * fuerza, dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "transparency", 1.0, dur).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(mi.queue_free)


## casquillo que sale despedido por la ventana de expulsión, rebota en el suelo (sonando) y se queda un rato
static var _casquillos: Array = []
const MAX_CASQUILLOS := 30


static func casquillo(ctx: Node, pos: Vector3, dir: Vector3, escopeta := false, vel_base := Vector3.ZERO) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = CAPA_CASQUILLOS
	b.collision_mask = 1 | ObjetoDinamico.CAPA
	b.set_meta("radio_agua", 0.095 if escopeta else 0.058)
	b.set_meta("flotabilidad", 0.78 if escopeta else 0.18)
	b.set_meta("arrastre_agua", 18.0)
	b.mass = 0.05
	b.continuous_cd = true
	b.contact_monitor = true
	b.max_contacts_reported = 1
	b.angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.6
	b.physics_material_override = pm
	var largo := 0.3 if escopeta else 0.16
	var radio := 0.065 if escopeta else 0.035
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(radio * 2.0, radio * 2.0, largo)
	cs.shape = bx
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radio
	cm.bottom_radius = radio
	cm.height = largo
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.rotation.x = PI * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var k := "casq" + str(escopeta)
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color8(170, 35, 30) if escopeta else Color8(205, 160, 70)
		m.metallic = 0.0 if escopeta else 0.85
		m.roughness = 0.5 if escopeta else 0.3
		_vigilar()
		_mat_cache[k] = m
	mi.material_override = _mat_cache[k]
	b.add_child(mi)
	_raiz(ctx).add_child(b)
	b.global_position = pos
	b.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	b.linear_velocity = vel_base + dir.normalized() * (7.0 + randf() * 3.0) + Vector3(0, 3.0, 0)
	b.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 30.0
	var sonado := [false]
	b.body_entered.connect(func(_o):
		if not sonado[0] and is_instance_valid(b):
			var agua := b.get_tree().get_first_node_in_group("volumen_agua")
			if agua != null and agua.contiene(b.global_position):
				sonado[0] = true
				return
			sonado[0] = true
			sonido(b, "Shell", b.global_position, 0.5, 1.0))
	_casquillos.append(b)
	while _casquillos.size() > MAX_CASQUILLOS:
		var v = _casquillos.pop_front()
		if is_instance_valid(v):
			v.queue_free()
	_borrar_en(b, 9.0)


## impacto de bala según lo que se golpea
static func impacto(ctx: Node, pos: Vector3, normal: Vector3, tipo: String, fuerza := 1.0,
		contacto: Object = null, direccion := Vector3.ZERO, forma := -1, audible := true) -> void:
	if tipo == "flesh":
		if audible:
			sonido(ctx, "BulletBody", pos, clampf(fuerza * 0.72, 0.32, 0.9))
	elif tipo == "surface":
		burst(ctx, pos, normal, Color8(150, 140, 125), 8, 14, 0.3, 0.6, 30)
		burst(ctx, pos, normal, Color8(255, 200, 120), 3, 30, 0.08, 0.15, 0)
		var soporte := contacto as RigidBody3D
		var diametro := 0.28
		if soporte is ObjetoDinamico:
			diametro = clampf(soporte.semiejes[soporte.semiejes.min_axis_index()], 0.055, 0.23)
		splat(ctx, pos, normal, Color8(20, 20, 20), diametro, 20, soporte)
		if audible:
			var superficie := AudioSuperficies.material(contacto, forma)
			var incidencia := clampf(-direccion.dot(normal), 0.0, 1.0) if direccion != Vector3.ZERO else 1.0
			var familia := AudioSuperficies.impacto(superficie, fuerza, incidencia)
			sonido(ctx, familia, pos, clampf(fuerza * 0.55, 0.24, 0.90), lerpf(1.10, 0.90, incidencia))
			if incidencia < 0.24 and superficie in ["Metal", "Concrete", "Tile"] and randf() < 0.42:
				sonido(ctx, "Ricochet", pos, 0.26, 1.08)


## ---------------------------------------------------------------- sonidos sintetizados
const RATE := 22050


static func _wav(datos: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(datos.size() * 2)
	for i in datos.size():
		bytes.encode_s16(i * 2, int(clampf(datos[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


static func _generar(tipo: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tipo)
	var dur := 0.3
	match tipo:
		"Pistol": dur = 0.45
		"Rifle": dur = 0.4
		"Empty": dur = 0.05
		"Reload": dur = 0.5
		"Swing": dur = 0.3
		"Flesh": dur = 0.25
		"Blunt": dur = 0.3
		"Ricochet": dur = 0.25
		"Hit": dur = 0.05
		"Draw": dur = 0.2
		"Revolver": dur = 0.55
		"SMG": dur = 0.3
		"Shotgun": dur = 0.7
		"Sniper": dur = 0.9
		"Pump": dur = 0.35
		"Bolt": dur = 0.4
		"Shell": dur = 0.12
		"Splash": dur = 0.37
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var ruido := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match tipo:
			"Pistol", "Rifle", "SMG":
				# estampido: ruido con caída rápida + golpe grave + cola de eco
				var k := 38.0 if tipo == "Pistol" else (48.0 if tipo == "Rifle" else 60.0)
				lp += (ruido - lp) * (0.45 if tipo != "SMG" else 0.6)
				v = lp * exp(-t * k) * 1.3 + sin(TAU * (95.0 if tipo != "SMG" else 120.0) * t) * exp(-t * 22.0) * 0.9
				lp2 += (ruido - lp2) * 0.08
				v += lp2 * exp(-t * 7.0) * 0.35
			"Revolver", "Shotgun", "Sniper":
				# estampidos más graves y largos (más pólvora): golpe bajo fuerte y eco largo
				var k2 := {"Revolver": 26.0, "Shotgun": 18.0, "Sniper": 14.0}[tipo] as float
				var f := {"Revolver": 75.0, "Shotgun": 55.0, "Sniper": 48.0}[tipo] as float
				lp += (ruido - lp) * 0.35
				v = lp * exp(-t * k2) * 1.4 + sin(TAU * f * t) * exp(-t * 12.0) * 1.1
				lp2 += (ruido - lp2) * 0.05
				v += lp2 * exp(-t * 3.5) * 0.45
			"Pump":
				# corredera: dos golpes metálicos (atrás y adelante)
				for c0 in [0.0, 0.2]:
					var tc: float = t - c0
					if tc >= 0:
						v += (sin(TAU * 900.0 * tc) * 0.4 + ruido * 0.6) * exp(-tc * 60.0) * 0.8
			"Bolt":
				for c0 in [0.0, 0.12, 0.26, 0.34]:
					var tc2: float = t - c0
					if tc2 >= 0:
						v += (sin(TAU * 1500.0 * tc2) * 0.5 + ruido * 0.5) * exp(-tc2 * 110.0) * 0.6
			"Splash":
				lp += (ruido - lp) * 0.29
				lp2 += (ruido - lp2) * 0.047
				var ataque := 1.0 - exp(-t * 220.0)
				var burbujas := pow(0.5 + 0.5 * sin(TAU * (25.0 * t + 32.0 * t * t)), 4.0)
				v = ataque * (lp * exp(-35.0 * t) * 0.74 + lp2 * burbujas * exp(-10.0 * t) * 1.2)
			"Shell":
				v = (sin(TAU * 1100.0 * t) * 0.4 + ruido * 0.4) * exp(-t * 70.0)
			"Empty", "Hit":
				v = sin(TAU * 2400.0 * t) * exp(-t * 160.0) * 0.6
			"Reload":
				# dos chasquidos metálicos (cargador fuera / dentro)
				for c0 in [0.0, 0.3]:
					var tc: float = t - c0
					if tc >= 0:
						v += (sin(TAU * 1800.0 * tc) * 0.5 + ruido * 0.5) * exp(-tc * 90.0) * 0.7
			"Swing":
				# silbido: ruido filtrado con envolvente suave
				lp += (ruido - lp) * 0.12
				v = lp * sin(PI * t / dur) * 1.6
			"Flesh":
				lp += (ruido - lp) * 0.2
				v = lp * exp(-t * 25.0) * 1.2 + sin(TAU * 70.0 * t) * exp(-t * 30.0) * 0.8
			"Blunt":
				lp += (ruido - lp) * 0.3
				v = lp * exp(-t * 30.0) + sin(TAU * 55.0 * t) * exp(-t * 18.0) * 1.1
			"Ricochet":
				v = (sin(TAU * (3000.0 - 6000.0 * t) * t) * 0.4 + ruido * 0.3) * exp(-t * 18.0)
			"Draw":
				lp += (ruido - lp) * 0.5
				v = lp * exp(-t * 30.0) * 0.5
		out[i] = v
	return _wav(out)


## Sonidos GRABADOS (2026-10-27): `res://sonidos/<tipo>_<n>.ogg` (CC0 de Freesound, ver docs/SONIDOS.md). Si hay
## varias variantes se elige una al azar sin repetir la anterior; si no hay archivo, se sintetiza como antes.
## Con un sonido grabado, el tono pedido (pensado para los sintetizados) se suaviza: un tono muy cambiado suena falso.
static var _variantes := {}       # tipo -> Array[AudioStream] (vacío = no hay grabación)
static var _ultima := {}          # tipo -> índice de la última variante usada
static var _bolsas := {}          # tipo -> variantes pendientes de la ronda actual
const CARPETA_SONIDOS := "res://sonidos/"


static func _grabados(tipo: String) -> Array:
	if not _variantes.has(tipo):
		var lista := []
		var n := 1
		while ResourceLoader.exists(CARPETA_SONIDOS + "%s_%d.ogg" % [tipo, n]):
			lista.append(load(CARPETA_SONIDOS + "%s_%d.ogg" % [tipo, n]))
			n += 1
		_vigilar()
		_variantes[tipo] = lista
	return _variantes[tipo]


const VOCES := ["ZReposo", "ZAlerta", "ZAtaque", "ZBusca", "ZDolor", "ZCaida"]
const MOVIMIENTO := ["Cloth", "Prone", "JumpCloth", "VaultGrip", "LedgeGrip",
	"PackBuckle", "PackDrop", "PickupGear", "BikeMount", "BikeStand"]


## carga (o genera) de antemano todos los sonidos: el primer disparo ya no da un tirón
static func precargar() -> void:
	if DisplayServer.get_name() != "headless":
		for tipo in VOCES + MOVIMIENTO:
			_grabados(tipo)
		for superficie in AudioSuperficies.SUPERFICIES:
			for tipo in ["Paso" + superficie + "Suave", "Paso" + superficie + "Firme",
					"Bala" + superficie + "Leve", "Bala" + superficie + "Fuerte"]:
				_grabados(tipo)
	for tipo in ["Pistol", "Revolver", "Rifle", "SMG", "Shotgun", "Sniper", "Pump", "Bolt", "ReloadRifle", "ReloadPistol",
			"Reload", "Empty", "Draw", "Shell", "Swing", "Flesh", "Blunt", "Ricochet", "Impact", "Step", "Land", "BodyFall", "Hit"]:
		if _grabados(tipo).is_empty() and not _sonidos.has(tipo):
			_vigilar()
			_sonidos[tipo] = _generar(tipo)
	for tipo in BASE_IMPACTO:
		_grabados(tipo)
	_limitador_master()
	# y las texturas del fogonazo y del humo (se generan por código)
	_textura_destello()
	_textura_humo()


## limitador en el bus Master (solo en tiempo de juego, no toca default_bus_layout): varios disparos a la vez no
## saturan (se oían "rotos")
static func _limitador_master() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	lim.release = 0.12
	AudioServer.add_bus_effect(0, lim)


const BASE_IMPACTO := {
	"Punch": "Blunt", "Kick": "Blunt", "Stomp": "BodyFall", "Block": "Blunt",
	"Blade": "Flesh", "BatHit": "Blunt", "BulletBody": "Flesh",
	"BulletSurface": "Impact", "Crash": "Impact",
}


static func _stream(tipo: String) -> Array:
	var g := _grabados(tipo)
	if not g.is_empty():
		var bolsa: Array = _bolsas.get(tipo, [])
		if bolsa.is_empty():
			bolsa = range(g.size())
			bolsa.shuffle()
			if bolsa.size() > 1 and bolsa.back() == _ultima.get(tipo, -1):
				var repetida = bolsa.pop_back()
				bolsa.push_front(repetida)
			_bolsas[tipo] = bolsa
		var i: int = bolsa.pop_back()
		_ultima[tipo] = i
		return [g[i], true]
	if tipo.begins_with("Paso"):
		return _stream("Step")
	if tipo.begins_with("Bala"):
		return _stream("BulletSurface")
	tipo = BASE_IMPACTO.get(tipo, tipo)
	if not _sonidos.has(tipo):
		_vigilar()
		_sonidos[tipo] = _generar(tipo)
	return [_sonidos[tipo], false]


static func paso(ctx: Node, pos: Vector3, contacto: Object, volumen: float, tono: float, forma := -1) -> void:
	var superficie := AudioSuperficies.material(contacto, forma)
	sonido(ctx, AudioSuperficies.pisada(superficie, volumen), pos, volumen, tono)


static func ambiente_exterior(ctx: Node, barrio: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var nombre := "BarrioExterior" if barrio else "VientoCampo"
	var archivo := CARPETA_SONIDOS + nombre + ".ogg"
	if not ResourceLoader.exists(archivo):
		return
	var flujo := (load(archivo) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	flujo.loop = true
	var audio := AudioStreamPlayer.new()
	audio.name = "AmbienteExterior"
	audio.add_to_group("efectos_audio")
	audio.tree_exiting.connect(audio.stop)
	audio.stream = flujo
	audio.volume_db = -60.0 if barrio else -25.0
	ctx.add_child(audio)
	audio.play()
	if barrio:
		audio.create_tween().tween_property(audio, "volume_db", -26.0, 1.1)


static func sonido(ctx: Node, tipo: String, pos, vol := 1.0, tono := 1.0) -> void:
	# El servidor de audio nulo no reproduce ni libera a tiempo estos efectos.
	if DisplayServer.get_name() == "headless":
		return
	var sel := _stream(tipo)
	if sel[1]:
		tono = clampf(lerpf(1.0, tono, 0.35), 0.82, 1.22) * (0.96 + randf() * 0.08)
	var raiz := _raiz(ctx)
	if pos == null:
		var p2 := AudioStreamPlayer.new()
		p2.add_to_group("efectos_audio")
		p2.stream = sel[0]
		p2.volume_db = linear_to_db(vol)
		p2.pitch_scale = tono / maxf(0.1, AudioServer.playback_speed_scale) if tipo.begins_with("Ui") else tono
		raiz.add_child(p2)
		p2.play()
		p2.finished.connect(p2.queue_free)
		return
	var p := preload("res://scripts/armas/audio_espacial.gd").new()
	p.add_to_group("efectos_audio")
	p.stream = sel[0]
	# (2026-10-27) antes +6 dB y hasta +3 dB más por la distancia: los .ogg ya vienen casi a 0 dBFS, así que todo
	# saturaba (sobre todo las ráfagas del rifle). Ahora -4 dB, sin ganancia extra de cerca y un limitador en Master.
	p.nivel_fuente_db = linear_to_db(vol) - 4.0
	p.volume_db = p.nivel_fuente_db
	p.max_db = 0.0
	p.pitch_scale = tono
	p.unit_size = 4.5 # cerca: pasos, golpes y superficies
	p.max_distance = 130.0
	# los disparos se oyen de lejos (y no se cortan en seco al alejarse)
	if tipo in ["Pistol", "Revolver", "Rifle", "SMG", "Shotgun", "Sniper"]:
		p.unit_size = 26.0
		p.max_distance = 650.0
	raiz.add_child(p)
	p.global_position = pos
	p.reproducir()
	if not p.playing:
		p.queue_free()
		return
	p.finished.connect(p.queue_free)
