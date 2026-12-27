shader_type canvas_item;
render_mode unshaded;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 eye_uv;
uniform vec2 meters_per_uv;
uniform float sight_radius;
uniform bool blackout;
uniform vec2 wendigo_uv = vec2(-10.0);

void fragment() {
	vec2 step_uv = vec2(0.0025,0.0044);
	float fog = texture(mask, UV).a * 4.0;
	for(int i=-1; i<=1; i++){
		for(int j=-1; j<=1; j++){
			fog += texture(mask, UV + vec2(float(i),float(j))*step_uv).a;
		}
	}
	float dist = length((UV - 0.5)*vec2(1.25,1.0));
	float edge = smoothstep(0.32,0.77,dist);
	float range = length((UV - eye_uv)*meters_per_uv);
	float darkness = smoothstep(sight_radius*(blackout ? .89 : .86),sight_radius,range);
	vec3 tint = mix(vec3(.026,.066,.094),vec3(.008,.022,.04),edge);
	float opacity = max(clamp(fog*(.87/13.)+edge*.17,0.0,.965),darkness);
	float wendigo_edge = smoothstep(0.98, 1.55, length((UV - wendigo_uv)*meters_per_uv*vec2(0.97, 0.66)));
	COLOR = vec4(blackout ? vec3(0.0) : tint, blackout ? opacity * mix(0.36, 1.0, wendigo_edge) : opacity);
}
