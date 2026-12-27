shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

varying float stature;

void vertex() {
	stature = VERTEX.y;
}

void fragment() {
	float scan = smoothstep(0.65, 0.85, fract(stature * 17.0 - TIME * 3.1));
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.8);
	ALBEDO = vec3(0.22, 0.78, 0.94) + vec3(0.16, 0.16, 0.06) * edge;
	ALPHA = 0.32 + 0.29 * edge + 0.24 * scan;
}
