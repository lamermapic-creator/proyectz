class_name ObjetoDinamico
extends RigidBody3D
## Objetos sueltos. Su máscara admite el empuje de los cuerpos cinemáticos
## sin convertirlos en suelo para el parkour, la suspensión ni la navegación.
const GRUPO := &"objetos_dinamicos"
const CAPA := 1 << 17
const RESTOS := 1 << 19

var semiejes: Vector3
var modelo: Node3D


func _ready() -> void:
	add_to_group(GRUPO)
	# La guía cinemática y el chasis coinciden. Solo el segundo debe empujar.
	for guia in get_tree().get_nodes_in_group(Moto.GRUPO):
		add_collision_exception_with(guia)


static func caja(tam: Vector3, acabado: Material, peso: float, superficie: String, flotacion: float) -> ObjetoDinamico:
	var malla := BoxMesh.new()
	malla.size = tam
	malla.material = acabado
	var visual := MeshInstance3D.new()
	visual.mesh = malla
	visual.visibility_range_end = 180.0
	return crear(visual, peso, superficie, flotacion)


static func crear(visual: Node3D, peso: float, superficie: String, flotacion: float) -> ObjetoDinamico:
	var cuerpo := ObjetoDinamico.new()
	cuerpo.modelo = visual
	cuerpo.mass = peso
	cuerpo.collision_layer = CAPA
	cuerpo.collision_mask = 1 | 4 | Ragdoll.CAPA | Moto.CAPA_CONTACTO | CAPA
	cuerpo.continuous_cd = true
	cuerpo.set_meta("superficie_audio", superficie)
	cuerpo.set_meta("flotabilidad", flotacion)
	var material := PhysicsMaterial.new()
	material.friction = 0.48 if superficie == "Metal" else 0.78
	material.bounce = 0.12 if superficie == "Metal" else 0.045
	cuerpo.physics_material_override = material
	var limites := _limites(visual)
	var forma := BoxShape3D.new()
	forma.size = limites.size.max(Vector3.ONE * 0.085)
	cuerpo.semiejes = forma.size * 0.5
	var col := CollisionShape3D.new()
	col.shape = forma
	cuerpo.add_child(col)
	visual.position = -limites.get_center()
	cuerpo.add_child(visual)
	return cuerpo


## Las armas tienen subgrupos móviles (cargador, cerrojo...). Medir una vez
## al soltarlas, con todas las transformaciones en el espacio del modelo.
static func _limites(nodo: Node3D) -> AABB:
	var caja := AABB()
	if nodo is MeshInstance3D:
		caja = nodo.get_aabb()
	for hijo in nodo.get_children():
		if hijo is Node3D and hijo.visible:
			var parte := _limites(hijo)
			if parte.has_surface():
				parte = hijo.transform * parte
				caja = caja.merge(parte) if caja.has_surface() else parte
	return caja


func radio_vertical() -> float:
	return global_basis.transposed().y.abs().dot(semiejes)


## Aproxima el centro de empuje con ocho subvolúmenes. En inmersión total
## las contribuciones opuestas se cancelan y solo queda el empuje vertical.
func brazo_flotacion(profundidad: float, radio: float) -> Vector3:
	if absf(profundidad) >= radio:
		return Vector3.ZERO
	var momento := Vector3.ZERO
	var suma := 0.0
	for i in 8:
		var local := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var offset := global_basis * (local * semiejes * 0.5)
		var fraccion := clampf(0.5 + (profundidad - offset.y) / radio, 0.0, 1.0)
		momento += offset * fraccion
		suma += fraccion
	return momento / maxf(suma, 0.001)


## El cuerpo deja de participar en la simulación antes de pasar a la mano.
func entregar(mano: Node3D) -> Node3D:
	collision_layer = 0
	collision_mask = 0
	modelo.reparent(mano)
	queue_free()
	return modelo


static func impactar(cuerpo: RigidBody3D, punto: Vector3, impulso: Vector3) -> bool:
	if cuerpo.freeze or cuerpo.is_queued_for_deletion() or impulso.is_zero_approx():
		return false
	cuerpo.sleeping = false
	# El brazo de palanca se mide en ejes globales respecto al origen del cuerpo.
	cuerpo.apply_impulse(impulso.limit_length(cuerpo.mass * 22.0), punto - cuerpo.global_position)
	return true
