uniform int tintes_activos = 0;
uniform vec4 tintes[8];
// x: radio transversal, y: concentración, z: fase, w: alargamiento por corriente.
uniform vec4 dispersion[8];

// Opacidad integrada y distancia media ponderada de las partículas visibles.
vec2 densidad_tinte(vec3 origen, vec3 fin) {
	vec3 tramo = fin - origen;
	float longitud = length(tramo);
	if (longitud < 0.001) {
		return vec2(0.0);
	}
	vec3 rayo = tramo / longitud;
	float densidad = 0.0;
	float momento = 0.0;
	for (int i = 0; i < tintes_activos; i++) {
		vec4 nube = tintes[i];
		vec4 forma = dispersion[i];
		vec3 escala = vec3(1.0, 0.59, forma.w) * forma.x;
		vec3 hacia = (nube.xyz - origen) / escala;
		vec3 direccion = rayo / escala;
		float longitud2 = dot(direccion, direccion);
		float centro = dot(hacia, direccion) / longitud2;
		float t = clamp(centro, 0.0, longitud);
		vec3 desv = hacia - direccion * t;
		float distancia2 = dot(desv, desv);
		if (distancia2 > 5.2) {
			continue;
		}
		float ancho = inversesqrt(longitud2);
		float visible = smoothstep(-1.4 * ancho, 1.4 * ancho, centro)
			* smoothstep(-1.4 * ancho, 1.4 * ancho, longitud - centro);
		vec3 p = (origen + rayo * t - nube.xyz) / escala;
		float remolino = sin(p.z * 4.6 + forma.z + sin(p.y * 4.7 + p.x * 2.1));
		float fibra = sin(p.x * 8.0 - p.z * 2.8 + p.y * 3.1 - forma.z * 0.71);
		vec3 desplazado = p + vec3(remolino, fibra, remolino * fibra) * vec3(0.22, 0.13, 0.19);
		float filamento = 0.72 + 0.25 * remolino + 0.13 * fibra;
		float masa = forma.y * exp(-dot(desplazado, desplazado) * 1.55) * ancho * visible * filamento;
		masa *= 1.0 - smoothstep(3.0, 5.2, distancia2);
		momento += masa * t;
		densidad += masa;
	}
	return vec2(1.0 - exp(-densidad * 2.4), momento / max(densidad, 0.00001));
}

// En Forward+ se trabaja en lineal y en Compatibility en sRGB.
vec3 color_canal(vec3 lineal) {
	return OUTPUT_IS_SRGB ? pow(max(lineal, vec3(0.0)), vec3(1.0 / 2.2)) : lineal;
}

// El rojo pierde intensidad antes que el verde al atravesar agua turbia.
vec3 sangre_en_suspension(vec2 tinta) {
	vec3 luz = exp(-vec3(0.23, 0.15, 0.19) * tinta.y);
	vec3 sangre = mix(vec3(0.115, 0.014, 0.011), vec3(0.064, 0.003, 0.004), tinta.x);
	return color_canal(mix(vec3(0.012, 0.038, 0.031), sangre, luz));
}
