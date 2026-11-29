shader_type spatial;
render_mode cull_back;
uniform float detail : hint_range(0.0, 1.0) = 1.0;
varying vec3 world_position;
varying vec3 sand_tint;
vec3 srgb_to_linear(vec3 color) {
	return mix(color / 12.92, pow((color + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), color));
}
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sand_tint = srgb_to_linear(COLOR.rgb);
}
void fragment() {
	vec2 p = world_position.xz;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float ripple_fade = (1.0 - smoothstep(0.10, 0.45, footprint)) * detail;
	float ripple = sin(p.x * 2.7 + p.y * 1.2 + sin(p.y * 0.19) * 0.9);
	float drift = sin(p.x * 0.07 + p.y * 0.04) * sin(p.y * 0.09 - p.x * 0.025);
	ALBEDO = sand_tint * (0.96 + drift * 0.035 + ripple * ripple_fade * 0.028);
	ROUGHNESS = 0.96;
	SPECULAR = 0.16;
	METALLIC = 0.0;
}
