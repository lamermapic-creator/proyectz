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
	// La niebla detrás de la nube no debe iluminar el pigmento.
	float neblina = 1.0 - exp(-distancia * 0.175);
	vec2 tinta = densidad_tinte(CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD + rayo * min(distancia, 35.0));
	float opacidad = tinta.x * 0.92;
	float profundidad = max(nivel - CAMERA_POSITION_WORLD.y, 0.0);
	vec3 agua = color_canal(vec3(0.012, 0.038, 0.031) *
		exp(-profundidad * 0.35) * (1.0 + 0.38 * rayo.y));
	float alfa = mix(neblina, 1.0, opacidad);
	ALBEDO = mix(agua * neblina, sangre_en_suspension(tinta), opacidad) / max(alfa, 0.0001);
	ALPHA = alfa * inmersion;
}
