shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D espesor : filter_linear, repeat_disable;
uniform vec2 origen;
uniform float secado = 0.0;

void fragment() {
	vec2 p = UV * 25.0 + origen;
	vec2 distorsion = vec2(sin(p.y * 3.4 + cos(p.x * 4.2)), cos(p.x * 3.7 + sin(p.y * 2.9)));
	float altura = texture(espesor, UV + 0.0048 * distorsion).r;
	float umbral = 0.082 + 0.012 * sin(12.0 * p.x + p.y) + 0.023 * secado;
	vec2 gradiente = vec2(dFdx(altura), dFdy(altura));
	if (altura < umbral) { discard; }
	float centro = smoothstep(0.065, 0.87, altura);
	vec3 color = mix(vec3(0.209,0.004,0.008), vec3(0.050,0.0009,0.003), centro);
	float seco = smoothstep(0.04, 1.0, secado * (1.55 - 0.55 * centro));
	ALBEDO = mix(color, vec3(0.045,0.008,0.006), seco);
	NORMAL = normalize(NORMAL + vec3(clamp(gradiente, vec2(-0.2), vec2(0.2)) * 0.32, 0.0));
	ROUGHNESS = mix(0.27 + 0.12 * (1.0 - centro), 0.85, seco);
	SPECULAR = mix(0.29, 0.12, seco);
}
