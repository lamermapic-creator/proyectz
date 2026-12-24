shader_type spatial;
render_mode diffuse_burley;

// La trayectoria larga y los depósitos se calculan en GotaSangre.
// Esta fracción fina se atomiza en los primeros instantes del golpe.
instance uniform float edad = 0.0;
instance uniform float potencia = 1.0;
varying float matiz;

void vertex() {
	float t = edad;
	float vida = 0.16 + 0.10 * INSTANCE_CUSTOM.x;
	float k = clamp(t / vida, 0.0, 1.0);
	float radio = (0.015 + INSTANCE_CUSTOM.y * INSTANCE_CUSTOM.y * 0.041) * sqrt(potencia);
	float escala = radio * (1.0 - smoothstep(0.25, 1.0, k));
	VERTEX.xy *= mix(1.0, 0.42, VERTEX.z + 0.5);
	VERTEX *= vec3(escala, escala, escala * (1.0 + 2.1 * INSTANCE_CUSTOM.x * (1.0 - k)));
	float avance = (2.4 + 10.4 * INSTANCE_CUSTOM.z) * potencia * t / (1.0 + 2.3 * t);
	VERTEX.z -= avance + 0.08 + 0.17 * INSTANCE_CUSTOM.w;
	VERTEX -= transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 17.5 * t * t, 0.0);
	matiz = INSTANCE_CUSTOM.w;
}

void fragment() {
	ALBEDO = mix(vec3(0.095, 0.001, 0.003), vec3(0.48, 0.004, 0.011), matiz);
	ROUGHNESS = 0.38;
	SPECULAR = 0.19;
}
