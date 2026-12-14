shader_type spatial;
render_mode depth_draw_never, shadows_disabled, specular_disabled;

void fragment() {
	float lado = abs(UV.x - 0.5);
	float borde = 1.0 - smoothstep(0.30, 0.5, lado);
	float dibujo = 0.83 + 0.17 * cos(lado * 48.0);
	ALBEDO = vec3(0.012, 0.011, 0.010);
	ROUGHNESS = 0.95;
	ALPHA = 0.65 * COLOR.a * borde * dibujo;
}
