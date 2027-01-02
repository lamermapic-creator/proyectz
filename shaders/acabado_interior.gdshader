shader_type spatial;
uniform sampler2D desgaste : repeat_enable, filter_linear_mipmap;
uniform vec4 tono : source_color;
uniform int acabado;
varying vec3 lugar;
varying vec3 eje;
void vertex(){
	lugar=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	eje=abs(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 p=eje.y>.7?lugar.xz:vec2(eje.x>.7?lugar.z:lugar.x,lugar.y);
	vec3 polvo=texture(desgaste,p*.097).rgb;
	float costra=texture(desgaste,p*.037).g;
	vec3 color=tono.rgb*(.73+.51*polvo.g+.29*costra);
	if(acabado<4){
		vec2 uv=p/(acabado==0?vec2(.72,5.6):vec2(1.54));
		if(acabado==0){
			uv.y+=.5*mod(floor(uv.x),2.);
			color*=.69+.63*texture(desgaste,p*vec2(.7,.036)).g;
		}
		if(acabado<2){
			vec2 linea=smoothstep(vec2(.008),vec2(.017)+fwidth(uv),abs(fract(uv+.5)-.5));
			color*=.59+.41*min(linea.x,linea.y);
		}
	} else {
		color=mix(color,vec3(.09,.074,.058),.58*smoothstep(.45,.75,costra+polvo.r*.34));
	}
	ALBEDO=color;
	ROUGHNESS=clamp(.73+.32*polvo.b-(acabado==1?.29:0.),.31,.95);
}
