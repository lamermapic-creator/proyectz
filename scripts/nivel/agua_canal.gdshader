shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://scripts/nivel/tinte_agua.gdshaderinc"

uniform sampler2D escena : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D profundidad_escena : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 ondas[4];
uniform sampler2D altura_local : repeat_disable, filter_linear;
uniform sampler2D altura_local_anterior : repeat_disable, filter_linear;
uniform float mezcla_altura_local = 1.0;
uniform vec4 rectangulo_local;
uniform float amplitud_ambiente = 1.0;
uniform vec4 rastros[8];
uniform vec4 estelas[22];
uniform vec4 perfiles_estela[22];
uniform int estelas_activas = 0;
uniform vec2 corriente = vec2(0.024, -0.34);
uniform vec4 canal;
uniform float reloj = 0.0;
uniform float vista_sumergida = 0.0;
uniform int pasos_reflejo = 9;
uniform int rastros_activos = 0;
uniform vec3 dir_luz = vec3(-0.77, 0.48, -0.41);
uniform vec3 color_destello = vec3(1.0, 0.77, 0.50);
uniform float fuerza_destello = 0.22;
uniform vec3 reflejo_bajo = vec3(0.39, 0.47, 0.51);
uniform vec3 reflejo_alto = vec3(0.15, 0.27, 0.39);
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

// Devuelve la pendiente XZ, la altura y la espuma. Cada tramo conserva el rumbo
// que tenía el cuerpo al pasar, incluso si después se detiene o gira.
vec4 estela_en(vec2 punto) {
	vec4 total = vec4(0.0);
	for (int i = 0; i < estelas_activas; i++) {
		vec4 paso = estelas[i];
		vec4 forma = perfiles_estela[i];
		float edad = max(reloj - paso.z, 0.0);
		bool vivo = forma.w < 0.0;
		float largo = abs(forma.w);
		float ancho = max(forma.z, 0.08);
		vec2 delta = punto - paso.xy - corriente * edad;
		float alcance = largo + ancho + edad * 1.4 + 1.8;
		if (edad > (vivo ? 0.63 : 2.45) || dot(delta, delta) > alcance * alcance) {
			continue;
		}
		vec2 dir = forma.xy;
		vec2 lado = vec2(-dir.y, dir.x);
		float atras = -dot(delta, dir);
		float lateral = dot(delta, lado);
		float signo = sign(lateral);
		float apertura = mix(0.29, 0.59, clamp(ancho * 1.18, 0.0, 1.0));
		float separacion = ancho * 0.62 + max(atras, 0.0) * apertura + edad * 0.94;
		float d = abs(lateral) - separacion;
		float ventana = smoothstep(-0.32 - edad * 0.3, 0.16, atras)
			* (1.0 - smoothstep(largo * 0.8, largo + 0.52 + edad * 0.36, atras));
		float perdida = vivo ? (1.0 - smoothstep(0.045, 0.63, edad)) : (1.0 - smoothstep(0.20, 2.45, edad));
		float ancho_onda = 0.23 + ancho * 0.32 + edad * 0.15;
		float k = 7.4 / (0.8 + ancho * 0.65 + edad * 0.24);
		float efecto = ventana * perdida * paso.w * exp(-0.58 * d * d / (ancho_onda * ancho_onda));
		vec2 gradiente = lado * signo + dir * apertura * step(0.0, atras);
		float altura = mix(0.038, 0.105, smoothstep(0.24, 0.84, paso.w));
		total.z += efecto * cos(k * d) * altura;
		total.xy -= gradiente * efecto * sin(k * d) * k * altura;
		float espuma = smoothstep(0.65, 0.95, cos(k * d)) * efecto;
		// El vadeo leve ondula la superficie. Solo la turbulencia fuerte deja espuma.
		total.w += espuma * smoothstep(0.72, 0.98, paso.w) * 0.17;

		if (vivo && atras < 0.4) {
			// Cresta delantera que acompaña al volumen que desplaza el agua.
			vec2 arco = vec2((atras + ancho * 0.25) * 1.25, lateral);
			float radio = length(arco);
			float huella = radio - (ancho + 0.20);
			float cresta = exp(-huella * huella * 28.0) *
				(1.0 - smoothstep(-0.20, 0.34, atras)) * perdida * paso.w * mix(0.044, 0.12, smoothstep(0.29, 0.88, paso.w));
			total.z += cresta;
			vec2 normal_arco = (-dir * arco.x * 1.25 + lado * arco.y) / max(radio, 0.08);
			total.xy -= normal_arco * huella * 56.0 * cresta;
			total.w += cresta * smoothstep(0.74, 0.98, paso.w) * 0.70;
		}
	}
	return total;
}

