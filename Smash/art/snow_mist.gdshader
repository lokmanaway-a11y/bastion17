shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec2 field_size = vec2(12.0, 9.0);
varying vec2 world;

float salt(vec2 p) {
	vec3 v = fract(vec3(p.x, p.y, p.x) * .1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float cloud_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = fract(p);
	blend *= blend * (3.0 - 2.0 * blend);
	return mix(
		mix(salt(cell), salt(cell + vec2(1.0, 0.0)), blend.x),
		mix(salt(cell + vec2(0.0, 1.0)), salt(cell + vec2(1.0)), blend.x),
		blend.y
	);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 gust = world + vec2(TIME * 6.7, TIME * -2.35);
	vec2 plume = vec2(gust.x * .16, (gust.y + gust.x * .35) * .71);
	float packet = cloud_at(plume * .42 + vec2(5.1, 21.3));
	float filaments = cloud_at(plume * vec2(.58, 2.4));
	float haze = smoothstep(.41, .83, .68 * packet + .32 * filaments);
	vec2 edge = min(UV, 1.0 - UV) * field_size;
	float taper = smoothstep(.04, .85, min(edge.x, edge.y));
	float pulse = .38 + .62 * smoothstep(-.55, .91, sin(TIME * .88 + 1.3));
	ALBEDO = vec3(.68, .80, .89);
	ALPHA = haze * taper * pulse * .30;
}
