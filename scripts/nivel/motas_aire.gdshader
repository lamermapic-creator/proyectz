shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, specular_disabled;
uniform vec3 centro_agua;
uniform vec2 radio_agua;
varying float intensidad;

// Ruido de valor continuo. Cada remolino transporta a las motas vecinas.
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y) - 0.5;
}

bool bajo_agua(vec3 p) {
	return p.y < centro_agua.y + 0.09 && all(lessThan(abs(p.xz - centro_agua.xz), radio_agua));
}

void vertex() {
	vec3 origen = MODEL_MATRIX[3].xyz;
	float fase = INSTANCE_CUSTOM.x * 6.283185;
	vec3 centro = origen + vec3(0.32, -0.074, -0.13) * TIME;
	vec2 flujo = origen.xz * 0.22 + vec2(TIME * 0.21, origen.y * 0.17);
	centro.y += ruido(flujo) * 1.25 + 0.08 * sin(TIME + fase);
	centro.z += ruido(flujo.yx + 17.0) * 1.35;
	// Reaparecen fuera del radio visible. El cambio de cámara no arrastra el polvo.
	vec3 delta = mod(centro - CAMERA_POSITION_WORLD + 14.0, 28.0) - 14.0;
	float d = length(delta);
	intensidad = smoothstep(1.6, 4.0, d) * (1.0 - smoothstep(9.0, 13.9, d));
	if (bajo_agua(CAMERA_POSITION_WORLD) || bajo_agua(CAMERA_POSITION_WORLD + delta)) {
		intensidad = 0.0;
	}
	vec3 vista = mat3(VIEW_MATRIX) * delta;
	vista.xy += VERTEX.xy * mix(0.026, 0.073, INSTANCE_CUSTOM.y);
	VERTEX = vista;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float r = length(UV - vec2(0.5));
	ALBEDO = vec3(0.88, 0.81, 0.68);
	ROUGHNESS = 1.0;
	ALPHA = (1.0 - smoothstep(0.03, 0.5, r)) * intensidad * 0.37;
}
