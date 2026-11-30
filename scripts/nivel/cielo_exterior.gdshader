shader_type sky;

<<<<<<< HEAD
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
=======
uniform vec4 cenit : source_color = vec4(0.23, 0.39, 0.59, 1.0);
uniform vec4 horizonte : source_color = vec4(0.72, 0.71, 0.66, 1.0);
uniform vec4 nubes_sombra : source_color = vec4(0.40, 0.47, 0.56, 1.0);
uniform vec4 nubes_luz : source_color = vec4(0.96, 0.93, 0.87, 1.0);
uniform sampler3D ruido_nube : filter_linear, repeat_enable;

const float BASE_NUBE = 0.32;
const float TECHO_NUBE = 1.12;
const int PASOS = 30;

float densidad(vec3 p) {
	float altura = (p.y - BASE_NUBE) / (TECHO_NUBE - BASE_NUBE);
	float capa = smoothstep(0.0, 0.22, altura) * (1.0 - smoothstep(0.48, 1.0, altura));
	float cobertura = texture(ruido_nube, vec3(p.x * 0.17 + 0.44, 0.47, p.z * 0.17 + 0.18)).r;
	float masa = texture(ruido_nube, p * vec3(0.37, 0.31, 0.37) + vec3(0.22, 0.04, 0.64)).r;
	float detalle = texture(ruido_nube, p * 1.48 + vec3(0.63, 0.13, 0.74)).r;
	float cuerpo = cobertura * 0.50 + masa * 0.32 + detalle * 0.18;
	return smoothstep(0.47, 0.60, cuerpo) * capa;
>>>>>>> 84f766154e062d5e4dbee886a05f2c637f91b3ac
}

void sky() {
	float altura = clamp(EYEDIR.y, 0.0, 1.0);
<<<<<<< HEAD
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
=======
	vec3 color = mix(horizonte.rgb, cenit.rgb, pow(altura, 0.48));
	color *= mix(0.52, 1.0, smoothstep(-0.55, 0.04, EYEDIR.y));
	vec3 sol = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-0.55, 0.65, 0.32));
	float hacia_sol = max(dot(EYEDIR, sol), 0.0);
	float contraluz = pow(hacia_sol, 12.0);
	color += vec3(0.24, 0.15, 0.065) * contraluz;
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		color += LIGHT0_COLOR * 0.82 * smoothstep(0.9988, 0.9997, hacia_sol);
	}

	// Integra dispersion y extinción a través de una capa con espesor.
	if (altura > 0.065) {
		vec3 inicio = EYEDIR * (BASE_NUBE / altura);
		float profundidad = min((TECHO_NUBE - BASE_NUBE) / altura, 6.4);
		float visibilidad = smoothstep(0.065, 0.24, altura);
		int muestras = AT_CUBEMAP_PASS ? 8 : PASOS;
		float paso = profundidad / float(muestras);
		vec3 luz = vec3(0.0);
		float transmitancia = 1.0;
		for (int i = 0; i < PASOS; i++) {
			if (i >= muestras || transmitancia < 0.015) {
				break;
			}
			vec3 p = inicio + EYEDIR * (float(i) + 0.5) * paso;
			float d = densidad(p);
			if (d > 0.002) {
				float sombra = 0.0;
				if (!AT_CUBEMAP_PASS) {
					sombra = densidad(p + sol * 0.19) * 0.72 + densidad(p + sol * 0.43) * 0.28;
				}
				float directa = exp(-4.2 * sombra);
				vec3 dispersion = mix(nubes_sombra.rgb, nubes_luz.rgb, directa);
				dispersion += vec3(0.10, 0.072, 0.035) * contraluz * directa;
				float opacidad = 1.0 - exp(-6.8 * d * paso);
				luz += dispersion * opacidad * transmitancia;
				transmitancia *= 1.0 - opacidad;
			}
		}
		COLOR = mix(color, color * transmitancia + luz, visibilidad);
	} else {
		COLOR = color;
	}
>>>>>>> 84f766154e062d5e4dbee886a05f2c637f91b3ac
}
