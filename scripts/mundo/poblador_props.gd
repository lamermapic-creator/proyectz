@tool
extends Node3D
const ESCALA = preload("res://recursos/escala_isla.json")
const CC0 = preload("res://scripts/mundo/modulos_cc0.gd")
const BASE := "res://modelos/mundo/props/"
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
	# Aparcar en un lateral de la calzada de 12 studs.
	for i in 7:
		var x := -697+i*60
		for j in 6:
			var z := 336+j*60
			if (i+j)%3==0:
				colocar((i+j)%2,x+2.75,z+25,0.02)
			colocar(2,x-8.5,z+12,.1)
			colocar(6,x-8.7,z+29,.4)
			if j%2==0:
				colocar(4,x+16,z+9.3,.04)
				colocar(5,x+22,z+10,.4)
	for cruce in [[109,333,36],[167,391,216],[96,320,396]]:
		for x in [cruce[0]+7,cruce[1]-7]:
			colocar(3,x,cruce[2]+6,PI/2,6.01)
			colocar(2,x,cruce[2]-6.4,PI,6.01)
		colocar(1,cruce[0]+54,cruce[2]-4.0,1.56,6.01)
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
	if altura==0.0:
		var terreno := get_node_or_null("../Terrain3D") as Terrain3D
		if not terreno or terreno.data.get_region_count()!=64:
			return
		p.y = terreno.data.get_height(p)
		if not p.is_finite() or p.y<1.2 or terreno.data.get_normal(p).y<.98:
			return
	# Envolvente de la pieza girada, incluido el voladizo del poste.
	var auto: Array = ESCALA.data.auto
	var coche := Vector2(auto[0],auto[2])*.5
	var medio: Vector2 = [coche,coche,Vector2(3,.52),Vector2(3,.8),Vector2(4.3,.36),Vector2(.75,.75),Vector2(2.3,1.7)][id]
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
			var variante: int = autos.size()%3
			obj = CC0.pieza(["sedan","camioneta","furgon"][variante], Vector3(auto[0],auto[1]*[1.,1.13,1.35][variante],auto[2]),true,235.)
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
	if p.z>=336 and p.z<=696 and p.x>=-697 and p.x<=-277:
		var borde := minf(absf(fposmod(p.x+727.,60.)-30.),absf(fposmod(p.z-306.,60.)-30.))
		if borde>=6. and borde<12.26:
			p.y += ESCALA.data.bordillo
	obj.position = p
	obj.rotation.y = angulo
	for m in obj.find_children("*","MeshInstance3D",true,false):
		m.visibility_range_end = 110. if id>=5 else 235.
		m.visibility_range_end_margin = 10.
		if id==6:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
