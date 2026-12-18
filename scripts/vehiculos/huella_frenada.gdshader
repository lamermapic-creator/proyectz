shader_type spatial;
render_mode depth_draw_never, shadows_disabled, specular_disabled;

uniform float reloj;
varying float deposito;
varying vec3 posicion;

void vertex() {
	deposito = INSTANCE_CUSTOM.x * (1.0 - smoothstep(5.0, 14.0, reloj - INSTANCE_CUSTOM.y));
	posicion = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lado = abs(UV.x - 0.5);
	float borde = 1.0 - smoothstep(0.22, 0.5, lado);
	float dibujo = 0.81 + 0.19 * cos(lado * 48.0);
	// Grano anclado al pavimento, continuo entre tramos.
	vec2 celda = floor(posicion.xz * 32.0);
	float grano = fract(52.982 * fract(dot(celda, vec2(0.06711, 0.00584))));
	ALBEDO = vec3(0.019, 0.017, 0.015);
	ROUGHNESS = 0.95;
	ALPHA = deposito * borde * dibujo * (0.39 + 0.24 * grano);
}
