"""Blender 4.3: acciones de combate del superviviente y exportación de sus curvas IK."""
from pathlib import Path
import json
import sys
import bpy

carpeta = Path(__file__).resolve().parent
sys.path.insert(0, str(carpeta))
import diseno_cc as dc

def clips():
	for a in dc.acciones():
		yield a["nombre"], a


def crear():
	import ver_cc as vista
	arm = vista.arm
	for obj in list(arm.children):
		if obj.parent_bone == "RightWrist" and obj.type == "MESH" and not obj.name.startswith("M_"):
			obj.hide_render = obj.hide_viewport = True
	arm.animation_data_clear()
	for anterior in list(bpy.data.actions):
		if anterior.name.startswith("CC_"):
			bpy.data.actions.remove(anterior)
	for key in list(arm.keys()):
		if key.startswith(("mr_", "ml_", "pl_", "pr_", "cad_", "pie_", "ro_", "cue_", "pel_", "cin_", "a_")) or key == "avance":
			del arm[key]
	arm.animation_data_create()
	for nombre, golpe in clips():
		act = bpy.data.actions.new("CC_" + nombre)
		act.use_fake_user = True
		arm.animation_data.action = act
		fin = golpe["dur"] * 60
		curvas = {}
		for canal in dc.canales(golpe["claves"]):
			arm[canal] = 0.0
			curva = act.fcurves.new(f'["{canal}"]', action_group="Controles IK")
			curvas[canal] = curva
			for u, _pose in golpe["claves"]:
				valor = dc.muestra(golpe, canal, u)
				t = u
				# El apoyo precede a la torsión. La cabeza termina de acompañar
				# el movimiento al volver el peso a la pierna de atrás.
				if 0 < u < 1:
					if canal.startswith(("cad_", "pel_")):
						t -= .032
					elif canal.startswith("cue_"):
						t += .025
				k = curva.keyframe_points.insert(1 + t * fin, valor)
				k.handle_left_type = k.handle_right_type = "AUTO_CLAMPED"
		# Hornea la vista del esqueleto; el juego evalúa los controles sobre su IK dinámica.
		print("Hornear", nombre, flush=True)
		marcas = {1 + round(t * fin) for t, _ in golpe["claves"]}
		for frame in sorted(marcas.union(range(1, round(fin)+2, 2))):
			bpy.context.scene.frame_set(frame)
			pose = {k: f.evaluate(frame) for k, f in curvas.items()}
			if "pie_w" in pose:
				pose["_lado"] = golpe["lado"]
			if "a_px" in pose:
				for eje in "xyz":
					pose["mr_"+eje] = pose["a_p"+eje]
					if nombre.startswith(("Bate", "Hacha", "Empujon_larga", "Empujon_fuego_larga")):
						separacion = 1.22 if nombre.startswith("Empujon") else .35
						pose["ml_"+eje] = pose["mr_"+eje] + separacion*pose["a_f"+eje]
						pose["pl_"+eje] = dict(x=-1.4,y=-1,z=0)[eje]
			vista.poner(pose)
			for pb in arm.pose.bones:
				for canal in ("location", "rotation_quaternion" if pb.rotation_mode == "QUATERNION" else "rotation_euler"):
					pb.keyframe_insert(data_path=canal, frame=frame, group=pb.name)
		act.pose_markers.new("Contacto").frame = round(1 + golpe["golpe"]*fin)
	arm.animation_data.action = bpy.data.actions["CC_Entrada"]
	bpy.context.scene.frame_end = 1 + round(dc.PUNOS[0]["dur"] * 60)
	bpy.context.scene.render.fps = 60
	bpy.context.scene.frame_set(1)
	bpy.context.preferences.filepaths.save_version = 0
	bpy.ops.wm.save_as_mainfile(filepath=str(carpeta/"golpes.blend"), compress=True)


if __name__ == "__main__":
	if "--crear" in sys.argv:
		crear()
	else:
		salida = {}
		for nombre, golpe in clips():
			act = bpy.data.actions["CC_"+nombre]
			salida[nombre] = {f.data_path[2:-2]: [f.evaluate(1 + golpe["dur"]*60*i/39) for i in range(40)]
				for f in act.fcurves if f.data_path.startswith('["')}
		Path(sys.argv[-1]).write_text(json.dumps(salida))
