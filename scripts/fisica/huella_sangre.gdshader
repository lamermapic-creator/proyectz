shader_type spatial;
uniform bool rueda = false;
instance uniform float intensidad = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float desgaste = fract(sin(dot(floor(UV * vec2(19.0, 36.0)), vec2(12.9898,78.233))) * 43758.545);
	float borde = abs(p.x);
	if (rueda) {
		borde += smoothstep(0.55, 0.62, fract(UV.y * 3.0 + abs(p.x) * 0.5)) * 0.55;
	} else {
		vec2 punta = (p - vec2(0.0, -0.36)) / vec2(0.90, 0.61);
		vec2 talon = (p - vec2(0.0, 0.62)) / vec2(0.74, 0.33);
		borde = min(length(punta), length(talon));
		borde += 0.5 * step(0.74, fract(UV.y * 10.0 + 0.3 * abs(p.x)));
	}
	if (borde > 0.99 || desgaste > 0.15 + intensidad - 0.24 * borde) { discard; }
	ALBEDO = vec3(0.104, 0.003, 0.006) * (0.63 + desgaste * 0.66);
	ROUGHNESS = 0.71 - 0.25 * intensidad;
}