// Una entrada rápida crea primero una depresión y luego una cresta que se propaga.
vec4 impacto_en(vec2 punto) {
	vec4 total = vec4(0.0);
	for (int i = 0; i < rastros_activos; i++) {
		vec4 golpe = rastros[i];
		float edad = reloj - golpe.z;
		if (edad <= 0.0 || edad >= 2.0) {
			continue;
		}
		vec2 delta = punto - golpe.xy - corriente * edad;
		float limite = edad * 3.8 + 1.6;
		float radio2 = dot(delta, delta);
		if (radio2 > limite * limite) {
			continue;
		}
		float radio = sqrt(radio2);
		float distancia = radio - (0.22 + edad * 3.8);
		float inicio = smoothstep(0.0, 0.095, edad);
		float perdida = inicio * (1.0 - smoothstep(0.28, 2.0, edad)) * inversesqrt(1.0 + radio);
		float ancho = mix(0.18, 0.48, golpe.w) + edad * 0.09;
		float cresta = exp(-distancia * distancia / (ancho * ancho)) * perdida * golpe.w * 0.145;
		float hueco = exp(-radio2 * 3.9 - edad * 7.5) * inicio * golpe.w * 0.15;
		total.z += cresta - hueco;
		total.xy += (delta / max(radio, 0.08)) * (-2.0 * distancia * cresta / (ancho * ancho) + radio * 7.8 * hueco);
		total.w += hueco * smoothstep(0.55, 0.94, golpe.w) * 0.42;
	}
	return total;
}

float leer_altura(vec2 uv) {
	return mix(textureLod(altura_local_anterior, uv, 0.0).r,
		textureLod(altura_local, uv, 0.0).r, mezcla_altura_local);
}

vec2 uv_local(vec2 punto) {
	return (punto - rectangulo_local.xy) * rectangulo_local.z;
}

float altura_agua_local(vec2 p) {
	vec2 uv = uv_local(p);
	vec2 distancia = min(uv, 1.0 - uv);
	return leer_altura(uv) * smoothstep(0.0, 0.036, min(distancia.x, distancia.y));
}

