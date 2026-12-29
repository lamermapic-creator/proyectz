shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never;

instance uniform float edad = 0.0;
instance uniform float semilla = 0.0;
instance uniform float duracion = 0.5;
instance uniform vec2 entrada;
instance uniform float potencia = 1.0;
instance uniform float ancho = 0.65;
instance uniform float tinte = 0.0;
instance uniform vec4 periferia;
instance uniform vec4 cauce;
instance uniform float nivel;
varying flat float opacidad;
varying flat float luz;
varying flat float pigmento;

void vertex() {
	vec4 r = fract(INSTANCE_CUSTOM + semilla * vec4(7.7, 3.2, 13.4, 19.8));
	// Varios penachos irregulares. La componente horizontal sigue al pie o la rueda.
	float rama = floor(r.x * 9.0);
	float angulo = rama * 2.39996 + semilla * 6.28318 + (r.w - 0.5) * 0.62;
	vec2 eje = vec2(cos(angulo), sin(angulo));
	float retraso = r.y * 0.07;
	float t = max(0.0, edad - retraso);
	float u = clamp(t / ((duracion - retraso) * mix(0.65, 1.0, r.z)), 0.0, 1.0);
	float k = 0.24 + 0.76 * potencia;
	float penacho = 0.68 + 0.32 * sin(rama * 5.4 + semilla * 17.0);
	float tramo = 0.18 + 0.74 * r.z;
	vec2 radial = eje * ancho * tramo;
	float borde_x = eje.x > 0.0 ? periferia.x : periferia.y;
	float borde_z = eje.y > 0.0 ? periferia.z : periferia.w;
	pigmento = mix(tinte, mix(borde_z, borde_x, eje.x * eje.x), tramo);
	vec2 impulso = eje * (1.7 + 6.2 * r.y) * k + entrada * mix(0.10, 0.49, r.z);
	float subida = (3.9 + 10.8 * r.w) * k * penacho;
	vec3 velocidad = vec3(impulso.x, subida, impulso.y);
	float resistencia = 1.0 / (1.0 + t * (0.84 + 0.95 * r.x));
	vec3 p = MODEL_MATRIX[3].xyz + vec3(radial.x, 0.054, radial.y);
	p += velocidad * (t * resistencia);
	p.y -= 17.5 * t * t;
	velocidad = velocidad * resistencia * resistencia - vec3(0.0, 35.0 * t, 0.0);
	vec2 proy = (mat3(VIEW_MATRIX) * velocidad).xy;
	float rapidez = length(proy);
	vec2 dir = rapidez < 0.001 ? vec2(0.0, 1.0) : proy / rapidez;
	float diametro = mix(0.018, 0.060, r.z * r.z) * (0.6 + 0.49 * k) * (1.0 - 0.36 * u);
	float largo = diametro * (1.0 + min(3.3, rapidez * 0.31));
	vec3 vista = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vista.xy += vec2(dir.y, -dir.x) * VERTEX.x * diametro + dir * VERTEX.y * largo;
	VERTEX = vista;
	luz = r.y * 0.55 + r.z * 0.45;
	float sobre = smoothstep(0.008, 0.092, p.y - nivel);
	vec2 borde = cauce.zw - abs(p.xz - cauce.xy);
	opacidad = sobre * smoothstep(0.0, 0.14, min(borde.x, borde.y));
	opacidad *= smoothstep(0.0, 0.014, t) * (1.0 - smoothstep(0.51, 1.0, u));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	q.x *= 1.0 + q.y * 0.26;
	float perfil = 1.0 - smoothstep(0.07, 1.0, dot(q, q));
	vec3 agua = mix(vec3(0.07, 0.17, 0.17), vec3(0.29, 0.41, 0.40), luz);
	vec3 color = mix(agua, vec3(0.14, 0.018, 0.014), pigmento);
	ALBEDO = OUTPUT_IS_SRGB ? pow(color, vec3(1.0 / 2.2)) : color;
	ALPHA = perfil * opacidad * (0.26 + luz * 0.23 + pigmento * 0.19);
}
