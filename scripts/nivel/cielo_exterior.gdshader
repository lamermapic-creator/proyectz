shader_type sky;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
render_mode use_half_res_pass;
#endif

uniform vec4 cenit : source_color = vec4(0.23, 0.39, 0.59, 1.0);
uniform vec4 horizonte : source_color = vec4(0.72, 0.71, 0.66, 1.0);
uniform vec4 nubes_sombra : source_color = vec4(0.40, 0.47, 0.56, 1.0);
uniform vec4 nubes_luz : source_color = vec4(0.96, 0.93, 0.87, 1.0);
uniform sampler3D ruido_nube : filter_linear, repeat_enable;
uniform float usar_ciclo = 0.0;
uniform vec3 dir_sol = vec3(-0.772, 0.485, -0.411);
uniform vec3 dir_luna = vec3(0.35, 0.72, 0.60);
uniform float fase_lunar = 0.5;
uniform float ciclo_noche = 0.0;
uniform float ciclo_estrellas = 0.0;
uniform float luz_lunar = 1.0;

const float BASE_NUBE = 0.32;
const float TECHO_NUBE = 1.12;
const int PASOS = 30;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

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

vec3 direccion_sol_actual() {
	if (usar_ciclo > 0.5) {
		return normalize(dir_sol);
	}
	return LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-0.55, 0.65, 0.32));
}

vec3 campo_estelar(vec3 dir, float tiempo) {
	vec3 color = vec3(0.0);
	for (int capa = 0; capa < 2; capa++) {
		float escala = capa == 0 ? 54.0 : 92.0;
		vec3 p = dir * escala;
		vec3 celda = floor(p);
		float presencia = hash13(celda + vec3(float(capa) * 17.1, 3.7, 9.2));
		float umbral = capa == 0 ? 0.948 : 0.972;
		if (presencia < umbral) {
			continue;
		}
		vec3 jitter = vec3(
			hash13(celda + vec3(1.7, 8.3, 2.9)),
			hash13(celda + vec3(4.1, 0.6, 7.4)),
			hash13(celda + vec3(6.8, 5.2, 1.3))
		) - 0.5;
		vec3 local = fract(p) - 0.5 - jitter * 0.42;
		float dist = length(local);
		float radio = mix(0.16, 0.30, hash13(celda + vec3(2.2, 9.1, 4.4)));
		float nucleo = smoothstep(radio, radio * 0.12, dist);
		if (nucleo <= 0.0) {
			continue;
		}
		float magnitud = pow(hash13(celda + vec3(8.8, 1.4, 6.6)), 1.35);
		float temp = hash13(celda + vec3(0.4, 7.7, 3.3));
		vec3 tinte = mix(vec3(0.74, 0.82, 1.0), vec3(1.0, 0.88, 0.72), temp);
		float fase = hash13(celda + vec3(5.5, 2.2, 8.8)) * 40.0;
		float centelleo = 0.90 + 0.10 * sin(tiempo * mix(1.1, 2.4, magnitud) + fase);
		color += tinte * nucleo * mix(0.42, 1.35, magnitud) * centelleo;
	}
	return color;
}

vec3 disco_lunar(vec3 dir, vec3 luna, vec3 sol, float noche) {
	float hacia = dot(dir, luna);
	float borde = 0.99948;
	float disco = smoothstep(borde, 0.99984, hacia);
	float halo = pow(max(hacia, 0.0), 280.0) * 0.10 * noche;
	vec3 color = vec3(0.76, 0.80, 0.88) * halo;
	if (disco <= 0.001 || luna.y < -0.08) {
		return color * smoothstep(-0.10, 0.02, luna.y);
	}
	vec3 eje_x = normalize(cross(abs(luna.y) > 0.92 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), luna));
	vec3 eje_y = cross(luna, eje_x);
	float radio = sqrt(max(1.0 - borde * borde, 0.0000001));
	vec2 uv = vec2(dot(dir, eje_x), dot(dir, eje_y)) / radio;
	float r2 = clamp(dot(uv, uv), 0.0, 1.0);
	float z = sqrt(max(1.0 - r2, 0.0));
	vec3 normal = normalize(eje_x * uv.x + eje_y * uv.y - luna * z);
	float ndl = dot(normal, sol);
	// El terminador es el mismo a ambos lados: menguante y creciente comparten brillo y nitidez.
	float terminador = smoothstep(-0.028, 0.062, ndl);
	float maria = hash13(normal * 6.2) * 0.50 + hash13(normal * 13.5 + 3.1) * 0.32 + hash13(normal * 27.0) * 0.18;
	float relieve = mix(0.62, 1.12, smoothstep(0.30, 0.74, maria));
	float limbo = mix(0.74, 1.0, z);
	vec3 albedo = vec3(0.90, 0.91, 0.87) * relieve * limbo;
	vec3 iluminada = albedo * mix(0.05, 1.16, terminador);
	vec3 cenicienta = albedo * vec3(0.12, 0.14, 0.18) * (1.0 - terminador) * 0.55;
	color += (iluminada + cenicienta) * disco * 1.28;
	return color * smoothstep(-0.10, 0.04, luna.y);
}

