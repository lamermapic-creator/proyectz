shader_type spatial;
render_mode diffuse_burley;

instance uniform float semilla = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float irregular = sin(a * 7.0 + semilla) * 0.095 + cos(a * 13.0 - semilla) * 0.055;
	float r = length(p);
	float borde = 0.72 + irregular;
	ALPHA = 1.0 - smoothstep(borde - 0.04, borde + 0.06, r);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	float cavidad = 1.0 - smoothstep(0.23, 0.43 + irregular * 0.5, r);
	float tejido = 1.0 - smoothstep(0.47, 0.78, r);
	ALBEDO = mix(vec3(0.22, 0.014, 0.020), vec3(0.39, 0.055, 0.062), tejido);
	ALBEDO = mix(ALBEDO, vec3(0.018, 0.002, 0.004), cavidad);
	ROUGHNESS = mix(0.30, 0.53, cavidad);
	SPECULAR = 0.31 * (1.0 - cavidad);
}
