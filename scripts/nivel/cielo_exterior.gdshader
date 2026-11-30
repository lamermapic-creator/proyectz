shader_type sky;

uniform vec4 cenit : source_color = vec4(0.29, 0.43, 0.59, 1.0);
uniform vec4 horizonte : source_color = vec4(0.72, 0.71, 0.66, 1.0);
uniform vec4 nubes_sombra : source_color = vec4(0.49, 0.54, 0.59, 1.0);
uniform vec4 nubes_luz : source_color = vec4(0.89, 0.85, 0.76, 1.0);

float hash(vec2 celda) {
	return fract(sin(dot(celda, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	float altura = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 color = mix(horizonte.rgb, cenit.rgb, pow(altura, 0.55));
	color *= mix(0.52, 1.0, smoothstep(-0.55, 0.04, EYEDIR.y));
	float contraluz = 0.0;
	if (LIGHT0_ENABLED) {
		float hacia_sol = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		contraluz = pow(hacia_sol, 12.0);
		color += vec3(0.28, 0.16, 0.075) * contraluz;
		if (!AT_CUBEMAP_PASS) {
			color += LIGHT0_COLOR * 0.8 * smoothstep(0.9988, 0.9997, hacia_sol);
		}
	}
	vec2 deriva = EYEDIR.xz / max(0.14, EYEDIR.y + 0.23) * vec2(2.8, 4.2) + vec2(13.5, 3.0);
	float densidad = ruido(deriva) * 0.64 + ruido(deriva * 2.12) * 0.25 + ruido(deriva * 4.83) * 0.11;
	float nube = smoothstep(0.42, 0.67, densidad) * smoothstep(0.025, 0.26, altura);
	vec3 tinte_nube = mix(nubes_sombra.rgb, nubes_luz.rgb, clamp(densidad * 0.75 + contraluz * 0.32, 0.0, 1.0));
	COLOR = mix(color, tinte_nube, nube * 0.86);
}
