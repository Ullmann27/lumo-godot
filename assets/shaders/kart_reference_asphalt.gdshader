shader_type spatial;
render_mode cull_disabled;

// UV coordinates are authored in real road metres. The stone aggregate is
// millimetre-scale and fades by pixel footprint; no broad square noise tiles,
// fake ice, unsupported tangent normal map or tinted metallic reflection.
uniform vec4 road_tint : source_color = vec4(0.16, 0.20, 0.26, 1.0);
uniform float dampness : hint_range(0.0, 1.0) = 0.0;
uniform float detail_amount : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float smooth_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0)), f.x), f.y);
}

void fragment() {
	float footprint = max(fwidth(UV.x), fwidth(UV.y));
	float visible_grain = 1.0 - smoothstep(0.008, 0.03, footprint);
	float fine = hash21(floor(UV * 58.0)) - 0.5;
	float aggregate = smooth_noise(UV * 6.5) - 0.5;
	float broad = smooth_noise(UV * vec2(0.12, 0.09)) - 0.5;
	float wheel_line = exp(-pow((abs(UV.x) - 2.25) * 1.7, 2.0));
	float tone = 0.98 + broad * 0.045 + detail_amount * (fine * visible_grain * 0.16 + aggregate * 0.065);
	ALBEDO = road_tint.rgb * tone * (1.0 - wheel_line * 0.055) * mix(1.0, 0.74, dampness);
	ROUGHNESS = mix(0.87, 0.30, dampness) - wheel_line * 0.025;
	METALLIC = 0.0;
	SPECULAR = mix(0.24, 0.46, dampness);
}
