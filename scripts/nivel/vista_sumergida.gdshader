shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

#include "res://scripts/nivel/tinte_agua.gdshaderinc"

uniform sampler2D profundidad_escena : hint_depth_texture, repeat_disable, filter_nearest;
uniform float nivel;
uniform float inmersion;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float z = texture(profundidad_escena, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		z = z * 2.0 - 1.0;
	#endif
	vec4 vista = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 tramo = mat3(INV_VIEW_MATRIX) * vista.xyz / max(vista.w, 0.00001);
	float distancia = length(tramo);
	vec3 rayo = tramo / max(distancia, 0.001);
	if (rayo.y > 0.001) {
		distancia = min(distancia, max(0.0, (nivel - CAMERA_POSITION_WORLD.y) / rayo.y));
	}
	float neblina = 1.0 - exp(-distancia * 0.121);
	float pigmento = densidad_tinte(CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD + rayo * min(distancia, 35.0));
	ALBEDO = mix(vec3(0.075, 0.165, 0.135), vec3(0.29, 0.032, 0.035), clamp(pigmento * 1.45, 0.0, 1.0));
	ALPHA = clamp(neblina * 0.85 + pigmento * 0.69, 0.0, 0.97) * inmersion;
}
