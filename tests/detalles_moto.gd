extends SceneTree
## Verifica la salida visible de los mandos y la unión entre contacto y rodadura.
var fallos := 0


func _initialize() -> void:
	probar.call_deferred()


func verificar(ok: bool, caso: String) -> void:
	if not ok:
		fallos += 1
		printerr("MAL detalles moto ", caso)


func probar() -> void:
	change_scene_to_file("res://escenas/barrio_canal.tscn")
	await scene_changed
	for i in 10:
		await physics_frame
	var motos := get_nodes_in_group(Moto.GRUPO)
	var m := motos[0] as Moto
	var otra := motos[1] as Moto
	var a: Node3D = m.n.amortiguadores[0]
	var muelle := a.get_node("Muelle") as MeshInstance3D
	var original := muelle.scale.y
	m.sus_t += 0.16
	m._susp_ruedas()
	verificar(muelle.scale.y < original, "compresión del muelle al subir el eje")
	verificar(muelle.mesh == otra.n.amortiguadores[1].get_node("Muelle").mesh, "malla compartida")
	m.sus_t -= 0.16
	m._susp_ruedas()
	var j := current_scene.get_node("Jugador") as Jugador
	j.teletransportar(m.global_position - m.derecha() * 2.5, m.rumbo)
	j.subir_moto(m)
	for i in 70:
		await physics_frame
	verificar(j.moto == m, "piloto sentado")
	for item in j.arsenal.suelo:
		verificar(not item.etiqueta.visible, "sin avisos de recogida desde el asiento")
	var tenue: float = m.n.lente_tras.emission_energy_multiplier
	var angulo: float = m.n.leva.rotation.y
	var aguja: float = m.n.aguja.rotation.y
	m.vel_h = m.adelante() * 25.0
	for i in 16:
		m.paso(1.0 / 60.0, {})
	var recta := m.vel_h
	m.vel_h += m.derecha() * 1.3
	m._paso_motor(1.0 / 60.0, m.velocidad(), 0.0)
	verificar(m._huella == null and m._nivel_arrastre < 0.001, "sin derrape en curva suave")
	m.vel_h = recta
	var marcha := m._nivel_neumatico
	verificar(m._huella == null and marcha > 0, "rodar sin marcas")
	for i in 12:
		m.paso(1.0 / 60.0, {"freno_mano": true})
	verificar(m.n.lente_tras.emission_energy_multiplier > tenue and m.n.leva.rotation.y < angulo, "piloto y leva al frenar")
	verificar(m.n.aguja.rotation.y < aguja, "aguja de revoluciones")
	verificar(otra.n.lente_tras.emission_energy_multiplier == 0.0, "sin contagiar a las demás motos")
	verificar(m._nivel_neumatico > marcha and m._omega_tras == 0.0 and m._omega_del > 0.0, "bloqueo trasero y sonido")
	verificar(m._huella != null and m._huella.multimesh.visible_instance_count > 0, "huella en frenada recta")
	if m._huella != null:
		var h := m._huella
		var total := h.multimesh.visible_instance_count
		h.cortar()
		h.contacto(Vector3(0, 0, 0), Vector3.UP, 0.7)
		h.contacto(Vector3(1, 0.45, 0), Vector3.UP, 0.7)
		verificar(h.multimesh.visible_instance_count == total, "sin puente en un bordillo")
		for i in 220:
			h.contacto(Vector3(i, 0, 0), Vector3.UP, 0.7)
		verificar(h.multimesh.visible_instance_count == h.MAX_TRAMOS, "límite de marcas")
		h._process(14.1)
		verificar(h.multimesh.visible_instance_count == 0, "la goma desaparece")
		h.contacto(Vector3.ZERO, Vector3.UP, 0.7)
		h.contacto(Vector3.RIGHT, Vector3.UP, 0.7)
		verificar(h.multimesh.visible_instance_count == 1, "reiniciar sin unir frenadas")
	print("DETALLES_MOTO fallos=", fallos)
	quit(int(fallos > 0))
