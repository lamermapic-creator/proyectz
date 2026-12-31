shader_type canvas_item;
uniform sampler2D fondo : hint_screen_texture, filter_linear, repeat_disable;
void fragment(){
	vec2 p=SCREEN_UV;
	vec2 d=vec2(sin(p.y*33.+TIME*1.4),cos(p.x*24.-TIME))*0.0018;
	vec3 luz=texture(fondo,clamp(p+d,vec2(0.),vec2(1.))).rgb;
	float borde=dot(p-.5,p-.5);
	COLOR=vec4(mix(luz*vec3(.42,.76,.65),vec3(.023,.095,.089),.16+borde*.84),1.);
}
