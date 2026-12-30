class_name SenueloArrojable
extends RigidBody3D
## Señuelo ligero: vuelo balístico, choca con el escenario (capa 1) y al primer
## impacto emite Ruido.DISTRACCION con fuente = null. No revela al jugador.
## No entra en el HUD ni en la rueda de armas: se lanza con SenueloArrojable.lanzar.

const C = preload("res://scripts/config/zconfig.gd")

var _sono := false
var _vida := 0.0


static func lanzar(ctx: Node, origen: Vector3, velocidad: Vector3) -> SenueloArrojable:
	var s := SenueloArrojable.new()
	s.name = "Senuelo"
	var padre: Node = ctx
	if ctx != null and ctx.get_tree() != null and ctx.get_tree().current_scene != null:
		padre = ctx.get_tree().current_scene
	if padre == null:
		padre = ctx
	padre.add_child(s)
	s.global_position = origen
	s.linear_velocity = velocidad
	s.angular_velocity = Vector3(velocidad.z, 4.0, -velocidad.x) * 0.15
	return s


func _ready() -> void:
	mass = 0.14
	gravity_scale = 1.0
	collision_layer = ObjetoDinamico.RESTOS
	collision_mask = 1 | ObjetoDinamico.CAPA
	set_meta("radio_agua", 0.14)
	set_meta("flotabilidad", 0.45)
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.18
	pm.friction = 0.7
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.28, 0.28, 0.28)
	cs.shape = caja
	add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.28, 0.28)
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.62, 0.28)
	mat.roughness = 0.55
	mi.material_override = mat
	add_child(mi)
	body_entered.connect(_al_chocar)


func _physics_process(dt: float) -> void:
	_vida += dt
	if _vida >= float(C.ZOMBI.SenueloVida):
		queue_free()


func _al_chocar(_cuerpo: Node) -> void:
	if _sono:
		return
	_sono = true
	Ruido.emitir(self, global_position, float(C.RUIDO.Distraccion), Ruido.DISTRACCION, null)
