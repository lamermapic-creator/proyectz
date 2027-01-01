@tool
extends Node3D
const SUPERFICIE := preload("res://shaders/superficies_isla.gdshader")
const RUIDO := preload("res://texturas/mundo/pbr/roca_acantilado_albedo_height.png")
# Identificadores de la paleta del generador de Blender.
const PALETA := {
	"Pared":["878579",0], "Alfeizar":["77766c",0], "Bordillo":["757370",0],
	"Marco":["443832",2], "Hoja":["674f3f",3], "VidrioOscuro":["16242b",4],
	"Ladrillo":["70463b",1], "Pizarra":["44474b",5], "Chapa":["716560",6],
	"Marino":["344c5b",6], "Oxidado":["803e30",6], "Militar":["495042",6],
	"HormigonGaleria":["514f48",0], "Oxido":["82482e",2], "Acero":["404847",2], "Goma":["22211f",0],
	"Cemento":["7d776a",0], "Cal":["a19380",0], "Madera":["725339",3],
	"Moho":["424839",0], "Teja":["49494a",5], "Tela":["786a53",0],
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
			if pieza.get_parent().name == "cantera_oculta" and clave == "625f55":
				clave = "HormigonGaleria"
			if not materiales.has(clave):
				var datos: Array = PALETA.get(clave,["444645",3])
				var mat := ShaderMaterial.new()
				mat.shader = SUPERFICIE
				mat.set_shader_parameter("grano",RUIDO)
				mat.set_shader_parameter("tono",Color(datos[0]))
				mat.set_shader_parameter("tipo",datos[1])
				var ladrillo: bool = datos[1]==1
				mat.set_shader_parameter("muro",preload("res://texturas/mundo/pbr/ladrillo_viejo_albedo_height.png") if ladrillo else preload("res://texturas/mundo/pbr/hormigon_humedo_albedo_height.png"))
				mat.set_shader_parameter("detalle_muro",preload("res://texturas/mundo/pbr/ladrillo_viejo_normal_roughness.png") if ladrillo else preload("res://texturas/mundo/pbr/hormigon_humedo_normal_roughness.png"))
				if datos[1]==5:
					mat.set_shader_parameter("muro",preload("res://texturas/mundo/pbr/teja_pizarra_albedo_height.png"))
					mat.set_shader_parameter("detalle_muro",preload("res://texturas/mundo/pbr/teja_pizarra_normal_roughness.png"))
				elif datos[1]==6:
					mat.set_shader_parameter("muro",preload("res://texturas/mundo/pbr/chapa_oxidada_albedo_height.png"))
					mat.set_shader_parameter("detalle_muro",preload("res://texturas/mundo/pbr/chapa_oxidada_normal_roughness.png"))
				materiales[clave] = asfalto(false) if clave=="calzada" else mat
			pieza.set_surface_override_material(i,materiales[clave])
	if name != "BlockoutMundo":
		return
	var calles := MeshInstance3D.new()
	calles.name = "AsfaltoBarrio"
	var plano := PlaneMesh.new()
	plano.size = Vector2(432,372)
	calles.mesh = plano
	calles.set_surface_override_material(0,asfalto(true))
	calles.position = Vector3(-487,6.023,516)
	calles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	calles.visibility_range_end = 520.
	add_child(calles)

func asfalto(barrio: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/asfalto_ruinas.gdshader")
	mat.set_shader_parameter("desgaste",preload("res://texturas/mundo/pbr/tierra_asfalto_roto_albedo_height.png"))
	mat.set_shader_parameter("relieve",preload("res://texturas/mundo/pbr/tierra_asfalto_roto_normal_roughness.png"))
	mat.set_shader_parameter("barrio",barrio)
	return mat
