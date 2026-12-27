shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform vec2 field_size = vec2(12.0, 9.0);
varying float strength;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float speed = mix(.70, 1.28, seed.a);
	float gust = sin(TIME * 1.34) * .5 + sin(TIME * .61 + 2.1) * .5;
	float surge = sin(TIME * 1.34) * .27 + sin(TIME * .61 + 2.1) * .44;
	float stream = TIME * speed + surge;
	vec2 shear = vec2(0.0, sin(TIME * 3.2 + seed.b * 17.0) * (.08 + seed.a * .27));
	vec2 at = fract(seed.rg + (vec2(-12.2, 4.3) * stream + shear) / field_size);
	float height = fract(seed.b - TIME * (.23 + seed.a * .14));
	vec3 center = vec3((at.x - .5) * field_size.x, .17 + height * 3.65, (at.y - .5) * field_size.y);
	vec3 wind_view = mat3(VIEW_MATRIX) * vec3(-1.0, -.18, .34);
	vec2 along = normalize(wind_view.xy);
	vec2 across = vec2(-along.y, along.x);
	float trail = mix(.13, .59, seed.a * seed.a) * (1.0 + gust * .31);
	float width = mix(.024, .061, seed.a);
	VERTEX = (MODELVIEW_MATRIX * vec4(center, 1.0)).xyz + vec3(along * VERTEX.x * trail + across * VERTEX.y * width, 0.0);
	vec2 edge = min(at, 1.0 - at) * field_size;
	strength = smoothstep(.08, .95, min(edge.x, edge.y)) * smoothstep(.0, .13, height);
	strength *= 1.0 - smoothstep(.86, 1.0, height);
	strength *= .57 + .27 * seed.a + .16 * gust;
}

void fragment() {
	vec2 shape = abs(UV * 2.0 - 1.0);
	ALBEDO = vec3(.79, .89, .95);
	ALPHA = strength * (1.0 - smoothstep(.25, 1.0, shape.x)) * (1.0 - smoothstep(.08, .91, shape.y));
}
