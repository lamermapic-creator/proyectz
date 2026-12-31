shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec2 mundo;
float ola(vec2 p, float t) {
	return sin(dot(p, vec2(.83,.45)) + t) * .52
		+ sin(dot(p, vec2(-1.25,1.9)) + t*1.31) * .29
		+ sin(dot(p, vec2(4.0,2.3)) - t*2.2) * .13
		+ sin(dot(p, vec2(-7.1,5.6)) + t*3.2) * .06;
}
void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	float t = TIME*.68;
	// Filtrar las ondas que ocupan menos de un píxel en la cámara aérea.
	float huella = max(length(dFdx(mundo)),length(dFdy(mundo)));
	float detalle = 1.0-smoothstep(.12,1.4,huella);
	float altura = ola(mundo,t);
	vec2 grad = vec2(ola(mundo+vec2(.04,0.),t),ola(mundo+vec2(0.,.04),t))-altura;
	grad *= detalle;
	altura = mix(ola(mundo*.022,t*.12)*.28,altura,detalle);
	float mar = smoothstep(610.,930.,length(mundo));
	vec3 n = normalize(vec3(-grad.x,1.,-grad.y));
	NORMAL = mat3(VIEW_MATRIX) * n;
	float borde = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	ALBEDO = mix(vec3(.037,.055,.046), vec3(.014,.046,.056),mar)
		* (1.+.15*altura)+vec3(.085,.11,.12)*borde;
	ROUGHNESS = .29+.065*altura;
	SPECULAR = .52;
}
