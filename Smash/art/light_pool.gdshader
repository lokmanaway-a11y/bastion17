shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

uniform vec4 tint : source_color;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float falloff = pow(max(1.0-r,0.0),2.8);
	ALBEDO = tint.rgb;
	ALPHA = falloff * tint.a;
}