float velo_lunar(float cubre) {
	// Una nube fina sigue tapando las estrellas; el disco lunar conserva brillo y borde hasta que la nube es opaca.
	return smoothstep(0.008, 0.065, cubre);
}

vec3 disco_solar(vec3 dir, vec3 sol, vec3 color_luz) {
	float hacia = max(dot(dir, sol), 0.0);
	float visible = smoothstep(-0.06, 0.04, sol.y);
	return color_luz * 0.82 * smoothstep(0.9988, 0.9997, hacia) * visible;
}

void sky() {
	float altura = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 color = mix(horizonte.rgb, cenit.rgb, pow(altura, 0.48));
	color *= mix(0.52, 1.0, smoothstep(-0.55, 0.04, EYEDIR.y));
	vec3 sol = direccion_sol_actual();
	vec3 luna = normalize(dir_luna);
	float hacia_sol = max(dot(EYEDIR, sol), 0.0);
	float contraluz = pow(hacia_sol, 12.0) * (1.0 - ciclo_noche * 0.82);
	color += vec3(0.24, 0.15, 0.065) * contraluz;
	float hacia_luna = max(dot(EYEDIR, luna), 0.0);
	color += vec3(0.10, 0.12, 0.16) * pow(hacia_luna, 18.0) * ciclo_noche * mix(0.25, 1.0, luz_lunar);
	vec3 luz_nubes = mix(sol, luna, smoothstep(0.35, 0.85, ciclo_noche));
	float cubre_cielo = 1.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!AT_CUBEMAP_PASS) {
		color += disco_solar(EYEDIR, sol, LIGHT0_ENABLED ? LIGHT0_COLOR.rgb : vec3(1.0, 0.92, 0.78));
	}
#else
	if (!AT_HALF_RES_PASS && !AT_CUBEMAP_PASS) {
		COLOR = HALF_RES_COLOR.rgb;
		float cubre = HALF_RES_COLOR.a;
		COLOR += disco_solar(EYEDIR, sol, LIGHT0_ENABLED ? LIGHT0_COLOR.rgb : vec3(1.0, 0.92, 0.78)) * cubre;
		if (usar_ciclo > 0.5) {
			COLOR += disco_lunar(EYEDIR, luna, sol, ciclo_noche) * ciclo_noche * velo_lunar(cubre);
			float horizonte_estrellas = smoothstep(0.02, 0.16, EYEDIR.y);
			float cerca_luna = 1.0 - smoothstep(0.0, 0.18, 1.0 - hacia_luna) * mix(0.15, 0.55, luz_lunar);
			COLOR += campo_estelar(EYEDIR, TIME) * ciclo_estrellas * horizonte_estrellas * cerca_luna * cubre;
		}
		ALPHA = 1.0;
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
					sombra = densidad(p + luz_nubes * 0.19, detalle_visible) * 0.72 + densidad(p + luz_nubes * 0.43, detalle_visible) * 0.28;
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
		cubre_cielo = mix(1.0, transmitancia, visibilidad);
	} else {
		COLOR = color;
		ALPHA = 1.0;
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// La luna se suma después de las nubes para que el disco no se lave dentro de la nube.
	if (!AT_CUBEMAP_PASS && usar_ciclo > 0.5) {
		COLOR += disco_lunar(EYEDIR, luna, sol, ciclo_noche) * ciclo_noche * velo_lunar(cubre_cielo);
		float horizonte_estrellas = smoothstep(0.02, 0.16, EYEDIR.y);
		float cerca_luna = 1.0 - smoothstep(0.0, 0.18, 1.0 - hacia_luna) * mix(0.15, 0.55, luz_lunar);
		COLOR += campo_estelar(EYEDIR, TIME) * ciclo_estrellas * horizonte_estrellas * cerca_luna * cubre_cielo;
	}
#endif
}
