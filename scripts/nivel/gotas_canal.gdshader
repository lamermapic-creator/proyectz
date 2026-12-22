shader_type spatial;
render_mode unshaded, depth_draw_never;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 reflejo = reflect(-VIEW, NORMAL);
	float brillo = pow(max(dot(reflejo, normalize(vec3(-0.42, 0.75, 0.52))), 0.0), 19.0);
	ALBEDO = mix(vec3(0.24, 0.43, 0.41), vec3(0.68, 0.77, 0.75), fresnel * 0.82) + brillo * 0.24;
	ALPHA = 0.25 + fresnel * 0.43 + brillo * 0.30;
}
