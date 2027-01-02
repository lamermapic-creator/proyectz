extends RefCounted
## La elección es independiente de la cámara, el reloj y el orden de carga de las plantas.
const PLANO = preload("res://recursos/parcelas.json")
const KIT := preload("res://modelos/mundo/interiores/kit.glb")
const PINTURAS := ["989288","9b825e","677060","62737a","aaa080","767674","905746"]
const PISOS := ["69513e","93978a","70716a","5e695d"]
const AJUAR := {
	"humilde":["cocina","mesa","cama","lavabo","silla"],
	"familiar":["sofa","librero","cama","nevera","mesa","inodoro"],
	"saqueado":["colchon","archivo","volcada","cajon","silla"],
	"refugio":["estanteria","radio","saco","cajon","biombo"],
	"lucha":["volcada","sofa","cocina","cama","silla"],
	"tienda":["caja","estanteria","nevera","rack","pale"],
	"clinica":["camilla","lavabo","locker","archivo","biombo"],
	"diner":["mesa","cocina","nevera","mostrador","silla"],
	"oficina":["escritorio","archivo","librero","silla","biombo"],
	"radio":["radio","archivo","escritorio","silla","locker"],
	"taller":["banco","locker","estanteria","pale","cajon"],
	"almacen":["rack","pale","estanteria","cajon","locker"],
	"escuela":["pupitre","librero","escritorio","silla","pupitre"],
	"control":["locker","radio","saco","archivo","cajon"]
}
const USOS := {
	"tienda":["tienda","clinica"], "diner":["diner"], "clinica":["clinica"],
	"escuela":["escuela"], "gasolinera":["tienda"], "control":["control","radio"],
	"bombeo":["radio"], "garaje":["taller"], "taller":["taller"], "TallerElena":["taller"],
	"nave":["almacen","taller"], "hangares":["almacen"], "banco":["oficina"],
	"central":["oficina","radio"], "oficinas":["oficina"], "apartamentos":["familiar","saqueado"],
	"Prologo":["refugio"]
}
const VIVIENDAS := ["humilde","familiar","saqueado","refugio","lucha"]
const DANOS := [["lampara","yeso"],["volcada","vidrios"],["saco","cajon"],
	["hollin","viga"],["humedad","moho"],["raices","moho"]]
const MAPAS := {
	"Madera":preload("res://assets/pbr/madera.png"),
	"Acero":preload("res://assets/pbr/cepillado.png"),
	"Oxido":preload("res://texturas/mundo/pbr/chapa_oxidada_albedo_height.png"),
	"Tela":preload("res://assets/pbr/lona_usada.png"),
	"Moho":preload("res://assets/pbr/lona.png")
}
var piezas := {}
var materiales := {}
var cajas_colision := {}
var mallas_panel := {}
var claves := {}
var cotas: Dictionary = PLANO.data

func _init():
	var origen := KIT.instantiate()
	var superficies := {}
	for objeto in origen.find_children("*","MeshInstance3D",true,false):
		var mesh := objeto.mesh.duplicate() as ArrayMesh
		for i in mesh.get_surface_count():
			var mat: StandardMaterial3D = mesh.surface_get_material(i)
			if not MAPAS.has(mat.resource_name):
				continue
			if not superficies.has(mat.resource_name):
				var usado := mat.duplicate() as StandardMaterial3D
				usado.albedo_texture = MAPAS[mat.resource_name]
				usado.uv1_scale = Vector3(.75,.75,.75)
				usado.albedo_color = usado.albedo_color.lightened(.21)
				superficies[mat.resource_name] = usado
			mesh.surface_set_material(i,superficies[mat.resource_name])
		piezas[str(objeto.name)] = mesh
	origen.free()

func asignar(tipo: String, lugar: Vector3, barrio: String, medidas: Dictionary) -> Dictionary:
	var id := "%s_%d_%d" % [tipo,roundi(lugar.x),roundi(lugar.z)]
	var semilla := id.hash()
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var lista: Array = USOS.get(tipo,VIVIENDAS)
	if barrio=="fabrica" and tipo=="tienda":
		lista = ["oficina"]
	var tema: String = lista[rng.randi_range(0,lista.size()-1)]
	var estado := 2 if tipo=="Prologo" else rng.randi_range(0,5)
	var inicio := rng.randi_range(0,111)
	# Son 112 soluciones por función y estado. Resolver colisiones antes del streaming.
	for i in 112:
		var n := (inicio+i)%112
		var clave := "%s/%d/%d" % [tema,estado,n]
		if not claves.has(clave):
			claves[clave] = id
			return {"tipo":tipo,"id":id,"base":lugar,"semilla":semilla,"tema":tema,
				"estado":estado,"plano":n%4,"paleta":floori(n/4.),"medidas":medidas,
				"clave":clave,"nivel":0,"grupo":null}
	push_error("Se agotaron los planos de "+tema)
	return {}

