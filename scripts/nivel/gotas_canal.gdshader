shader_type spatial;
render_mode unshaded, depth_draw_never;

varying float altura;
varying flat vec3 superficie;

void vertex() {
	// El extremo delantero conserva la masa. El agua que queda atrás se afina.
	VERTEX.xy *= mix(1.04, 0.42, smoothstep(-0.14, 0.49, VERTEX.z));
	altura = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	superficie = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	float incidencia = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float brillo = pow(max(dot(reflect(-VIEW, NORMAL), normalize(vec3(-0.42, 0.75, 0.52))), 0.0), 12.0);
	float borde = pow(1.0 - incidencia, 2.8);
	float refraccion = smoothstep(0.07, 0.85, incidencia) * 0.32;
	vec3 agua = mix(vec3(0.12, 0.23, 0.22), vec3(0.35, 0.49, 0.46), brillo * 0.48);
	vec3 pigmento = OUTPUT_IS_SRGB ? vec3(0.37, 0.10, 0.084) : vec3(0.115, 0.010, 0.007);
	ALBEDO = mix(agua, pigmento, superficie.z);
	float sobre_agua = mix(1.0, smoothstep(0.008, 0.042, altura - superficie.x), superficie.y);
	ALPHA = (0.09 + refraccion * 0.78 + borde * 0.07 + brillo * 0.08 + superficie.z * 0.23) * smoothstep(0.02, 0.15, incidencia) * sobre_agua;
}
