@tool
extends Node3D
const ESCALA = preload("res://recursos/escala_isla.json")
const CC0 = preload("res://scripts/mundo/modulos_cc0.gd")
const BASE := "res://modelos/mundo/props/"
const CARROS := [
	preload(BASE+"vehiculos/carro_danado.glb"),
	preload(BASE+"vehiculos/compacto_desguazado.glb"),
	preload(BASE+"vehiculos/auto_azul_abandonado.glb"),
	preload(BASE+"vehiculos/carrojodido.glb")
]
const TINTES := ["728699","879171","dad8ca","b66849","676966"]
const BARRERA := preload(BASE+"barrera_concreto.glb")
const ESCOMBROS := preload(BASE+"monticulo_escombros.glb")
const MASCARA := preload("res://texturas/mundo/mapa_mascaras.png")
var reservas: Array[Rect2] = []
var autos: Array[Vector2] = []
var mapa: Image

@export var regenerar := false:
	set(valor):
		if valor and is_node_ready() and Engine.is_editor_hint():
			poblar()

func _ready():
	poblar()

func poblar():
	mapa = MASCARA.get_image()
	reservas.clear()
	autos.clear()
	for hijo in get_children():
		hijo.free()
	# Apartadero del patio de mercancías. El eje Z=36 queda despejado.
	for i in 3:
		colocar(0,-717+i*10,25,.105+i*.027)
	colocar(0,469,17,.018)
	# Aparcar en un lateral de la calzada de 12 studs.
	for i in 7:
		var x := -697+i*60
		for j in 6:
			var z := 336+j*60
			if (i+j)%3==0:
				colocar((i+j)%2,x+2.58,z+25,0.02)
			colocar(2,x-8.5,z+12,.1)
			colocar(6,x-8.7,z+29,.4)
			if j%2==0:
				colocar(4,x+16,z+9.3,.04)
				colocar(5,x+22,z+10,.4)
	for cruce in [[109,333,36],[167,391,216],[96,320,396]]:
		for x in [cruce[0]+7,cruce[1]-7]:
			colocar(3,x,cruce[2]+6,PI/2,6.01)
			colocar(2,x,cruce[2]-6.4,PI,6.01)
		colocar(1,cruce[0]+54,cruce[2]-4.45,1.56,6.01)
	for x in [-630,400,470,540,610]:
		for z in [-10,62,155]:
			colocar(0,x-5.6,z,.13)
			colocar(6,x-5.9,z+12,-.1)
	for x in [-608,-590,-544,-510]:
		colocar(3,x,30,.08)
		colocar(5,x+4,28,0.)
		colocar(6,x-1,27,.3)
	colocar(0,-589,631,1.38)
	colocar(2,-619,629,0.)
	colocar(4,-619,620,.1)
	colocar(5,-616,622,.4)
	colocar(6,-595,620,.2)

