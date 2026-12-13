shader_type sky;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
render_mode use_half_res_pass;
#endif

uniform vec4 cenit : source_color = vec4(0.23, 0.39, 0.59, 1.0);
uniform vec4 horizonte : source_color = vec4(0.72, 0.71, 0.66, 1.0);
uniform vec4 nubes_sombra : source_color = vec4(0.40, 0.47, 0.56, 1.0);
uniform vec4 nubes_luz : source_color = vec4(0.96, 0.93, 0.87, 1.0);
uniform sampler3D ruido_nube : filter_linear, repeat_enable;

const float BASE_NUBE = 0.32;
const float TECHO_NUBE = 1.12;
const int PASOS = 30;

float densidad(vec3 p, float detalle_visible) {
	// Rota la muestra respecto al suelo, para que la trama no se alinee con el horizonte.
	p.xz = mat2(vec2(0.8387, 0.5446), vec2(-0.5446, 0.8387)) * p.xz;
	float altura = (p.y - BASE_NUBE) / (TECHO_NUBE - BASE_NUBE);
	float capa = smoothstep(0.0, 0.22, altura) * (1.0 - smoothstep(0.48, 1.0, altura));
	float cobertura = texture(ruido_nube, vec3(p.x * 0.17 + 0.44, 0.47, p.z * 0.17 + 0.18)).r;
	float masa = texture(ruido_nube, p * vec3(0.37, 0.31, 0.37) + vec3(0.22, 0.04, 0.64)).r;
	float detalle = texture(ruido_nube, p * 1.48 + vec3(0.63, 0.13, 0.74)).r;
	float cuerpo = cobertura * 0.50 + masa * 0.32 + mix(0.50, detalle, detalle_visible) * 0.18;
	return smoothstep(0.47, 0.60, cuerpo) * capa;
}

void sky() {
	float altura = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 color = mix(horizonte.rgb, cenit.rgb, pow(altura, 0.48));
	color *= mix(0.52, 1.0, smoothstep(-0.55, 0.04, EYEDIR.y));
	vec3 sol = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-0.55, 0.65, 0.32));
	float hacia_sol = max(dot(EYEDIR, sol), 0.0);
	float contraluz = pow(hacia_sol, 12.0);
	color += vec3(0.24, 0.15, 0.065) * contraluz;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// OpenGL no implementa las pasadas de cielo a resolución reducida.
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		color += LIGHT0_COLOR * 0.82 * smoothstep(0.9988, 0.9997, hacia_sol);
	}
#else
	if (!AT_HALF_RES_PASS && !AT_CUBEMAP_PASS) {
		// Nubes suaves a media resolución y disco solar a resolución nativa.
		COLOR = HALF_RES_COLOR.rgb;
		if (LIGHT0_ENABLED) {
			COLOR += LIGHT0_COLOR * 0.82 * smoothstep(0.9988, 0.9997, hacia_sol) * HALF_RES_COLOR.a;
		}
	} else
#endif
	if (altura > 0.09) {
		vec3 inicio = EYEDIR * (BASE_NUBE / altura);
		float profundidad = min((TECHO_NUBE - BASE_NUBE) / altura, 6.4);
		float visibilidad = smoothstep(0.09, 0.28, altura);
		float detalle_visible = smoothstep(0.14, 0.44, altura);
		int muestras = AT_CUBEMAP_PASS ? 8 : PASOS;
		float paso = profundidad / float(muestras);
		vec3 luz = vec3(0.0);
		float transmitancia = 1.0;
		for (int i = 0; i < PASOS; i++) {
			if (i >= muestras || transmitancia < 0.015) {
				break;
			}
			vec3 p = inicio + EYEDIR * (float(i) + 0.5) * paso;
			float d = densidad(p, detalle_visible);
			if (d > 0.002) {
				float sombra = 0.0;
				if (!AT_CUBEMAP_PASS) {
					sombra = densidad(p + sol * 0.19, detalle_visible) * 0.72 + densidad(p + sol * 0.43, detalle_visible) * 0.28;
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
		ALPHA = mix(1.0, transmitancia, visibilidad);
	} else {
		COLOR = color;
		ALPHA = 1.0;
	}
}
