shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D escena : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D profundidad_escena : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 ondas[4];
uniform vec4 rastros[12];
uniform vec4 canal;
uniform float reloj = 0.0;
uniform int pasos_reflejo = 9;
uniform int rastros_activos = 0;
varying vec3 mundo;

float azar(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x),
		mix(azar(i + vec2(0.0, 1.0)), azar(i + 1.0), f.x), f.y);
}

vec3 reconstruir(vec2 uv, mat4 inversa) {
	float z = texture(profundidad_escena, uv).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		z = z * 2.0 - 1.0;
	#endif
	vec4 p = inversa * vec4(uv * 2.0 - 1.0, z, 1.0);
	return p.xyz / max(p.w, 0.00001);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	for (int i = 0; i < 4; i++) {
		vec4 o = ondas[i];
		VERTEX.y += o.z * sin(dot(o.xy, mundo.xz) - reloj * o.w);
	}
	mundo.y += VERTEX.y;
}

void fragment() {
	vec2 p = mundo.xz;
	vec2 inclinacion = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 o = ondas[i];
		inclinacion += o.xy * o.z * cos(dot(o.xy, p) - reloj * o.w);
	}

	// Ondas cortas desviadas por turbulencia. El filtro evita centelleo a distancia.
	vec2 remolino = vec2(ruido(p * 0.28), ruido(p * 0.33 + 17.0));
	vec2 fase = vec2(dot(p, vec2(8.8, 5.2)), dot(p, vec2(-15.7, 7.1))) + remolino * 5.5;
	fase += reloj * vec2(-5.4, 8.4);
	vec2 filtro = 1.0 - smoothstep(vec2(0.7), vec2(3.3), fwidth(fase));
	inclinacion += vec2(0.078, 0.041) * cos(fase.x) * filtro.x * (0.36 + 0.64 * remolino.x);
	inclinacion += vec2(0.034, -0.063) * cos(fase.y) * filtro.y * (0.36 + 0.64 * remolino.y);

	float espuma_rastro = 0.0;
	for (int i = 0; i < rastros_activos; i++) {
		vec4 evento = rastros[i];
		float edad = reloj - evento.z;
		if (edad > 0.0 && edad < 2.0 && evento.w > 0.0) {
			vec2 delta = p - evento.xy + vec2(-0.07, 0.98) * edad * 0.35;
			float radio2 = dot(delta, delta);
			float limite_rastro = edad * 2.8 + 1.75;
			if (radio2 > limite_rastro * limite_rastro) {
				continue;
			}
			float radio = sqrt(radio2);
			float distancia = radio - edad * 2.8;
			float frente = exp(-distancia * distancia * 1.8) * (1.0 - edad * 0.5) * evento.w;
			inclinacion += delta / max(radio, 0.08) * frente * sin(distancia * 9.0) * 0.36;
			espuma_rastro += pow(frente, 2.5) * 0.46;
		}
	}

	vec3 n_mundo = normalize(vec3(-inclinacion.x, 1.0, -inclinacion.y));
	vec3 n_vista = normalize(mat3(VIEW_MATRIX) * n_mundo);
	vec3 vista = normalize(-VERTEX);
	float fresnel = 0.025 + 0.975 * pow(1.0 - clamp(dot(n_vista, vista), 0.0, 1.0), 5.0);
	// La copia de pantalla contiene personajes y paredes. Un píxel de
	// agua solo puede refractar geometría situada por debajo de la superficie.
	vec3 proyectado = reconstruir(SCREEN_UV, INV_PROJECTION_MATRIX);
	float bajo_superficie = mundo.y - (INV_VIEW_MATRIX * vec4(proyectado, 1.0)).y;
	float borde_geometria = fwidth(proyectado.z);
	float continuidad = 1.0 - smoothstep(0.12, 1.0, borde_geometria);
	float profundidad = max(0.0, VERTEX.z - proyectado.z);
	vec2 refractada = SCREEN_UV;
	vec3 fondo = proyectado;
	float distorsion = min(profundidad * 0.009, 0.009) *
		smoothstep(0.08, 0.45, bajo_superficie) * continuidad;
	if (distorsion > 0.00015) {
		vec2 uv_muestra = clamp(SCREEN_UV + n_vista.xy * distorsion, vec2(0.002), vec2(0.998));
		vec3 muestra = reconstruir(uv_muestra, INV_PROJECTION_MATRIX);
		float profundidad_muestra = mundo.y - (INV_VIEW_MATRIX * vec4(muestra, 1.0)).y;
		float separacion = length(muestra - proyectado);
		if (profundidad_muestra > 0.08 && muestra.z < VERTEX.z - 0.06 &&
				separacion < 0.55 + profundidad * 0.07) {
			refractada = uv_muestra;
			fondo = muestra;
		}
	}
	float absorcion = min(length(fondo - VERTEX), 12.0);
	vec3 transmision = exp(-vec3(0.58, 0.38, 0.49) * absorcion);
	// Mipmaps y muestras bilineales vecinos a una silueta mezclan el color
	// del personaje en el agua aunque la prueba de profundidad sea válida.
	ivec2 tam = textureSize(escena, 0);
	ivec2 pixel = clamp(ivec2(refractada * vec2(tam)), ivec2(0), tam - 1);
	vec3 color_fondo = texelFetch(escena, pixel, 0).rgb;
	vec3 refraccion = color_fondo * transmision + vec3(0.032, 0.070, 0.053) * (1.0 - transmision);

	vec3 r = reflect(-vista, n_vista);
	vec3 exterior = normalize(mat3(INV_VIEW_MATRIX) * r);
	float horizonte = clamp(exterior.y, 0.0, 1.0);
	vec3 color_reflejo = mix(vec3(0.39, 0.47, 0.51), vec3(0.15, 0.27, 0.39), sqrt(horizonte));
	color_reflejo = mix(color_reflejo, vec3(0.56, 0.60, 0.61),
		smoothstep(0.46, 0.78, ruido(exterior.xz * 8.0 / (0.5 + horizonte))) * 0.55);
	if (pasos_reflejo > 0 && fresnel > 0.11 && exterior.y > 0.0 && bajo_superficie > 0.23 && continuidad > 0.6) {
		float anterior = 0.0;
		float distancia = 0.38;
		for (int paso = 0; paso < pasos_reflejo; paso++) {
			vec3 muestra = VERTEX + r * distancia;
			vec4 clip = PROJECTION_MATRIX * vec4(muestra, 1.0);
			vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
			if (clip.w <= 0.0 || any(lessThan(uv, vec2(0.003))) || any(greaterThan(uv, vec2(0.997)))) {
				break;
			}
			vec3 objeto = reconstruir(uv, INV_PROJECTION_MATRIX);
			float diferencia = objeto.z - muestra.z;
			float sobre_agua = (INV_VIEW_MATRIX * vec4(objeto, 1.0)).y - mundo.y;
			if (diferencia >= 0.0 && diferencia < 0.32 + (distancia - anterior) * 0.75 && sobre_agua > 0.08) {
				vec2 borde_uv = min(uv, 1.0 - uv);
				float borde = smoothstep(0.005, 0.10, min(borde_uv.x, borde_uv.y));
				color_reflejo = mix(color_reflejo, texture(escena, uv).rgb, borde * 0.87);
				break;
			}
			anterior = distancia;
			distancia *= 1.63;
		}
	}

	float destello = pow(max(dot(exterior, normalize(vec3(-0.77, 0.48, -0.41))), 0.0), 72.0);
	vec2 limite = canal.zw - abs(p - canal.xy);
	float orilla = (1.0 - smoothstep(0.12, 1.2, min(limite.x, limite.y))) *
		smoothstep(0.50, 0.79, ruido(p * vec2(1.8, 2.7) + vec2(0.0, reloj * 0.70)));
	// La espuma se deposita en el margen del cauce y en las estelas.
	float espuma = clamp(orilla * 0.45 + espuma_rastro, 0.0, 0.67);
	vec3 agua = mix(refraccion, color_reflejo, fresnel);
	agua += vec3(1.0, 0.77, 0.50) * destello * 0.33;
	ALBEDO = mix(agua, vec3(0.53, 0.61, 0.55), espuma);
}
