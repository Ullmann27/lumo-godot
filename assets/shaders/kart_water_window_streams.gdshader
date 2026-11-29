shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform float effect_time = 0.0;
uniform vec4 stream_colour : source_color = vec4(0.18, 0.60, 0.72, 1.0);
uniform vec4 foam_colour : source_color = vec4(0.76, 0.91, 0.94, 1.0);

void fragment() {
	// Use the same race clock as water_state, including pauses and replays.
	// The mesh contains narrow real strands, not a solid translucent cone.
	float phase = COLOR.r * 6.283185307;
	float flow = UV.y * 24.0 - effect_time * (17.0 + 2.5 * sin(phase));
	float packet = smoothstep(0.05, 0.82, sin(flow + sin(UV.y * 11.0 + phase) * 0.65));
	float bead = pow(max(0.0, cos(flow * 1.83 + phase)), 5.0);
	float splash = COLOR.g;
	float foam = clamp(packet * 0.45 + bead * 0.40 + splash * 0.40, 0.0, 1.0);
	ALBEDO = mix(stream_colour.rgb, foam_colour.rgb, foam);
	ROUGHNESS = 0.18 + foam * 0.12;
	SPECULAR = 0.65;
	METALLIC = 0.0;
	float fade = (1.0 - splash) + splash * (1.0 - smoothstep(0.35, 1.0, UV.y));
	ALPHA = (0.23 + packet * 0.40 + bead * 0.18) * fade;
}
