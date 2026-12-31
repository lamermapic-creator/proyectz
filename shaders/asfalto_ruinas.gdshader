shader_type spatial;
uniform sampler2D desgaste : filter_linear_mipmap, repeat_enable;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool barrio = false;
varying vec3 mundo;
void vertex(){ mundo=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	vec2 p=mundo.xz;
	vec2 red=abs(mod(p-vec2(-697.,336.)+30.,60.)-30.);
	float lado=barrio?min(red.x,red.y):min(abs(p.y-36.),min(abs(p.y-216.),abs(p.y-396.)));
	float ancho=barrio?6.:8.;
	if(barrio && lado>ancho){discard;}
	vec2 uv=p*.22;
	vec4 g=texture(desgaste,uv);
	float mancha=texture(desgaste,p*.039).r;
	float grieta=1.-smoothstep(.23,.42,g.a);
	float charco=smoothstep(.26,.35,mancha+.05*g.a)*(1.-grieta);
	float musgo=smoothstep(ancho-2.,ancho+.2,lado+1.6*(g.g-.21));
	float eje=barrio && red.x<red.y?p.y:p.x;
	float pintura=(1.-smoothstep(.06,.13,lado))*step(4.,mod(eje,9.));
	pintura+=1.-smoothstep(.04,.1,abs(lado-ancho+1.2));
	pintura*=smoothstep(.13,.32,g.r)*smoothstep(.17,.28,mancha);
	if(barrio){pintura*=smoothstep(7.,11.,max(red.x,red.y));}
	vec3 base=mix(vec3(.048,.047,.044),vec3(.077,.083,.037),musgo);
	ALBEDO=mix(base*(.48+2.*g.r)*(1.-.76*grieta)*(1.-.42*charco),vec3(.4,.35,.22),pintura);
	NORMAL_MAP=texture(relieve,uv).xyz;
	NORMAL_MAP_DEPTH=mix(.48,.06,charco);
	ROUGHNESS=mix(.73,.115,charco);
	SPECULAR=.52;
}
