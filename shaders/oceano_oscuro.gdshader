shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D profundidad : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D escena : hint_screen_texture, repeat_disable, filter_linear;
varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

// Suma analítica de las derivadas. No se desplaza la orilla ni la superficie física.
vec2 oleaje(vec2 p, float t) {
	vec2 a = vec2(.72,.45);
	vec2 b = vec2(-.42,.96);
	vec2 c = vec2(1.36,-.64);
	return a*cos(dot(p,a)+t)+.53*b*cos(dot(p,b)-1.24*t)+.26*c*cos(dot(p,c)+1.42*t);
}

float fondo(vec2 uv, mat4 inv) {
	float d = texture(profundidad,uv).r;
	vec4 v = inv*vec4(uv*2.-1.,d,1.);
	return -v.z/max(v.w,.00001);
}

void fragment() {
	float huella = max(length(dFdx(mundo)),length(dFdy(mundo)));
	float t = TIME*.53;
	mat2 giro = mat2(vec2(.155944,.987766),vec2(-.987766,.155944));
	mat2 sesgo = mat2(vec2(-.617273,.786749),vec2(-.786749,-.617273));
	vec2 dominio = giro*mundo;
	vec2 deriva = oleaje(dominio*.041,t*.21);
	// Desfasar los trenes de ondas antes de combinarlos. Evita máximos
	// especulares alineados cuando la cámara apunta hacia el sol.
	vec2 remolino = oleaje(sesgo*dominio*.173+deriva,-t*.61);
	vec2 larga = transpose(giro)*oleaje(dominio*.517+deriva*1.71+remolino*1.03,t)*(1.-smoothstep(.45,3.,huella));
	vec2 corta = transpose(sesgo)*oleaje(sesgo*mundo*2.71828+larga*.72+remolino+deriva,-t*1.64)*(1.-smoothstep(.08,.56,huella));
	float mar = smoothstep(590.,930.,length(mundo));
	vec2 pendiente = (.036*larga+.021*corta)*mix(.54,1.,mar);
	NORMAL = mat3(VIEW_MATRIX)*normalize(vec3(pendiente.x,1.,pendiente.y));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float vista = clamp(dot(NORMAL,VIEW),0.,1.);
	float espesor = max(0.,fondo(SCREEN_UV,INV_PROJECTION_MATRIX)+VERTEX.z);
	vec2 borde = min(SCREEN_UV,1.-SCREEN_UV);
	float seguro = smoothstep(.01,.08,min(borde.x,borde.y))*smoothstep(.13,.65,vista);
	vec2 uv = SCREEN_UV + NORMAL.xy*.027*seguro*smoothstep(.0,.75,espesor);
	float prueba = fondo(uv,INV_PROJECTION_MATRIX)+VERTEX.z;
	// Evita arrastrar la silueta del piloto o la ribera al agua.
	if (prueba<.04 || abs(prueba-espesor)>max(.4,.32*espesor)) { uv = SCREEN_UV; }
	float profundidad_vertical = espesor*max(.04,vista);
	vec3 tinte = mix(vec3(.009,.023,.016),vec3(.006,.025,.026),mar);
	vec3 transmision = .56*exp(-espesor*vec3(7.8,5.1,6.3));
	vec3 agua = mix(tinte,texture(escena,uv).rgb,transmision);
	float orilla = 1.-smoothstep(.02,.47,profundidad_vertical);
	float espuma = orilla*(1.-smoothstep(.1,.57,huella))*smoothstep(.32,1.16,corta.y+.38*larga.x+deriva.x*.51);
	float fresnel = .035+.965*pow(1.-vista,5.);
	ALBEDO = agua*(1.-orilla*.2)+vec3(.065,.063,.047)*espuma;
	EMISSION = vec3(.078,.101,.11)*fresnel*(FRONT_FACING?1.:.09);
	ROUGHNESS = .47+.037*deriva.x+.024*larga.y+espuma*.3;
	SPECULAR = FRONT_FACING?.23:.06;
}
