shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 sangre_oscura : source_color = vec4(0.26, 0.010, 0.023, 1.0);
uniform vec4 sangre_fina : source_color = vec4(0.54, 0.031, 0.046, 1.0);
instance uniform bool reguero = false;
instance uniform float forma = 0.0;
instance uniform float secado = 0.0;
varying float semilla;

void vertex() {
	semilla = dot(normalize(MODEL_MATRIX[0].xyz), vec3(5.13, 3.41, 7.16));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// La cola apunta en el sentido de la velocidad tangencial.
	p.x *= 1.0 + p.y * (0.08 + 0.36 * forma);
	float angulo = atan(p.y, p.x);
	float lobulos = 2.0 + floor(forma * 5.0);
	float borde = 0.68 + 0.12 * sin(angulo * lobulos + semilla)
		+ 0.063 * cos(angulo * (lobulos + 3.0) - semilla) + 0.035 * sin(angulo * 11.0 + 2.0 * semilla);
	float radio = length(p);
	float cobertura = 1.0 - smoothstep(borde - 0.065, borde + 0.018, radio);
	float espesor = 1.0 - smoothstep(borde - 0.38, borde, radio);
	if (reguero) {
		float perfil = 0.85 + sin(UV.y * 12.0 + semilla) * 0.05 + sin(UV.y * 28.0) * 0.015;
		float extremos = smoothstep(0.0, 0.11, UV.y) * (1.0 - smoothstep(0.83, 1.0, UV.y));
		cobertura = (1.0 - smoothstep(perfil - 0.18, perfil, abs(p.x))) * extremos;
		espesor = cobertura * (0.65 + 0.35 * (1.0 - abs(p.x)));
	} else if (radio > 0.64) {
		// Salpicaduras radiales recortadas en la misma superficie del charco.
		float sectores = 7.0 + floor(17.0 * forma);
		float sector = (angulo + semilla) * sectores / 6.283185;
		float id = mod(floor(sector), sectores);
		vec3 azar = fract(sin(id * vec3(73.73, 28.47, 54.1) + semilla) * 651.3);
		vec2 d = vec2((fract(sector) - 0.24 - azar.x * 0.52) * 0.31, radio - 0.71 - 0.21 * azar.y);
		d.y *= 0.74;
		float gota = 1.0 - smoothstep(0.013, 0.022 + azar.z * 0.060, length(d));
		cobertura = max(cobertura, gota);
		espesor = max(espesor, gota * 0.48);
	}
	// Cada película escribe su profundidad. Los solapes dejan de mezclar capas en el mismo píxel.
	if (cobertura < 0.49) {
		discard;
	}
	float veta = reguero ? 0.0 : sin(p.x * 17.0 + sin(p.y * 11.0 + semilla)) * 0.075;
	ALBEDO = mix(sangre_fina.rgb, sangre_oscura.rgb, clamp(espesor + veta, 0.0, 1.0));
	ALBEDO = mix(ALBEDO, vec3(0.045, 0.008, 0.006), secado);
	ROUGHNESS = mix(mix(0.57, 0.27, espesor), 0.85, secado);
	SPECULAR = 0.24;
}
