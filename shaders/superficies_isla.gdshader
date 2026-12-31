shader_type spatial;
uniform sampler2D grano : filter_linear_mipmap, repeat_enable;
uniform vec4 tono : source_color;
uniform int tipo;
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
	if (tipo==1) {
		vec2 bloque = p*vec2(1.2,2.8);
		bloque.x += .5*mod(floor(bloque.y),2.);
		vec2 junta = abs(fract(bloque)-.5);
		base = mix(base,vec3(.092,.088,.075),detalle*smoothstep(.42,.49,max(junta.x,junta.y)));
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
	ROUGHNESS = clamp(.88-.39*humedad-.2*metal+.09*(polvo-.5),.24,.96);
}
