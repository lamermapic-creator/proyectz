@tool
extends Node3D
## Módulos con origen al pie. Cada celda del plano contiene dimensiones de diseño.
const PLANO = preload("res://recursos/modulos_isla.json")
const FUENTES = {
	"casa_a": preload("res://modelos/mundo/arquitectura/casa_a.glb"),
	"casa_b": preload("res://modelos/mundo/arquitectura/casa_b.glb"),
	"casa_c": preload("res://modelos/mundo/arquitectura/casa_c.glb"),
	"casa_d": preload("res://modelos/mundo/arquitectura/casa_d.glb"),
	"centro_a": preload("res://modelos/mundo/arquitectura/centro_a.glb"),
	"centro_b": preload("res://modelos/mundo/arquitectura/centro_b.glb"),
	"centro_c": preload("res://modelos/mundo/arquitectura/centro_c.glb"),
	"chimenea": preload("res://modelos/mundo/arquitectura/chimenea.glb"),
	"cisterna": preload("res://modelos/mundo/arquitectura/cisterna.glb"),
	"deposito": preload("res://modelos/mundo/arquitectura/deposito.glb"),
	"galpon": preload("res://modelos/mundo/arquitectura/galpon.glb"),
	"nave": preload("res://modelos/mundo/arquitectura/nave.glb"),
	"oficinas": preload("res://modelos/mundo/arquitectura/oficinas.glb"),
	"silo": preload("res://modelos/mundo/arquitectura/silo.glb"),
	"tubo": preload("res://modelos/mundo/arquitectura/tubo.glb"),
	"union": preload("res://modelos/mundo/arquitectura/union.glb"),
	"via": preload("res://modelos/mundo/arquitectura/via.glb"),
	"baliza": preload("res://modelos/mundo/props/baliza.glb"),
	"banco": preload("res://modelos/mundo/props/banco.glb"),
	"barril": preload("res://modelos/mundo/props/barril.glb"),
	"cama": preload("res://modelos/mundo/props/cama.glb"),
	"camioneta": preload("res://modelos/mundo/props/camioneta.glb"),
	"contenedor": preload("res://modelos/mundo/props/contenedor.glb"),
	"estante": preload("res://modelos/mundo/props/estante.glb"),
	"farola": preload("res://modelos/mundo/props/farola.glb"),
	"furgon": preload("res://modelos/mundo/props/furgon.glb"),
	"mesa": preload("res://modelos/mundo/props/mesa.glb"),
	"piedra_a": preload("res://modelos/mundo/props/piedra_a.glb"),
	"piedra_b": preload("res://modelos/mundo/props/piedra_b.glb"),
	"piedra_c": preload("res://modelos/mundo/props/piedra_c.glb"),
	"poste": preload("res://modelos/mundo/props/poste.glb"),
	"restos": preload("res://modelos/mundo/props/restos.glb"),
	"sedan": preload("res://modelos/mundo/props/sedan.glb"),
	"tablones": preload("res://modelos/mundo/props/tablones.glb"),
	"tronco": preload("res://modelos/mundo/props/tronco.glb"),
	"valla": preload("res://modelos/mundo/props/valla.glb"),
}

static var mallas := {}
static var patina: ShaderMaterial

static func malla(nombre: String) -> Mesh:
	if not mallas.has(nombre):
		var origen: Node = FUENTES[nombre].instantiate()
		var pieza: MeshInstance3D = origen.find_children("*","MeshInstance3D",true,false)[0]
		var recurso := pieza.mesh.duplicate() as Mesh
		if not patina:
			patina = ShaderMaterial.new()
			patina.shader = preload("res://shaders/patina_isla.gdshader")
			patina.set_shader_parameter("manchas",preload("res://texturas/mundo/pbr/hormigon_humedo_albedo_height.png"))
		recurso.surface_set_material(0,patina)
		mallas[nombre] = recurso
		origen.free()
	return mallas[nombre]

static func pieza(nombre: String, medida: Vector3, solido: bool, distancia: float) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = nombre
	var visual := MeshInstance3D.new()
	visual.mesh = malla(nombre)
	visual.scale = medida
	visual.visibility_range_end = distancia
	visual.visibility_range_end_margin = 12.
	raiz.add_child(visual)
	if solido:
		var cuerpo := StaticBody3D.new()
		cuerpo.collision_layer = 1
		cuerpo.collision_mask = 0
		var col := CollisionShape3D.new()
		# Hornear la escala en los vértices. Jolt recibe un cuerpo sin escala.
		var forma := ConcavePolygonShape3D.new()
		forma.set_faces(Transform3D(Basis.from_scale(medida),Vector3.ZERO)*visual.mesh.get_faces())
		col.shape = forma
		cuerpo.add_child(col)
		raiz.add_child(cuerpo)
	return raiz

func _ready():
	for fila in PLANO.data:
		var tam := Vector3(fila[4],fila[6],fila[5])
		var modulo := pieza(fila[0],tam,fila[8],2600. if tam.length()>17. else 320.)
		modulo.position = Vector3(fila[1],fila[3],fila[2])
		modulo.rotation.y = fila[7]
		add_child(modulo,true)
