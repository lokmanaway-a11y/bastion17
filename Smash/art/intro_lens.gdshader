shader_type canvas_item;
render_mode unshaded;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float corners = smoothstep(0.39, 1.43, length(p * vec2(.82,1.0)));
	float top = 1.0-smoothstep(0.0, 0.21, UV.y);
	COLOR = vec4(.016,.038,.051,(corners * .46 + .12 * top) * opacity);
}
