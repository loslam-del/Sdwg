shader_type canvas_item;
void fragment(){
	vec2 uv = UV;
	vec3 rgb = texture(TEXTURE,uv).rgb;
	float roll = sin(TIME * 4.0 + uv.y*6.0)*0.012+sin(TIME*13.0)*0.009;
	float line = 0.972 + 0.028*cos(uv.y*1507.964);
	float edge = smoothstep(.34,.74,length((uv-.5)*vec2(.91,1.08)));
	float shadow = 1.0-smoothstep(.19,.475,uv.x);
	rgb *= (1.11 + roll)*line*(1.-edge*.56);
	rgb = mix(rgb, vec3(.015,.039,.049),shadow*.64);
	rgb += vec3(.003,.012,.013);
	COLOR=vec4(rgb,1.);
}
