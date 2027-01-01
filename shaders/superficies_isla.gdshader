shader_type spatial;
uniform sampler2D grano : filter_linear_mipmap, repeat_enable;
uniform vec4 tono : source_color;
uniform int tipo;
uniform sampler2D muro : filter_linear_mipmap,repeat_enable;
uniform sampler2D detalle_muro : filter_linear_mipmap,repeat_enable;
varying vec3 pos;
varying vec3 eje;

void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	eje = abs(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec2 p = eje.y>.7 ? pos.xz : vec2(eje.x>.7 ? pos.z : pos.x,pos.y);
	vec3 moteado = texture(grano,p*.014).rgb;
	float humedad = smoothstep(.29,.63,moteado.r+.13*sin(p.y*.4));
	float polvo = texture(grano,p*.23).g;
	float veta = texture(grano,p*vec2(.032,.003)).b;
	float detalle = 1.-smoothstep(.045,.35,fwidth(p.x)+fwidth(p.y));
	vec3 base = tono.rgb*(.73+.34*polvo+.26*veta);
	float metal = 0.;
	float rugoso = .84;
	if (tipo==4) {
		base = tono.rgb*(.63+.51*veta);
		rugoso = .13+.1*polvo;
		metal = .28;
	} else if (tipo>=5) {
		vec2 uv = UV * (tipo==5 ? .68 : .54);
		vec4 relieve = texture(detalle_muro,uv);
		vec3 mapa = texture(muro,uv).rgb;
		float oxido = smoothstep(.04,.18,mapa.r-mapa.b);
		base *= clamp(mapa.r * (tipo==5 ? 4.2 : 2.9),.42,1.6);
		if (tipo==6) {
			base = mix(base,vec3(.104,.041,.019),oxido*.74);
			metal = .54*(1.-oxido);
		}
		NORMAL_MAP = relieve.xyz;
		NORMAL_MAP_DEPTH = .81;
		rugoso = relieve.a+oxido*.19;
	} else if (tipo<=1) {
		vec2 uv = vec2(p.x,-p.y)*(tipo==1?.107:.083);
		vec3 color = texture(muro,uv).rgb;
		vec4 n = texture(detalle_muro,uv);
		base *= clamp(color/(tipo==1?vec3(.42,.32,.27):vec3(.455,.447,.424)),vec3(.42),vec3(1.45));
		rugoso = n.a;
		vec3 u = normalize(mat3(VIEW_MATRIX)*(eje.x>.7?vec3(0,0,1):vec3(1,0,0)));
		vec3 v = normalize(mat3(VIEW_MATRIX)*(eje.y>.7?vec3(0,0,1):vec3(0,1,0)));
		NORMAL = normalize(NORMAL+.46*(u*(n.x*2.-1.)+v*(n.y*2.-1.)));
	} else if (tipo==2) {
		float oxido = smoothstep(.36,.60,veta*.44+moteado.b*.56);
		base = mix(base,vec3(.105,.044,.023),oxido);
		metal = .71*(1.-oxido);
	} else if (tipo==3) {
		base *= .76+.36*polvo;
	}
	float suciedad = clamp(.52*humedad+.32*(1.-smoothstep(5.,10.,pos.y))+.2*moteado.g,0.,1.);
	ALBEDO = mix(base,base*vec3(.44,.52,.43),suciedad);
	METALLIC = metal;
	ROUGHNESS = tipo==4 ? rugoso : clamp(rugoso-.14*humedad-.11*metal+.09*(polvo-.5),.55,.96);
}
