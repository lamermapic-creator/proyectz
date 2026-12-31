@tool
extends Node3D
const SUPERFICIE := preload("res://shaders/superficies_isla.gdshader")
const RUIDO := preload("res://texturas/mundo/pbr/roca_acantilado_albedo_height.png")
# Identificadores de la paleta del generador de Blender.
const PALETA := {
	"625f55": ["85857c",0], "807568": ["847a70",0], "343b3c": ["4c5352",2],
	"473f37": ["704e40",1], "704539": ["73483c",1], "9d9583": ["938f81",0],
	"253036": ["29383b",2], "a39364": ["84775a",0], "48352b": ["543f32",2],
	"662e26": ["673630",2], "324336": ["394332",0]
}

func _ready() -> void:
	var materiales := {}
	for pieza in find_children("*","MeshInstance3D",true,false):
		for i in pieza.mesh.get_surface_count():
			var original: Material = pieza.mesh.surface_get_material(i)
			var clave := original.resource_name
			if name == "BlockoutMundo" and pieza.get_parent().name == "puentes_carreteras" and clave == "625f55":
				clave = "calzada"
			if not materiales.has(clave):
				var datos: Array = PALETA.get(clave,["444645",3])
				var mat := ShaderMaterial.new()
				mat.shader = SUPERFICIE
				mat.set_shader_parameter("grano",RUIDO)
				mat.set_shader_parameter("tono",Color(datos[0]))
				mat.set_shader_parameter("tipo",datos[1])
				materiales[clave] = mat
			pieza.set_surface_override_material(i,materiales[clave])