func acabado(i: int) -> ShaderMaterial:
	if not materiales.has(i):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/acabado_interior.gdshader")
		mat.set_shader_parameter("tono",Color(PISOS[i] if i<4 else PINTURAS[i-4]))
		mat.set_shader_parameter("acabado",i)
		mat.set_shader_parameter("desgaste",preload("res://texturas/mundo/pbr/hormigon_humedo_albedo_height.png"))
		materiales[i] = mat
	return materiales[i]

func solido(padre: StaticBody3D, centro: Vector3, tam: Vector3) -> void:
	var forma := CollisionShape3D.new()
	if not cajas_colision.has(tam):
		var caja := BoxShape3D.new()
		caja.size = tam
		cajas_colision[tam] = caja
	forma.shape = cajas_colision[tam]
	forma.position = centro
	padre.add_child(forma)

func panel(padre: StaticBody3D, centro: Vector3, tam: Vector3, color: int) -> void:
	var clave := Vector4(tam.x,tam.y,tam.z,color)
	if not mallas_panel.has(clave):
		var caja := BoxMesh.new()
		caja.size = tam
		caja.material = acabado(color)
		mallas_panel[clave] = caja
	var visual := MeshInstance3D.new()
	visual.position = centro
	visual.mesh = mallas_panel[clave]
	padre.add_child(visual)
	if color>=4:
		solido(padre,centro,tam)
	else:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func colocar(padre: StaticBody3D, nombre: String, x: float, z: float, giro: float, fisico: bool, y := .03):
	var visual := MeshInstance3D.new()
	visual.mesh = piezas[nombre]
	visual.name = nombre
	visual.rotation.y = giro
	visual.position = Vector3(x,y,z)
	visual.visibility_range_end = 265. if fisico else 147.
	visual.visibility_range_end_margin = 12.
	padre.add_child(visual)
	if fisico:
		var caja := visual.transform*visual.get_aabb()
		solido(padre,caja.get_center(),caja.size)
	else:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func montar(datos: Dictionary, completo: bool) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = datos.id
	raiz.position = datos.base
	for k in int(datos.medidas.plantas):
		var piso := StaticBody3D.new()
		piso.collision_layer = 1
		piso.name = "Planta%d" % k
		piso.position.y = k*datos.medidas.alto
		raiz.add_child(piso)
		montar_tabiques(piso,datos,k)
		piso.set_meta(&"tabiques",piso.get_child_count())
	if completo:
		amueblar(raiz,datos,true)
	return raiz

func amueblar(raiz: Node3D, datos: Dictionary, completo: bool) -> void:
	for k in raiz.get_child_count():
		var piso := raiz.get_child(k) as StaticBody3D
		if completo:
			montar_muebles(piso,datos,k)
		else:
			var tabiques: int = piso.get_meta(&"tabiques")
			for i in range(piso.get_child_count()-1,tabiques-1,-1):
				piso.get_child(i).free()

func montar_tabiques(piso: StaticBody3D, datos: Dictionary, k: int) -> void:
	var m: Dictionary = datos.medidas
	var w: float = m.w*.5-cotas.muro
	var d: float = m.d*.5-cotas.muro
	var torre: bool = m.plantas>1
	var layout: int = (datos.plano+k)%4
	var margen := maxf(cotas.paso*.5+.22,m.luz*.5+.14)
	var h: float = m.alto-.36
	var tinte: int = 4+(int(datos.paleta/4.)+k)%7
	var z_corte: float = [-.14,0.,.14,0.][layout]
	var corte := z_corte*d
	var porche: bool = datos.tipo=="Prologo" or datos.tipo.begins_with("Casa")
	if porche:
		corte = 0.
	# El tercio izquierdo se reserva a las escaleras, incluidos sus descansos.
	for lado in [-1,1]:
		if torre and lado<0:
			continue
		var longitud := w-margen
		if not porche and (layout!=3 or lado>0) and longitud>1.:
			panel(piso,Vector3(lado*(w+margen)*.5,h*.5,corte),Vector3(longitud,h,.29),tinte)
		elif porche:
			panel(piso,Vector3(lado*(w+margen)*.5,h*.5,.235),Vector3(longitud,h,.036),tinte)
		if not porche and longitud>5. and layout%2==0:
			panel(piso,Vector3(lado*(margen+.17),h*.5,corte-.95),Vector3(.32,h,1.56),tinte)

