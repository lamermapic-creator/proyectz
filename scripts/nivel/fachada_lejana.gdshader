shader_type spatial;

// UV en studs desde el borde inferior. UV2 guarda el paso y la última planta.
void fragment() {
	float columna = floor(UV.x / UV2.x);
	float fila = floor((UV.y - 2.0) / 6.0);
	float x = abs(UV.x / UV2.x - columna - 0.5);
	float y = UV.y - 5.0 - 6.0 * fila;
	bool marco = mod(columna, 3.0) == 1.0 && x * UV2.x < 0.075;
	bool repisa = (fila < 2.0 || mod(columna, 3.0) == 0.0)
		&& abs(y + 1.68) < 0.115 && x < 0.39;
	if (fila < 0.0 || fila >= UV2.y || (!repisa && (x > 0.33 || abs(y) > 1.57))) {
		discard;
	}
	ALBEDO = repisa ? vec3(0.45, 0.39, 0.28) : (marco ? vec3(0.125, 0.162, 0.175) : vec3(0.019, 0.054, 0.091));
	ROUGHNESS = repisa || marco ? 0.8 : 0.24;
}
