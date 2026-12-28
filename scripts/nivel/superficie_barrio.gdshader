shader_type spatial;
render_mode diffuse_burley;
global uniform int capas_paralaje;
uniform vec4 color_base : source_color;
uniform int acabado = 0;
uniform sampler2D mapa_pbr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool usar_pbr = false;
uniform float metal_pbr = 0.0;
uniform bool escala_instancia = false;
varying vec3 mundo;
varying vec3 local;
varying vec3 hacia_camara;
varying vec3 normal_local;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float ruido(vec2 p) {
	vec2 i = floor(p), f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local = VERTEX;
	if (escala_instancia) { local *= vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); }
	// Los ejes normalizados eliminan la escala no uniforme de cada caja.
	mat3 ejes = mat3(normalize(MODELVIEW_MATRIX[0].xyz), normalize(MODELVIEW_MATRIX[1].xyz), normalize(MODELVIEW_MATRIX[2].xyz));
	hacia_camara = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * ejes;
	normal_local = NORMAL;
}
// Profundidad desde la cara superior. El mortero queda bajo los ladrillos.
float profundidad(vec2 p, vec2 dx, vec2 dy) {
	float altura = textureGrad(mapa_pbr, p * 0.215, dx * 0.215, dy * 0.215).g;
	if (acabado == 1 || acabado == 2 || acabado == 7) {
		vec2 paso = acabado == 1 ? vec2(1.55, 0.66) : vec2(acabado == 2 ? 4.0 : 1.56);
		vec2 celda = p / paso;
		if (acabado == 1) { celda.x += mod(floor(celda.y), 2.0) * 0.5; }
		vec2 borde = abs(fract(celda + 0.5) - 0.5) * paso;
		altura *= smoothstep(0.009, 0.046, min(borde.x, borde.y));
	}
	return 1.0 - altura;
}

vec2 paralaje(vec2 p, vec2 vista, float incidencia, float distancia) {
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float fuerza = (1.0 - smoothstep(9.0, 26.0, distancia)) * smoothstep(0.11, 0.32, incidencia);
	if (!usar_pbr || capas_paralaje == 0 || fuerza <= 0.0 || metal_pbr > 0.0) {
		return p;
	}
	float espesor = acabado == 1 ? 0.058 : 0.026;
	vec2 rayo = vista * (espesor * fuerza / max(incidencia, 0.22));
	int capas = max(3, int(mix(float(capas_paralaje), 3.0, incidencia)));
	float paso = 1.0 / float(capas);
	float anterior = profundidad(p, dx, dy);
	for (int i = 1; i <= capas; i++) {
		float z = float(i) * paso;
		float resto = profundidad(p - rayo * z, dx, dy) - z;
		if (resto <= 0.0) {
			float mezcla = anterior / max(anterior - resto, 0.00001);
			return p - rayo * (z - paso + paso * mezcla);
		}
		anterior = resto;
	}
	return p - rayo;
}

