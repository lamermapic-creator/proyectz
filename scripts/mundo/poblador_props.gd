@tool
extends Node3D
const BASE := "res://modelos/mundo/props/"
const MODELOS := [
	preload(BASE+"auto_oxidado_sedan.glb"), preload(BASE+"camioneta_abandonada.glb"),
	preload(BASE+"poste_luz_inclinado.glb"), preload(BASE+"barrera_concreto.glb"),
	preload(BASE+"valla_metalica_rota.glb"), preload(BASE+"barril_oxidado.glb"),
	preload(BASE+"monticulo_escombros.glb")]
@export var regenerar := false:
	set(valor):
		if valor and is_node_ready() and Engine.is_editor_hint():
			poblar()

func _ready():
	poblar()

func poblar():
	for hijo in get_children():
		hijo.free()
	# Sobre la calzada de 12 m se reserva al menos la franja central de 6 m.
	for i in 7:
		var x := -697+i*60
		for j in 6:
			var z := 336+j*60
			if (i+j)%3==0:
				colocar((i+j)%2,x+5.9,z+25,0.095)
			colocar(2,x-6.5,z+12,.1)
			colocar(6,x-5.9,z+29,.4)
			if j%2==0:
				colocar(4,x+14,z+8.5,.04)
				colocar(5,x+20,z+9,.4)
	for cruce in [[109,333,36],[167,391,216],[96,320,396]]:
		for x in [cruce[0]+7,cruce[1]-7]:
			colocar(3,x,cruce[2]+6,PI/2,6.01)
			colocar(2,x,cruce[2]-6.4,PI,6.01)
		colocar(1,cruce[0]+54,cruce[2]-5.2,1.48,6.01)
	for x in [-630,400,470,540,610]:
		for z in [-10,62,155]:
			colocar(0,x-5.6,z,.13)
			colocar(6,x-5.9,z+8,-.1)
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
	var obj := MODELOS[id].instantiate() as Node3D
	obj.position = p
	obj.rotation.y = angulo
	for m in obj.find_children("*","MeshInstance3D",true,false):
		m.visibility_range_end = 110. if id>=5 else 235.
		m.visibility_range_end_margin = 10.
		if id==6:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