func montar_muebles(piso: StaticBody3D, datos: Dictionary, k: int) -> void:
	var m: Dictionary = datos.medidas
	var w: float = m.w*.5-cotas.muro
	var d: float = m.d*.5-cotas.muro
	var torre: bool = m.plantas>1
	var layout: int = (datos.plano+k)%4
	var margen := maxf(cotas.paso*.5+.22,m.luz*.5+.14)
	var porche: bool = datos.tipo=="Prologo" or datos.tipo.begins_with("Casa")
	var cortes := [-.14,0.,.14,0.]
	var corte: float = 0. if porche else cortes[layout]*d
	var inicio: float = -w+2*cotas.tramo+.24 if torre else -w
	panel(piso,Vector3((inicio+w)*.5,.013,0),Vector3(w-inicio,.024,2*d),datos.paleta%4)
	var rng := RandomNumberGenerator.new()
	rng.seed = datos.semilla+k*331
	var muebles: Array = AJUAR[datos.tema]
	var orden := rng.randi_range(0,muebles.size()-1) if k else 0
	var i := 0
	for lado in [-1,1] if layout<2 else [1,-1]:
		if torre and lado<0:
			continue
		for signo in [-1,1]:
			var fondo: float = d-signo*corte
			var z: float = corte+signo*fondo*.5
			var x: float = lado*(w-1.92)
			var nombre: String = muebles[(orden+i)%muebles.size()]
			i += 1
			var tam: Vector3 = piezas[nombre].get_aabb().size
			if tam.x>fondo-.91 or tam.z>w-margen-.52:
				nombre = "cajon" if signo<0 else "silla"
				tam = piezas[nombre].get_aabb().size
			x = lado*(w-tam.z*.5-.23)
			colocar(piso,nombre,x,z,-lado*PI*.5,true)
			if w-margen>8. and fondo>8.:
				var otro: String = muebles[(orden+i+1)%muebles.size()]
				colocar(piso,otro,lado*(margen+2.35),z,-lado*PI*.5,true)
			if w-margen>11. and fondo>8.:
				var resto: String = ["pale","cajon","viga","yeso"][i%4]
				colocar(piso,resto,lado*(w-6.32),z,signo*.12,resto=="cajon")
			if fondo>5.5 and w-margen>5.6 and w-margen<8.:
				var extra: String = DANOS[datos.estado][i%2]
				if extra=="saco" and fondo<7.6:
					extra = "cajon"
				colocar(piso,extra,lado*(margen+1.14),z,-lado*PI*.5,false)
	if datos.estado==2 and m.w>=18 and datos.tipo!="TallerElena":
		colocar(piso,"tablas",(m.w+m.luz)*.25,d-.13,0.,false,cotas.h*.53)
	if k==0 and (datos.tipo in ["Prologo","TallerElena","clinica"] or datos.tema=="saqueado"):
		# Una sola lámpara de emergencia por local, sin mapa de sombra.
		var luz := OmniLight3D.new()
		luz.position = Vector3(-w*.48,7.26,d*.49)
		luz.light_color = Color("ffe1ae") if datos.tema in ["refugio","taller"] else Color("b0ced7")
		luz.omni_range = 10.5
		luz.light_energy = 3.8
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 28.
		luz.distance_fade_length = 12.
		luz.shadow_enabled = false
		piso.add_child(luz)
		colocar(piso,"plafon",luz.position.x,luz.position.z,0.,false,7.72)
		var alto: float = m.alto-8.14+(1.98 if porche or datos.tipo in ["granja","pareada","estuco","ladrillo","cabana"] else 0.)
		for s in [-1,1]:
			var cable := MeshInstance3D.new()
			var hilo := BoxMesh.new()
			hilo.size = Vector3(.038,alto,.038)
			hilo.material = acabado(6)
			cable.mesh = hilo
			cable.position = Vector3(luz.position.x+s*.83,8.14+alto*.5,luz.position.z)
			cable.visibility_range_end = 48.
			piso.add_child(cable)
	if k==0 and datos.tipo in ["Prologo","TallerElena","bombeo"]:
		var pista := Marker3D.new()
		pista.name = {"Prologo":"Nadia","TallerElena":"Elena","bombeo":"Velazquez"}[datos.tipo]
		pista.position = Vector3(w-1.,cotas.h*.65,-d+1.)
		piso.add_child(pista)
