shader_type spatial;
render_mode cull_disabled;

// This shader is used only by the explicitly built Winter-Sprint ice lane.
// It never creates an invisible slippery patch or changes the contact rule.
uniform vec4 ice_tint : source_color = vec4(0.306, 0.561, 0.671, 1.0);
uniform vec4 frost_tint : source_color = vec4(0.733, 0.863, 0.890, 1.0);
uniform float half_width = 2.1;
uniform float surface_detail : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float frost = noise2(UV * vec2(1.8, 0.8));
	float broad = noise2(UV * vec2(0.32, 0.16) + vec2(3.4, 8.1));
	float footprint = max(fwidth(UV.x), fwidth(UV.y));
	float visible = 1.0 - smoothstep(0.04, 0.14, footprint);
	// Quiet, irregular whitening along the real ice edge. The central blue
	// pigment remains clear even on low settings and in strong sunlight.
	float rim = smoothstep(half_width - 0.30, half_width - 0.02,
		abs(UV.x) + (frost - 0.5) * 0.12);
	float fracture = abs(sin(UV.x * 2.6 + UV.y * 0.48 + broad * 3.0));
	float crack = (1.0 - smoothstep(0.012, 0.045 + footprint, fracture))
		* visible * surface_detail;
	vec3 base = ice_tint.rgb * (0.84 + broad * 0.14);
	float whitening = rim * 0.34 + crack * 0.20;
	ALBEDO = mix(base, frost_tint.rgb, whitening);
	ROUGHNESS = 0.28 + rim * 0.14 + frost * 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.30;
}
