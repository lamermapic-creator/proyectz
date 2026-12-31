class_name ParticulasLiquidas
extends MultiMeshInstance3D
## Un lote por impacto. Las partículas finas viajan en el shader y las gotas
## que interactúan con el mundo siguen en GotaSangre y GotasCanal.
## Cada familia orienta tanto las gotas con colisión como el aerosol visual.
enum Patron { LIBRE, BALA, CORTE, GOLPE, ATROPELLO }
var patron := Patron.LIBRE
const GRUPO := &"abanicos_impacto"
const GRUPO_AGUA := &"aerosol_agua"
const MAXIMOS := 10
const MAX_AGUA := 6
const SANGRE := preload("res://scripts/armas/abanico_sangre.gdshader")
const AGUA := preload("res://scripts/nivel/aerosol_agua.gdshader")
const NIVELES_SANGRE := [128, 320, 640]
const NIVELES_AGUA := [48, 112, 224]

static var _mallas := {}
static var _contador := 0
var _azar := RandomNumberGenerator.new()
var orden := 0
var semilla := 0.0
var duracion := 0.0
var edad := 0.0
var _agua: Node3D
var _es_agua := false


## Perfil de gota con ocho vértices y doce triángulos. La punta sigue el
## arrastre y la sección más ancha se adelanta en el sentido del vuelo.
static func _gota() -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3.BACK * 0.52, Vector3.FORWARD * 0.60])
	var normales := PackedVector3Array([Vector3.BACK, Vector3.FORWARD])
	var indices := PackedInt32Array()
	for i in 6:
		var eje := Vector2.from_angle(TAU * i / 6.0)
		vertices.append(Vector3(eje.x * 0.66, eje.y * 0.66, 0.12))
		normales.append(Vector3(eje.x, eje.y, -0.08).normalized())
		var a := i + 2
		var b := (i + 1) % 6 + 2
		indices.append_array(PackedInt32Array([0, b, a, 1, a, b]))
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = vertices
	datos[Mesh.ARRAY_NORMAL] = normales
	datos[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	return malla


static func _lote(cantidad: int, es_agua: bool) -> MultiMesh:
	var clave := Vector2i(cantidad, int(es_agua))
	if _mallas.has(clave):
		return _mallas[clave]
	var malla: Mesh = QuadMesh.new() if es_agua else _gota()
	var mat := ShaderMaterial.new()
	mat.shader = AGUA if es_agua else SANGRE
	if es_agua:
		mat.render_priority = 8
	malla.surface_set_material(0, mat)
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_custom_data = true
	lote.mesh = malla
	lote.instance_count = cantidad
	var radio := 7.0 if es_agua else 14.0
	lote.custom_aabb = AABB(-Vector3.ONE * radio, Vector3.ONE * radio * 2.0)
	var azar := RandomNumberGenerator.new()
	azar.seed = 974
	for i in cantidad:
		lote.set_instance_transform(i, Transform3D.IDENTITY)
		lote.set_instance_custom_data(i, Color(azar.randf(), azar.randf(), azar.randf(), azar.randf()))
	_mallas[clave] = lote
	return lote


static func _emitir(ctx: Node, pos: Vector3, es_agua: bool, energia: float) -> ParticulasLiquidas:
	var arbol := ctx.get_tree()
	var cam := ctx.get_viewport().get_camera_3d()
	var d2 := cam.global_position.distance_squared_to(pos) if cam != null else 0.0
	if d2 > (55.0 * 55.0 if es_agua else 65.0 * 65.0):
		return null
	var nivel := mini(Opciones.calidad, 2 if d2 < 576.0 else (1 if d2 < 1764.0 else 0))
	# Una pisada o el rebote de una gota no necesitan el lote de un salto.
	if es_agua and energia < 0.50:
		nivel = mini(nivel, 1 if energia >= 0.23 else 0)
	var cantidad: int = NIVELES_AGUA[nivel] if es_agua else NIVELES_SANGRE[nivel]
	var grupo := GRUPO_AGUA if es_agua else GRUPO
	var limite := MAX_AGUA if es_agua else MAXIMOS
	# Presupuestos separados. Una ráfaga de disparos no borra una salpicadura.
	var nube: ParticulasLiquidas
	if arbol.get_node_count_in_group(grupo) >= limite:
		for activa: ParticulasLiquidas in arbol.get_nodes_in_group(grupo):
			if nube == null or activa.orden < nube.orden:
				nube = activa
	else:
		nube = ParticulasLiquidas.new()
		nube._es_agua = es_agua
		nube.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		nube.top_level = true
		nube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nube.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		nube.add_to_group(grupo)
		var escena := arbol.current_scene if arbol.current_scene != null else arbol.root
		escena.add_child(nube)
	if _mallas.is_empty():
		arbol.root.tree_exiting.connect(func(): _mallas.clear(), CONNECT_ONE_SHOT)
	nube.multimesh = _lote(cantidad, es_agua)
	_contador += 1
	nube.orden = _contador
	nube.edad = 0.0
	nube.semilla = nube._azar.randf()
	nube.global_transform = Transform3D(Basis.IDENTITY, pos)
	nube.set_instance_shader_parameter("edad", 0.0)
	nube.set_instance_shader_parameter("semilla", nube.semilla)
	return nube


static func sangre(ctx: Node, pos: Vector3, salida: Vector3, fuerza: float, apertura: float, densidad: float,
		tipo := Patron.LIBRE, barrido := Vector3.ZERO) -> void:
	var nube := _emitir(ctx, pos, false, fuerza)
	if nube == null:
		return
	var eje := salida.normalized() if not salida.is_zero_approx() else Vector3.UP
	var base := Basis.looking_at(eje, Vector3.RIGHT if absf(eje.y) > 0.97 else Vector3.UP)
	nube.patron = tipo
	nube.set_instance_shader_parameter("patron", int(tipo))
	var tangente := barrido.slide(eje)
	if tipo == Patron.CORTE and tangente.length_squared() > 0.001:
		var x := tangente.normalized()
		base = Basis(x, x.cross(eje), -eje)
	elif tipo == Patron.BALA or tipo == Patron.LIBRE:
		base = base.rotated(eje, fposmod(nube.orden * 2.39996, TAU))
	nube.global_basis = base
	nube.duracion = nube._azar.randf_range(0.38, 0.54)
	if tipo == Patron.GOLPE:
		nube.duracion *= 0.76
	elif tipo == Patron.CORTE:
		nube.duracion *= 1.15
	nube.set_instance_shader_parameter("duracion", nube.duracion)
	nube.set_instance_shader_parameter("apertura", clampf(apertura * nube._azar.randf_range(0.73, 1.4), 0.32, 1.55))
	nube.set_instance_shader_parameter("densidad", clampf(densidad * 0.92, 0.18, 1.0))
	nube.set_instance_shader_parameter("potencia", clampf(fuerza, 0.72, 1.85))
	var agua := ctx.get_tree().get_first_node_in_group(&"volumen_agua") as Node3D
	nube._superficie(agua)
	nube.reset_physics_interpolation()


static func salpicar(agua: Node3D, pos: Vector3, velocidad: Vector3, fuerza: float, ancho: float, tinte: float, periferia := Vector4.ZERO) -> void:
	if fuerza < 0.07:
		return
	var nube := _emitir(agua, pos, true, fuerza)
	if nube == null:
		return
	nube.duracion = lerpf(0.23, 0.66, fuerza)
	nube.set_instance_shader_parameter("duracion", nube.duracion)
	nube.set_instance_shader_parameter("entrada", Vector2(velocidad.x, velocidad.z).limit_length(12.0))
	nube.set_instance_shader_parameter("potencia", fuerza)
	nube.set_instance_shader_parameter("ancho", clampf(ancho, 0.055, 1.45))
	nube.set_instance_shader_parameter("tinte", tinte)
	nube.set_instance_shader_parameter("periferia", periferia)
	nube._superficie(agua)
	nube.reset_physics_interpolation()


func _superficie(agua: Node3D) -> void:
	_agua = null
	visible = true
	var limites := Vector4.ZERO
	if agua != null:
		var c := agua.global_position
		var radio := Vector2(agua.ancho_agua, agua.largo_agua) * 0.5
		var delta := global_position - c
		if absf(delta.x) < radio.x + 14.0 and absf(delta.z) < radio.y + 14.0 and absf(delta.y) < 14.0:
			_agua = agua
			limites = Vector4(c.x, c.z, radio.x, radio.y)
	set_instance_shader_parameter("cauce", limites)
	_actualizar_nivel()


func _actualizar_nivel() -> void:
	if not is_instance_valid(_agua):
		return
	# Una muestra por emisor, independientemente del número de partículas.
	set_instance_shader_parameter("nivel", _agua.altura_en(global_position))
	if _es_agua:
		visible = _agua._mezcla_sumergida < 0.43


func _process(dt: float) -> void:
	edad += dt
	if edad >= duracion:
		remove_from_group(GRUPO_AGUA if _es_agua else GRUPO)
		queue_free()
		return
	_actualizar_nivel()
	set_instance_shader_parameter("edad", edad)
