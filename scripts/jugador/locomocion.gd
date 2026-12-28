extends RefCounted
## Velocidad en studs/s. Una sola integración para el teclado y el eje analógico.
const C := preload("res://scripts/config/zconfig.gd")


static func avanzar(actual: Vector3, objetivo: Vector3, lateral: float, dt: float) -> Vector3:
	var rapidez := objetivo.length()
	var freno := lerpf(C.PLAYER.Frenada, 23.0, lateral)
	if rapidez < 0.01:
		return actual.move_toward(Vector3.ZERO, freno * dt)
	var rumbo := objetivo / rapidez
	var avance := actual.dot(rumbo)
	var deriva := actual - rumbo * avance
	# Al invertir el sentido se consume primero el impulso anterior. El tiempo
	# sobrante del mismo paso físico ya se puede usar para arrancar.
	var empuje := lerpf(C.PLAYER.Accel, C.PLAYER.SprintAccel,
		smoothstep(C.PLAYER.WalkSpeed, C.PLAYER.SprintSpeed, rapidez))
	empuje = lerpf(empuje, 20.0, lateral)
	var retencion := freno * 1.28
	deriva = deriva.move_toward(Vector3.ZERO, retencion * dt)
	if avance < 0.0:
		var frenando := minf(dt, -avance / retencion)
		avance = move_toward(avance, 0.0, frenando * retencion)
		dt -= frenando
	var limite := empuje if avance < rapidez else retencion
	var proximo := move_toward(avance, rapidez, limite * dt)
	return rumbo * proximo + deriva
