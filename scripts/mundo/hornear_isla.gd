extends SceneTree
## Ejecutar tras regenerar el terreno, con el editor cerrado.
func _initialize():
	hornear.call_deferred()

func hornear():
	var t := Terrain3D.new()
	root.add_child(Camera3D.new())
	t.free_editor_textures = false
	t.collision_mode = 0
	root.add_child(t)
	await process_frame
	var alturas := Image.new()
	if alturas.load_exr_from_buffer(FileAccess.get_file_as_bytes("res://texturas/mundo/isla_heightmap.exr")) != OK:
		quit(1)
		return
	var color := Image.new()
	if color.load_png_from_buffer(FileAccess.get_file_as_bytes("res://texturas/mundo/suelo.png")) != OK:
		quit(1)
		return
	if color.get_size() != alturas.get_size() or alturas.get_size() != Vector2i(2048,2048):
		quit(1)
		return
	alturas.convert(Image.FORMAT_RF)
	color.convert(Image.FORMAT_RGBA8)
	var zonas := Image.new()
	if zonas.load_png_from_buffer(FileAccess.get_file_as_bytes("res://texturas/mundo/mapa_mascaras.png")) != OK or zonas.get_size() != alturas.get_size():
		quit(1)
		return
	zonas.convert(Image.FORMAT_RGB8)
	var control := pintar(alturas.get_data().to_float32_array(), zonas.get_data(), color)
	var mapas: Array[Image] = [alturas,control,color]
	t.data.import_images(mapas,Vector3(-1024,0,-1024),0.0,1.0)
	print("Regiones ",t.data.get_region_count()," altura ",t.data.get_height(Vector3(-637,0,576)))
	if t.data.get_region_count()!=64 or not is_equal_approx(t.data.get_height(Vector3(-637,0,576)),6.0):
		quit(1)
		return
	t.data.save_directory("res://recursos/terrain_data")
	quit()


# El shader automático resuelve roca y musgo por pendiente. Pintar solo las
# excepciones. El mapa de color modula el albedo, su alfa controla la humedad.
func pintar(cotas: PackedFloat32Array, zonas: PackedByteArray, color: Image) -> Image:
	var ids := PackedInt32Array()
	ids.resize(cotas.size())
	var natural := Terrain3DUtil.enc_auto(true)
	var costa := Terrain3DUtil.enc_base(2) | Terrain3DUtil.enc_overlay(1)
	var asfalto := Terrain3DUtil.enc_base(3) | Terrain3DUtil.enc_overlay(1)
	var cantera := Terrain3DUtil.enc_base(0) | Terrain3DUtil.enc_overlay(2)
	var humedal := Terrain3DUtil.enc_base(4) | Terrain3DUtil.enc_overlay(2)
	var tonos := color.get_data()
	for i in cotas.size():
		var y := cotas[i]
		var x := i%2048-653
		var z := i/2048-701
		var pendiente := 0.
		if y<9. and i>=2048 and i<cotas.size()-2048 and i%2048 not in [0,2047]:
			pendiente = Vector2(cotas[i+1]-cotas[i-1],cotas[i+2048]-cotas[i-2048]).length()*.5
		if y < 4.5 and y > -4.0 and x*x+z*z<145*145:
			var limo := .38+.24*sin(.084*x+.039*z)+.21*cos(.113*z-.052*x)
			ids[i] = cantera | Terrain3DUtil.enc_blend(roundi(255*clampf(limo,0.,1.)))
		elif y<9. and pendiente>.32 and zonas[i*3]<52 and zonas[i*3+1]<52:
			# Mismo par roca/grava a ambos lados de la cota del mar.
			var ruido := .48*sin(x*.091+z*.16)+.35*cos(z*.061-x*.19)
			var roca := smoothstep(-1.8,7.9,y+ruido+minf(2.4,pendiente))
			ids[i] = cantera | Terrain3DUtil.enc_blend(roundi(255*(1.-roca)))
		elif y < 4.5 and y > -2.0 and zonas[3*i]<52 and zonas[3*i+1]<52 and (z>770 or abs(x-556)<157):
			var arena := .33+.21*sin(.052*x+.039*z)+.18*sin(.11*z-.06*x)
			ids[i] = humedal | Terrain3DUtil.enc_blend(roundi(255*clampf(arena,0.,1.)))
		elif y < 4.5:
			ids[i] = costa | Terrain3DUtil.enc_blend(roundi(255*smoothstep(3.0,4.5,y)))
		elif zonas[3*i] > 51:
			ids[i] = asfalto
		elif zonas[3*i+1] > 51:
			ids[i] = asfalto | Terrain3DUtil.enc_blend(74)
		else:
			ids[i] = natural
		var tono := clampi(209 + (tonos[i*4+1] >> 2),210,252)
		tonos[i*4] = tono
		tonos[i*4+1] = tono
		tonos[i*4+2] = tono
		tonos[i*4+3] = 118 if y < 4.5 else 128
	color.set_data(2048,2048,false,Image.FORMAT_RGBA8,tonos)
	return Image.create_from_data(2048,2048,false,Image.FORMAT_RF,ids.to_byte_array())
