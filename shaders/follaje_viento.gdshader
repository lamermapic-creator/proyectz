shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D hojas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap;
uniform float fuerza = .09;
uniform float altura = 1.3;
uniform vec3 tinte = vec3(1.);
uniform bool agujas = false;
void vertex(){
	vec3 p = MODEL_MATRIX[3].xyz;
	float t = TIME*1.55+dot(p.xz,vec2(.13,.18))+VERTEX.y*.41;
	float peso = smoothstep(0., altura, VERTEX.y);
	VERTEX.xz += vec2(sin(t)+.31*sin(2.6*t),cos(t*.81)) * fuerza * peso;
}
void fragment(){
	vec4 hoja = texture(hojas,UV);
	ALPHA = hoja.a;
	ALPHA_SCISSOR_THRESHOLD = .37;
	ALBEDO = hoja.rgb*tinte;
	if(!FRONT_FACING){NORMAL = -NORMAL;}
	if(agujas){NORMAL_MAP=texture(relieve,UV).xyz; NORMAL_MAP_DEPTH=.36;}
	ROUGHNESS=.88;
	BACKLIGHT=ALBEDO*.16;
}
