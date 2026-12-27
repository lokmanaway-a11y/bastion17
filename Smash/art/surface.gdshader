shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Keep the palette in sRGB. Alpha of the vertex colour encodes self-lighting.
void fragment() {
	vec3 base = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = pow(base, vec3(2.2));
	}
	float lit = COLOR.a;
	ALBEDO = base * lit;
	EMISSION = base * (1.0 - lit);
	SPECULAR = 0.26;
	ROUGHNESS = 0.76;
}
