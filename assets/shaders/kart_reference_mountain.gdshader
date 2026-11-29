shader_type spatial;
render_mode cull_back;
// Numeric vertex R is meadow coverage, not an sRGB colour. The palette uses
// source_color uniforms; geometry normals carry the actual ridge / valley form.
uniform vec4 rock_color : source_color = vec4(0.34, 0.39, 0.40, 1.0);
uniform vec4 meadow_color : source_color = vec4(0.25, 0.39, 0.20, 1.0);
uniform float detail_amount : hint_range(0.0, 1.0) = 1.0;
varying vec3 world_position;
varying vec3 world_normal;
varying float meadow;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float field(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0)), f.x), f.y);
}
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_NORMAL_MATRIX * NORMAL));
	meadow = COLOR.r;
}
void fragment() {
	vec2 p = world_position.xz;
	float broad = field(p * 0.047);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float fine = (1.0 - smoothstep(0.08, 0.38, footprint)) * detail_amount;
	float grain = (field(p * 2.4) - 0.5) * fine;
	float grass = clamp(meadow * smoothstep(0.58, 0.90, world_normal.y), 0.0, 1.0);
	vec3 rock = rock_color.rgb * (0.86 + broad * 0.22 + grain * 0.07);
	vec3 turf = meadow_color.rgb * (0.88 + broad * 0.20 + grain * 0.08);
	ALBEDO = mix(rock, turf, grass);
	ROUGHNESS = mix(0.88, 0.97, grass);
	METALLIC = 0.0;
	SPECULAR = 0.16;
}
