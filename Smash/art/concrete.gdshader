shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform int sector = 0;
varying vec2 world;

float grain(vec2 p) {
	vec3 v = fract(vec3(p.x, p.y, p.x) * .1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = fract(p);
	blend *= blend * (3.0 - 2.0 * blend);
	return mix(
		mix(grain(cell), grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), blend.x),
		blend.y
	);
}

float seam_at(vec2 p, float width) {
	vec2 edge = abs(fract(p) - .5);
	return smoothstep(.5 - width, .5 - width * .12, max(edge.x, edge.y));
}

float fracture(vec2 p) {
	vec2 cell = floor(p);
	float crack = 2.0;
	float second = 3.0;
	for (int x = -1; x <= 1; x++) {
		for (int z = -1; z <= 1; z++) {
			vec2 off = vec2(float(x), float(z));
			vec2 chip = vec2(grain(cell + off), grain(cell + off + 77.0));
			float d = length(off + mix(vec2(.19), vec2(.81), chip) - fract(p));
			if (d < crack) {
				second = crack;
				crack = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return 1.0 - smoothstep(.008, .041, second - crack);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float fine = grain(floor(world * 44.0)) - .5;
	float weathered = noise_at(world * .83) * .57 + noise_at(world * 3.8) * .43;
	float patches = noise_at(world * .29);
	vec3 base = vec3(.18, .218, .245);
	float rough = .89;
	float glow = .09;

	if (sector == 0) {
		vec2 panels = world / vec2(4.5, 3.5);
		panels.x += floor(panels.y) * .5;
		float wet = smoothstep(.52, .78, patches * .78 + weathered * .22);
		base = mix(vec3(.184, .219, .245), vec3(.095, .137, .167), wet);
		base *= .89 + .09 * grain(floor(panels)) + .15 * weathered;
		base *= 1.0 - seam_at(panels, .009) * .48;
		rough = mix(.92, .48, wet);
	} else if (sector == 1) {
		vec2 panels = world / vec2(3.75, 4.7);
		float burned = smoothstep(.41, .83, patches);
		base = mix(vec3(.18, .236, .228), vec3(.093, .099, .098), burned);
		base *= .95 + .1 * weathered - .27 * seam_at(panels, .011);
		float etched = seam_at(world * vec2(.9, 8.0), .024);
		base *= 1.0 - .20 * etched * smoothstep(.71, .91, patches);
	} else if (sector == 2) {
		vec2 wind = vec2(world.x + world.y * .28, world.y - world.x * .34);
		float ribbons = noise_at(wind * vec2(.15, .81));
		float drift = smoothstep(.31, .75, .40 * ribbons + .51 * patches + .14 * weathered);
		float crust = noise_at(wind * vec2(.18, 5.3)) * .095 + fine * .048;
		vec3 asphalt = vec3(.19, .268, .315) * (1.0 - .20 * seam_at(world / vec2(4.2, 3.6), .012));
		vec3 snow = mix(vec3(.39, .475, .53), vec3(.56, .64, .69), drift) + crust;
		base = mix(asphalt, snow, smoothstep(.03, .61, drift));
		rough = mix(.43, .96, drift);
		glow = .12;
	} else if (sector == 3) {
		vec2 tile = world * .84;
		float chess = mod(floor(tile.x) + floor(tile.y), 2.0);
		float dirt = smoothstep(.27, .73, patches * .53 + weathered * .47);
		base = mix(vec3(.295, .277, .251), vec3(.19, .203, .204), chess * .68);
		base *= 1.0 - dirt * .55 - seam_at(tile, .021) * .32;
		if (patches > .45) {
			base *= 1.0 - fracture(world * .46) * smoothstep(.45, .70, patches) * .56;
		}
		rough = mix(.67, .97, dirt);
	} else if (sector == 4) {
		vec2 slab = world / vec2(3.7, 5.7);
		float ballast = 1.0 - smoothstep(1.2, 2.3, abs(world.x + 31.56));
		vec3 stone = vec3(.192, .173, .158) * (.77 + .55 * grain(floor(world * 14.0)));
		vec3 slab_color = vec3(.212, .201, .190) * (.76 + patches * .35 + weathered * .24);
		base = mix(slab_color * (1.0 - seam_at(slab, .024) * .27), stone, ballast);
	} else {
		vec2 wave = vec2(world.x * .17 - TIME * .28, world.y * 1.12 + TIME * .23);
		float rolling = noise_at(wave) * .8 + noise_at(wave * vec2(.7, 2.6)) * .2;
		float crest = smoothstep(.67, .83, rolling);
		base = vec3(.048, .098, .134) + vec3(.023, .044, .061) * (rolling + crest * .83);
		fine *= .25;
		rough = .27;
		glow = .41;
	}
	base *= 1.0 + fine * .12;
	if (!OUTPUT_IS_SRGB) {
		base = pow(base, vec3(2.2));
	}
	ALBEDO = base;
	EMISSION = base * glow;
	ROUGHNESS = rough;
	SPECULAR = .29;
}
