shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float ignition : hint_range(0.0, 3.0) = 1.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float powered = 1.0 - COLOR.a;
	// Fine grain in the enamel catches glancing light on large, flat plates.
	float grain = sin(local_pos.y * 890.0 + local_pos.x * 47.0) * 0.008;
	ALBEDO = base * max(COLOR.a, 0.11) * (1.0 + grain);
	ROUGHNESS = 0.40 + grain * 2.0;
	METALLIC = 0.31 * COLOR.a;
	SPECULAR = 0.54;
	EMISSION = base * powered * ignition;
}
