shader_type spatial;
render_mode cull_disabled;

// Reference mine loop: UV.y follows real travelled metres, UV.x spans 0..1.
// Readable painted arrows occupy 3.6m of the 18m deck, not the whole view.
// No displacement or normal-map tricks: the continuous contact mesh is visible.
uniform vec4 deck_color : source_color = vec4(0.28, 0.33, 0.39, 1.0);
uniform vec4 chevron_color : source_color = vec4(0.18, 0.76, 0.86, 1.0);
uniform vec4 edge_color : source_color = vec4(0.85, 0.20, 0.16, 1.0);
uniform float deck_width_m = 18.0;
uniform float chevron_spacing = 22.0;
uniform float arrow_half_width_m = 1.8;
uniform float cue_emission = 0.32;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float x = (UV.x - 0.5) * deck_width_m;
	vec2 metres = vec2(x, UV.y);
	float footprint = max(fwidth(metres.x), fwidth(metres.y));
	float grain = (hash21(floor(metres * 35.0)) - 0.5) *
		(1.0 - smoothstep(0.015, 0.045, footprint));
	float aa = clamp(fwidth(UV.y) * 1.2, 0.035, 0.22);
	// At the centre the tip is furthest in positive v, i.e. driving direction.
	float phase = mod(UV.y + abs(x) * 0.66, chevron_spacing);
	float arrow = smoothstep(0.0, aa, phase) * (1.0 - smoothstep(0.62, 0.62 + aa, phase));
	arrow *= 1.0 - smoothstep(arrow_half_width_m - aa, arrow_half_width_m, abs(x));
	float edge = smoothstep(deck_width_m * 0.5 - 0.44, deck_width_m * 0.5 - 0.28, abs(x));
	vec3 kerb = mix(vec3(0.79, 0.80, 0.75), edge_color.rgb, step(0.5, fract(UV.y / 6.0)));
	ALBEDO = mix(deck_color.rgb * (0.97 + grain * 0.1), chevron_color.rgb, arrow * 0.88);
	ALBEDO = mix(ALBEDO, kerb, edge);
	ROUGHNESS = 0.84;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	EMISSION = chevron_color.rgb * arrow * cue_emission;
}

