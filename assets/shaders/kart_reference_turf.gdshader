shader_type spatial;
render_mode cull_disabled;
uniform vec4 grass_color : source_color = vec4(0.28, 0.47, 0.22, 1.0);
varying vec3 world_position;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float meadow_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float broad = meadow_noise(p * 0.13);
	float detail = meadow_noise(p * 2.3) - 0.5;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float fade = 1.0 - smoothstep(0.08, 0.35, footprint);
	ALBEDO = grass_color.rgb * (0.88 + broad * 0.22 + detail * 0.10 * fade);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	METALLIC = 0.0;
}
