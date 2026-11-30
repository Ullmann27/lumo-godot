shader_type spatial;
render_mode cull_disabled, depth_draw_never;

uniform vec4 wet_colour : source_color = vec4(0.12, 0.39, 0.46, 1.0);
uniform float effect_time = 0.0;

void fragment() {
	float fine = 0.5 + 0.5 * sin(UV.x * 41.0 + UV.y * 197.0 + effect_time * 2.3)
		* sin(UV.x * 27.0 - UV.y * 109.0 - effect_time * 1.4);
	float edge = smoothstep(0.0, 0.025, UV.x) * (1.0 - smoothstep(0.975, 1.0, UV.x));
	float along = smoothstep(0.0, 0.012, UV.y) * (1.0 - smoothstep(0.988, 1.0, UV.y));
	ALBEDO = wet_colour.rgb * (0.86 + 0.14 * fine);
	ROUGHNESS = 0.10 + 0.07 * fine;
	METALLIC = 0.05;
	SPECULAR = 0.70;
	ALPHA = edge * along * (0.40 + 0.10 * fine);
}