void fragment() {
	vec3 n = abs(normal_local);
	vec2 p = n.y > 0.7 ? local.xz : (n.x > 0.7 ? local.zy : local.xy);
	vec3 local_vista = normalize(hacia_camara);
	vec2 vista = n.y > 0.7 ? local_vista.xz : (n.x > 0.7 ? local_vista.zy : local_vista.xy);
	p = paralaje(p, vista, clamp(dot(NORMAL, VIEW), 0.0, 1.0), length(VERTEX));
	float grano = (ruido(p*6.0)-0.5) * (1.0-smoothstep(0.2,1.0,length(fwidth(p*6.0))));
	// Manchas en coordenadas de mundo para que las piezas vecinas compartan el desgaste.
	vec2 plano = mundo.xz + mundo.y * vec2(0.36, 0.81);
	float humedad = mix(ruido(plano * 0.16 + vec2(3.0, 9.0)), ruido(plano * 0.037), 0.34);
	float tono = 0.88 + humedad * 0.20 + grano * 0.16;
	float relieve = grano * 0.008;
	float rugosidad = 0.89;
	float mezcla_junta = 0.0;
	if (acabado == 5) {
		// Cuadrícula métrica de la zona de pruebas con juntas de hormigón.
		vec2 cuadricula = p * 0.31;
		vec2 borde = min(fract(cuadricula), 1.0 - fract(cuadricula));
		float junta = smoothstep(0.01, 0.024 + max(fwidth(cuadricula.x), fwidth(cuadricula.y)), min(borde.x, borde.y));
		tono *= mix(0.67, 0.89 + 0.22 * hash(floor(cuadricula)), junta);
		relieve += 0.012 * junta;
	} else if (acabado == 4) {
		// Las reparaciones y la humedad rompen la uniformidad de la calle.
		float mezcla = ruido(p * 0.12) * 0.71 + ruido(p * 0.43 + 4.0) * 0.29;
		float parche = smoothstep(0.49, 0.76, mezcla);
		float agua = smoothstep(0.57, 0.82, humedad * 0.67 + mezcla * 0.33);
		vec2 sesgo = vec2(p.x + p.y * 0.47, p.y - p.x * 0.47);
		float veta = ruido(sesgo * vec2(0.48, 0.18) + vec2(ruido(p * 0.8), 0.0) * 0.36);
		float contorno = abs(veta - 0.50);
		float grieta = (1.0 - smoothstep(0.009, 0.019 + fwidth(veta), contorno))
			* smoothstep(0.62, 0.87, ruido(p * 0.26 + 8.0));
		tono *= 0.99 - parche * 0.12 - grieta * 0.27 - agua * 0.13;
		relieve *= 0.48;
		rugosidad = mix(0.92, 0.61, agua);
	} else if (acabado > 0) {
		vec2 paso = vec2(5.8, 0.63);
		if (acabado == 1) { paso = vec2(1.55, 0.66); }
		if (acabado == 2) { paso = vec2(4.0, 4.0); }
		if (acabado == 6) { paso = vec2(0.89, 1.24); }
		if (acabado == 7) { paso = vec2(1.56, 1.56); }
		vec2 celda = p/paso;
		if (acabado != 2 && acabado != 7) { celda.x += mod(floor(celda.y),2.0)*0.5; }
		vec2 borde = min(fract(celda),1.0-fract(celda))*paso;
		float junta = smoothstep(0.012,0.04+max(fwidth(p.x),fwidth(p.y)),min(borde.x,borde.y));
		mezcla_junta = 1.0 - junta;
		float variacion = hash(floor(celda));
		tono *= mix(0.66, 0.88 + 0.25 * variacion, junta);
		relieve += junta * (0.013 + variacion * 0.014);
		if (acabado == 6) {
			float curva_teja = sin(fract(celda.x) * 3.14159);
			relieve += 0.045 * curva_teja * junta;
			tono *= 0.88 + 0.16 * curva_teja;
		}
		if (acabado == 7) {
			tono *= .91 + .16 * mod(floor(celda.x) + floor(celda.y), 2.0);
		}
		rugosidad = mix(0.91, 0.56, float(acabado == 3 || acabado == 7) * junta);
		if (acabado == 3) { tono += 0.14*(ruido(p*vec2(0.7,13.0))-0.5); }
	}
	if (usar_pbr) {
		vec2 uv = p * 0.215;
		vec3 pbr = texture(mapa_pbr, uv).rgb;
		if (acabado == 4 || acabado == 2) {
			// Otra orientación y escala disimulan la repetición en superficies extensas.
			vec2 segundo = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 0.57;
			pbr = mix(pbr, texture(mapa_pbr, segundo).rgb, 0.17 + 0.55 * humedad);
		}
		tono *= pbr.r * 1.10;
		relieve += (pbr.g - 0.5) * 0.022;
		float ajuste = acabado == 4 ? rugosidad - 0.92 : 0.0;
		rugosidad = mix(clamp(pbr.b + ajuste, 0.25, 1.0), 0.94, mezcla_junta);
		METALLIC = metal_pbr;
	}
	// Derivadas en espacio de vista para que juntas y grietas respondan al sol.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 tangente_x = cross(dy, NORMAL);
	vec3 tangente_y = cross(NORMAL, dx);
	float det = dot(dx, tangente_x);
	vec3 gradiente = tangente_x * dFdx(relieve) + tangente_y * dFdy(relieve);
	NORMAL = normalize(NORMAL - sign(det) * gradiente / max(abs(det), 0.00001));
	ALBEDO = color_base.rgb * tono;
	ROUGHNESS = rugosidad;
}
