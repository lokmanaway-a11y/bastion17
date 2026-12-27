shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local_pos;
uniform bool gilded = true;
uniform bool bleeding = true;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float value = dot(COLOR.rgb, vec3(0.30, 0.59, 0.11));
	float metal = smoothstep(0.10, 0.53, value);
	vec3 base = gilded ? mix(vec3(0.28, 0.12, 0.10), vec3(1.0, 0.78, 0.28), metal)
		: mix(COLOR.rgb, vec3(0.56, 0.11, 0.18), 0.22+0.38*metal);
	float tide = sin(local_pos.z * 23.0 + local_pos.x * 8.0 - TIME * 3.0);
	float wave = smoothstep(0.91, 1.0, tide) * (0.25 + 0.75 * metal);
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	METALLIC = gilded ? 0.54 : 0.29;
	ROUGHNESS = gilded ? 0.32 : 0.47;
	vec3 reflection = gilded ? vec3(0.28, 0.135, 0.018) * metal : vec3(0.0);
	vec3 pulse = bleeding ? vec3(0.65, 0.035, 0.07) * wave : vec3(0.20, 0.12, 0.024) * wave;
	EMISSION = reflection + pulse;
}
