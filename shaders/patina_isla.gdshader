shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D manchas : filter_linear_mipmap, repeat_enable;
varying vec3 mundo;
varying vec3 eje;
void vertex() {
	mundo = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	eje = abs(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec2 p = eje.y>.72 ? mundo.xz : vec2(eje.x>.7 ? mundo.z : mundo.x,-mundo.y);
	vec3 humedad = texture(manchas,p*.09).rgb;
	float oxido = smoothstep(.43,.69,texture(manchas,p*vec2(.31,.052)).r);
	vec3 base = COLOR.rgb * clamp(humedad*1.77+.19,vec3(.51),vec3(1.35));
	ALBEDO = mix(base,base*vec3(.63,.46,.32),oxido);
	ROUGHNESS = clamp(.95-.26*humedad.r,.65,.94);
	SPECULAR = .26;
}
