shader_type spatial;
render_mode diffuse_burley;

// Orden compartido con ParticulasLiquidas.Patron.
instance uniform int patron = 0;
instance uniform float edad = 0.0;
instance uniform float potencia = 1.0;
instance uniform float semilla = 0.0;
instance uniform float duracion = 0.5;
instance uniform float apertura = 0.8;
instance uniform float densidad = 1.0;
instance uniform vec4 cauce;
instance uniform float nivel;
varying float matiz;

// El MultiMesh guarda ruido base. Cada golpe redistribuye los grupos,
// el instante de salida, el ángulo, la sección y la velocidad.
void vertex() {
	vec4 r = fract(INSTANCE_CUSTOM + semilla * vec4(17.13, 31.27, 9.7, 13.41));
	float familia = fract(r.x + r.z * 7.23);
	bool hilo = familia < (patron == 2 ? 0.62 : (patron == 3 ? 0.08 : 0.31));
	bool niebla = familia > (patron == 1 ? 0.49 : 0.73);
	float ramas = 3.0 + floor(semilla * 5.0);
	float rama = floor(r.y * ramas);
	float azar = fract((rama + semilla * 3.1) * 0.618034);
	float retraso = hilo ? r.z * 0.155 : r.z * (niebla ? 0.055 : 0.092);
	if (patron == 2) {
		retraso = 0.018 + r.x * 0.145;
	}
	float t = max(0.0, edad - retraso);
	float vida = (duracion - retraso) * mix(0.55, 1.0, r.w);
	float k = clamp(t / vida, 0.0, 1.0);
	float angulo = hilo ? rama * 2.39996 + 1.4 * r.z + 0.16 * r.w : 6.283185 * r.x;
	float cono = hilo ? 0.08 + azar * 0.75 + 0.085 * r.x : sqrt(r.y) * (niebla ? 2.45 : 1.55);
	vec2 lateral = vec2(cos(angulo), sin(angulo)) * apertura * cono;
	lateral.y *= 0.33 + 0.84 * semilla;
	// Cono estrecho de entrada, arco de hoja, gotas pesadas o arrastre de rueda.
	if (patron == 1) {
		lateral *= niebla ? 1.05 : 0.28 + 0.27 * semilla;
	} else if (patron == 2) {
		lateral = vec2((r.x - 0.28) * 3.3, lateral.y * 0.17 + 0.38 * sin(r.x * 3.14159));
	} else if (patron == 3) {
		lateral = lateral * vec2(1.65, 0.64) + vec2(0.0, -0.50);
	} else if (patron == 4) {
		lateral = vec2(lateral.x * 1.15, abs(lateral.y) * 0.62);
	}
	vec3 eje = normalize(vec3(lateral, -1.0));
	float impulso = hilo ? 9.0 + azar * 7.0 + 1.5 * r.x : 3.2 + r.w * 12.8;
	if (patron == 3) {
		impulso *= 0.52;
	} else if (patron == 1 && !niebla) {
		impulso *= 1.22;
	}
	float freno = niebla ? 4.0 : 1.15;
	float arrastre = 1.0 / (1.0 + t * freno);
	vec3 velocidad = eje * impulso * potencia;
	vec3 gravedad = transpose(mat3(MODEL_MATRIX)) * vec3(0.0, -35.0, 0.0);
	vec3 centro = eje * 0.065 + velocidad * t * arrastre + gravedad * (0.5 * t * t);
	vec3 frente = normalize(velocidad * arrastre * arrastre + gravedad * t);
	vec3 lado = normalize(cross(frente, abs(frente.y) < 0.98 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	mat3 giro = mat3(lado, cross(frente, lado), frente);
	float ancho = niebla ? 0.012 + 0.024 * r.y : 0.032 + 0.061 * r.x * r.x;
	ancho *= patron == 3 ? 1.44 : (patron == 1 ? 0.81 : 1.0);
	float escala = ancho * sqrt(potencia) * (1.0 - smoothstep(0.47, 1.0, k));
	float largo = hilo ? mix(6.2, 1.3, smoothstep(0.05, 0.65, k)) : 1.0 + 1.9 * r.w * (1.0 - k);
	if (edad < retraso || fract(r.x * 9.1 + r.y) > densidad) {
		escala = 0.0;
	}
	// El aerosol se apaga en la lámina. Solo las gotas físicas aportan tinte.
	vec3 mundo = (MODEL_MATRIX * vec4(centro, 1.0)).xyz;
	if (all(lessThan(abs(mundo.xz - cauce.xy), cauce.zw))) {
		escala *= smoothstep(0.015, 0.14, mundo.y - nivel);
	}
	VERTEX.xy *= 0.82 + VERTEX.z * 0.36;
	VERTEX = centro + giro * (VERTEX * vec3(escala, escala, escala * largo));
	NORMAL = giro * normalize(vec3(NORMAL.xy, NORMAL.z / largo));
	matiz = fract(r.w + r.x * 0.43);
}

void fragment() {
	ALBEDO = mix(vec3(0.063, 0.0004, 0.002), vec3(0.35, 0.003, 0.009), matiz);
	ROUGHNESS = 0.32;
	SPECULAR = 0.23;
}
