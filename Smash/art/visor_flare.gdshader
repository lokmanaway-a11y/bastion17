shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform float power : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float span = pow(max(1.0-abs(p.x),0.0), 1.65);
	float line = exp(-abs(p.y) * 190.0) * span;
	float streak = exp(-abs(p.y) * 44.0) * span;
	float halo = exp(-p.y*p.y*9.0-p.x*p.x*24.0);
	float ghost = exp(-pow((abs(p.x)-0.58)*15.0,2.0)-p.y*p.y*150.0);
	vec3 glow = vec3(0.73,0.98,1.0)*line + vec3(0.025,0.49,0.93)*streak
		+ vec3(0.015,0.14,0.28)*halo + vec3(0.025,0.053,0.11)*ghost;
	ALBEDO = glow;
	ALPHA = power;
}
