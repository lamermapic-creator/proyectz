shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D manchas : filter_linear_mipmap, repeat_enable;
uniform bool madera;
uniform bool carroceria;
varying vec3 mundo;
varying vec3 eje;
void vertex() {
	mundo = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	eje = abs(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec2 p = eje.y>.72 ? mundo.xz : vec2(eje.x>.7 ? mundo.z : mundo.x,-mundo.y);
	vec3 detalle = texture(manchas,p*(madera ? vec2(.29,.1) : vec2(.15))).rgb;
	float oxido = madera ? 0. : smoothstep(.04,.16,detalle.r-detalle.b);
	vec3 base = COLOR.rgb * clamp(detalle.r*2.2+.34,.61,1.37);
	ALBEDO = mix(base,carroceria ? vec3(.145,.051,.021) : base*vec3(.78,.41,.23),oxido);
	METALLIC = madera ? 0. : .46*(1.-oxido);
	ROUGHNESS = madera ? .87 : .63+.29*oxido;
	if (carroceria && COLOR.b>COLOR.r*2. && COLOR.b>.045) {
		ALBEDO = vec3(.012,.024,.028);
		ROUGHNESS = .21;
	} else if (carroceria && COLOR.r < .02) {
		ALBEDO = COLOR.rgb;
		METALLIC = 0.;
		ROUGHNESS = .93;
	}
}