func colocar(id: int,x: float,z: float,angulo: float,altura := 0.0):
	var p := Vector3(x,altura,z)
	var normal := Vector3.UP
	if altura==0.0:
		var terreno := get_node_or_null("../Terrain3D") as Terrain3D
		if not terreno or terreno.data.get_region_count()!=64:
			return
		p.y = terreno.data.get_height(p)
		normal = terreno.data.get_normal(p)
		if not p.is_finite() or p.y<1.2 or normal.y<.98:
			return
	# Envolvente de la pieza girada, incluido el voladizo del poste.
	var variante := autos.size()%CARROS.size()
	var coche := dimensiones(variante)*.5
	var mitad := Vector2(coche.x,coche.z)
	var medio: Vector2 = [mitad,mitad,Vector2(3,.52),Vector2(3,.8),Vector2(4.3,.36),Vector2(.75,.75),Vector2(2.3,1.7)][id]
	var dx := absf(cos(angulo))
	var dz := absf(sin(angulo))
	var radio := Vector2(medio.x*dx+medio.y*dz,medio.x*dz+medio.y*dx)
	var centro := Vector2(x,z)
	if id==2:
		centro += Vector2(1.6,0).rotated(-angulo)
	var huella := Rect2(centro-radio,2*radio).grow(.35)
	for ocupada in reservas:
		if ocupada.intersects(huella):
			return
	if altura==0.0:
		for u in range(floori(huella.position.x),ceili(huella.end.x)+1):
			for v in range(floori(huella.position.y),ceili(huella.end.y)+1):
				if mapa.get_pixel(u+1024,v+1024).g>.2:
					return
	reservas.append(huella)
	if id<=1:
		autos.append(centro)
	var obj: Node3D
	match id:
		0,1:
			obj = vehiculo(variante,autos.size())
			if autos.size()%3==0:
				p.y -= .24
		2:
			obj = CC0.pieza("farola",Vector3(.88,12,3.8),true,235.)
			angulo += PI/2.
			p.x = centro.x
			p.z = centro.y
		3:
			obj = BARRERA.instantiate()
			var marca := CC0.pieza("baliza",Vector3(.82,1.24,3.2),false,130.)
			marca.rotation.y = PI/2.
			marca.position.y = 2.06
			obj.add_child(marca)
		4:
			obj = CC0.pieza("valla",Vector3(8.1,4,.59),true,210.)
		5:
			obj = CC0.pieza("barril",Vector3(1.5,2,1.5),true,110.)
		_:
			obj = ESCOMBROS.instantiate()
			obj.add_child(CC0.pieza("restos",Vector3(3,.74,1.65),false,95.))
	if id>1 and p.z>=336 and p.z<=696 and p.x>=-697 and p.x<=-277:
		var borde := minf(absf(fposmod(p.x+727.,60.)-30.),absf(fposmod(p.z-306.,60.)-30.))
		if borde>=6. and borde<12.26:
			p.y += ESCALA.data.bordillo
	obj.position = p
	obj.basis = Basis(Vector3.UP,angulo)
	if id<=1:
		obj.basis = Basis(Quaternion(Vector3.UP,normal))*obj.basis
	if id<=1 and autos.size()%3==0:
		obj.rotate_object_local(Vector3.BACK,.043)
	for m in obj.find_children("*","MeshInstance3D",true,false):
		m.visibility_range_end = 110. if id>=5 else 235.
		m.visibility_range_end_margin = 10.
		if id==6:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)

func dimensiones(indice: int) -> Vector3:
	var h: float = ESCALA.data.altura
	return h*(Vector3(1.08,.98,2.65) if indice==0 else Vector3(1.,.8,2.5))

func vehiculo(indice: int, serie: int) -> Node3D:
	var carro: Node3D = CARROS[indice].instantiate()
	carro.name = "Resto_%02d" % serie
	var tono := Color(TINTES[serie%TINTES.size()])
	var tintados := {}
	for nodo in carro.find_children("*","MeshInstance3D",true,false):
		if serie%8==1 and nodo.name=="04_Puertas":
			nodo.hide()
		for i in nodo.mesh.get_surface_count():
			var original: StandardMaterial3D = nodo.mesh.surface_get_material(i)
			if original.resource_name.begins_with("Pintura") or original.resource_name in ["Marfil con musgo","Esmalte granate descascarado"]:
				if not tintados.has(original):
					var pintura := original.duplicate() as StandardMaterial3D
					pintura.albedo_color *= tono
					tintados[original] = pintura
				nodo.set_surface_override_material(i,tintados[original])
	var cuerpo := StaticBody3D.new()
	cuerpo.collision_layer = 1
	var volumen := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = dimensiones(indice)*Vector3(.96,.86,.96)
	volumen.shape = caja
	volumen.position.y = caja.size.y*.5
	cuerpo.add_child(volumen)
	carro.add_child(cuerpo)
	return carro
