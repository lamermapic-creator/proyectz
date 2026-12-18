shader_type spatial;
render_mode diffuse_burley, cull_disabled;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = mundo.xz;
	float onda = sin(p.x * 1.08 + p.y * .21 + TIME * .85);
	float rizo = sin(p.y * 1.76 - p.x * .43 - TIME * 1.1);
	float brillo = pow(max(0.0, onda * .57 + rizo * .43), 11.0);
	ALBEDO = mix(vec3(.042, .091, .103), vec3(.18, .26, .27), .32 + .31*onda + .21*rizo);
	ROUGHNESS = .21 + rizo * .055;
	METALLIC = .27;
	EMISSION = vec3(.12, .23, .24) * brillo * .24;
}