vec3 pendiente_agua_local(vec2 p) {
	vec2 uv = uv_local(p);
	vec2 d = vec2(rectangulo_local.w * rectangulo_local.z, 0.0);
	vec2 centro = min(uv, 1.0 - uv);
	float margen = smoothstep(0.015, 0.045, min(centro.x, centro.y));
	if (margen <= 0.0) {
		return vec3(0.0);
	}
	float este = leer_altura(uv + d.xy);
	float oeste = leer_altura(uv - d.xy);
	float sur = leer_altura(uv + d.yx);
	float norte = leer_altura(uv - d.yx);
	vec2 pendiente = vec2(este - oeste, sur - norte) / (2.0 * rectangulo_local.w);
	// Curvatura positiva en las crestas, incluso cuando la pendiente se anula.
	float cresta = leer_altura(uv) - (este + oeste + sur + norte) * 0.25;
	return vec3(pendiente, cresta) * margen;
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	for (int i = 0; i < 4; i++) {
		vec4 o = ondas[i];
		VERTEX.y += o.z * sin(dot(o.xy, mundo.xz) - reloj * o.w);
	}
	VERTEX.y += clamp(estela_en(mundo.xz).z + impacto_en(mundo.xz).z + altura_agua_local(mundo.xz), -0.18, 0.18);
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
	vec2 deriva = p - corriente * reloj;
	vec2 remolino = vec2(ruido(deriva * 0.28), ruido(deriva * 0.33 + 17.0));
	vec2 fase = vec2(dot(p, vec2(5.3, 3.2)), dot(p, vec2(-8.4, 4.8))) + remolino * 4.75;
	fase += reloj * vec2(-2.45, 3.3);
	vec2 filtro = 1.0 - smoothstep(vec2(0.7), vec2(3.3), fwidth(fase));
	inclinacion += vec2(0.025, 0.015) * cos(fase.x) * filtro.x * (0.36 + 0.64 * remolino.x);
	inclinacion += vec2(0.010, -0.021) * cos(fase.y) * filtro.y * (0.36 + 0.64 * remolino.y);

	// Ondas capilares localizadas en las rachas de viento.
	float brisa = smoothstep(0.28, 0.86, remolino.y);
	vec2 fina = vec2(dot(p, vec2(14.1, 11.4)), dot(p, vec2(-19.0, 8.6)))
		+ remolino.yx * 11.0 - reloj * vec2(4.4, 5.2);
	vec2 detalle = cos(fina) * (1.0 - smoothstep(vec2(0.6), vec2(2.8), fwidth(fina)));
	inclinacion += brisa * (vec2(0.008, 0.007) * detalle.x + vec2(-0.006, 0.003) * detalle.y);

	inclinacion *= mix(0.52, 1.0, amplitud_ambiente);
	vec4 estela = estela_en(p);
	float difusion = 0.75 + ruido(deriva * 1.8) * 0.25;
	inclinacion += clamp(estela.xy * difusion, vec2(-0.49), vec2(0.49));
	float burbujas = smoothstep(0.46, 0.86, ruido(deriva * 8.3));
	float espuma_rastro = estela.w * burbujas;
	vec4 impacto = impacto_en(p);
	vec3 local = pendiente_agua_local(p);
	vec2 pendientes_pie = local.xy;
	// La espuma se fragmenta al romper una cresta fuerte. Una pisada
	// tranquila apenas altera el reflejo.
	float rotura = smoothstep(0.024, 0.095, local.z);
	espuma_rastro += rotura * burbujas * (0.065 + 0.085 * remolino.x);
	inclinacion += detalle * rotura * 0.035;
	// Una suma fuerte cambia la inclinación de forma gradual, sin cortar el
	// reflejo con un límite recto independiente en cada eje.
	inclinacion += impacto.xy / (1.0 + length(impacto.xy)) +
		pendientes_pie * (2.12 / (1.0 + 3.1 * length(pendientes_pie)));
	espuma_rastro += impacto.w * burbujas;

	vec3 n_mundo = normalize(vec3(-inclinacion.x, 1.0, -inclinacion.y));
	vec3 n_vista = normalize(mat3(VIEW_MATRIX) * n_mundo);
	vec3 vista = normalize(-VERTEX);
	float fresnel = 0.025 + 0.975 * pow(1.0 - clamp(dot(n_vista, vista), 0.0, 1.0), 5.0);
	// Una ola corta cambia su normal muy deprisa. Su reflejo combina
	// la incidencia media del plano y el relieve para evitar fogonazos.
	float agitacion = smoothstep(0.025, 0.15, length(pendientes_pie) + abs(local.z) + length(impacto.xy));
	float vista_plana = abs((mat3(INV_VIEW_MATRIX) * vista).y);
	float fresnel_plano = 0.025 + 0.975 * pow(clamp(1.0 - vista_plana, 0.0, 1.0), 5.0);
	fresnel = mix(fresnel, fresnel_plano, agitacion * 0.72);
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
	// La luz enfocada por la superficie alcanza sobre todo las zonas claras del lecho.
	vec3 fondo_mundo = (INV_VIEW_MATRIX * vec4(fondo, 1.0)).xyz;
	vec2 suelo = fondo_mundo.xz + inclinacion * absorcion * 6.0;
	vec2 fase_luz = vec2(dot(suelo, vec2(3.4, 2.7)), dot(suelo, vec2(-2.8, 3.9)));
	fase_luz += vec2(-1.5, 1.1) * reloj + remolino * 6.0;
	float concentracion = pow(0.5 + 0.5 * cos(sin(fase_luz.x) * 2.4 + fase_luz.y), 6.0);
	float detalle_luz = 1.0 - smoothstep(0.85, 3.0, length(fwidth(fase_luz)));
	float luz_fondo = smoothstep(0.09, 0.58, max(max(color_fondo.r, color_fondo.g), color_fondo.b));
	color_fondo *= 1.0 + concentracion * detalle_luz * luz_fondo * continuidad *
		smoothstep(0.15, 0.55, bajo_superficie) * exp(-absorcion * 0.24) * mix(0.08, 0.22, amplitud_ambiente);
	vec3 refraccion = color_fondo * transmision + color_canal(vec3(0.012, 0.038, 0.031)) * (1.0 - transmision);
	if (tintes_activos > 0 && vista_sumergida < 0.98) {
		vec3 fin = fondo_mundo;
		fin = mundo + normalize(fin - mundo + vec3(0.0, -0.0001, 0.0)) * absorcion;
		vec2 tinta = densidad_tinte(mundo, fin);
		refraccion = mix(refraccion, sangre_en_suspension(tinta), tinta.x * 0.92 * (1.0 - vista_sumergida));
	}

	vec3 r = reflect(-vista, n_vista);
	vec3 exterior = normalize(mat3(INV_VIEW_MATRIX) * r);
	float horizonte = clamp(exterior.y, 0.0, 1.0);
	vec3 color_reflejo = mix(reflejo_bajo, reflejo_alto, sqrt(horizonte));
	color_reflejo = mix(color_reflejo, vec3(0.56, 0.60, 0.61),
		smoothstep(0.46, 0.78, ruido(exterior.xz * 8.0 / (0.5 + horizonte))) * 0.55);
	if (vista_sumergida < 0.3 && pasos_reflejo > 0 && fresnel > 0.11 && exterior.y > 0.0 && bajo_superficie > 0.23 && continuidad > 0.6) {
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
				vec3 muestra_reflejo = texture(escena, uv).rgb;
				float pico = max(max(muestra_reflejo.r, muestra_reflejo.g), muestra_reflejo.b);
				muestra_reflejo /= 1.0 + max(pico - 0.55, 0.0) * agitacion * 1.8;
				color_reflejo = mix(color_reflejo, muestra_reflejo, borde * 0.87 * (1.0 - agitacion * 0.60));
				break;
			}
			anterior = distancia;
			distancia *= 1.63;
		}
	}

	float destello = pow(max(dot(exterior, normalize(dir_luz)), 0.0), 72.0);
	vec2 limite = canal.zw - abs(p - canal.xy);
	float orilla = (1.0 - smoothstep(0.12, 1.2, min(limite.x, limite.y))) *
		smoothstep(0.50, 0.79, ruido(p * vec2(1.8, 2.7) + vec2(0.0, reloj * 0.70)));
	// La espuma se deposita en el margen del cauce y en las estelas.
	float espuma = clamp(orilla * 0.29 + espuma_rastro, 0.0, 0.48);
	vec3 agua = mix(refraccion, color_reflejo, fresnel);
	agua += color_destello * destello * fuerza_destello * (1.0 - 0.86 * agitacion);
	float incidencia = max(0.0, dot(-n_vista, vista));
	// Reflexión interna fuera de la abertura por la que se ve el cielo.
	float ventana = smoothstep(0.645, 0.715, incidencia);
	float brillo_interno = clamp(0.53 + inclinacion.x * 1.8 + inclinacion.y, 0.12, 0.87);
	vec3 reflejo_interno = mix(vec3(0.008, 0.024, 0.019), vec3(0.025, 0.067, 0.058), brillo_interno);
	reflejo_interno = color_canal(reflejo_interno);
	// Comprimir el cielo HDR que se ve desde abajo para evitar manchas blancas.
	vec3 cielo_sumergido = color_fondo / (vec3(1.0) + max(color_fondo, vec3(0.0)));
	vec3 intravision = mix(reflejo_interno, cielo_sumergido * vec3(0.51, 0.69, 0.64), ventana * 0.74);
	ALBEDO = mix(mix(agua, vec3(0.53, 0.61, 0.55), espuma), intravision, vista_sumergida);
}
