shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 sangre_oscura : source_color = vec4(0.22, 0.014, 0.024, 1.0);
uniform vec4 sangre_fina : source_color = vec4(0.43, 0.043, 0.057, 1.0);
instance uniform bool reguero = false;
varying float semilla;

void vertex() {
	semilla = dot(normalize(MODEL_MATRIX[0].xyz), vec3(5.13, 3.41, 7.16));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angulo = atan(p.y, p.x);
	float borde = 0.78 + 0.11 * sin(angulo * 3.0 + semilla)
		+ 0.061 * cos(angulo * 7.0 - semilla) + 0.032 * sin(angulo * 19.0 + 2.0 * semilla);
	float radio = length(p);
	float cobertura = 1.0 - smoothstep(borde - 0.065, borde + 0.018, radio);
	float espesor = 1.0 - smoothstep(borde - 0.38, borde, radio);
	if (reguero) {
		float perfil = 0.85 + sin(UV.y * 17.0 + semilla) * 0.085 + sin(UV.y * 43.0) * 0.035;
		float extremos = smoothstep(0.0, 0.11, UV.y) * (1.0 - smoothstep(0.83, 1.0, UV.y));
		cobertura = (1.0 - smoothstep(perfil - 0.18, perfil, abs(p.x))) * extremos;
		espesor = cobertura * (0.65 + 0.35 * (1.0 - abs(p.x)));
	}
	ALPHA = cobertura;
	ALPHA_SCISSOR_THRESHOLD = 0.32;
	float veta = sin(p.x * 17.0 + sin(p.y * 11.0 + semilla)) * 0.075;
	ALBEDO = mix(sangre_fina.rgb, sangre_oscura.rgb, clamp(espesor + veta, 0.0, 1.0));
	ROUGHNESS = mix(0.57, 0.27, espesor);
	SPECULAR = 0.35;
}
