shader_type spatial;
render_mode cull_disabled;
// Three travelling oblique wave families share analytic height derivatives.
// No orthogonal product-grid, texture-sized fake ice or unsupported depth read.
uniform vec4 deep_water : source_color = vec4(0.025, 0.25, 0.39, 1.0);
uniform vec4 shallow_water : source_color = vec4(0.035, 0.53, 0.61, 1.0);
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	vec2 a = normalize(vec2(0.81, 0.58));
	vec2 b = normalize(vec2(-0.37, 0.93));
	vec2 c = normalize(vec2(0.94, -0.34));
	float ta = dot(p, a) * 0.22 + TIME * 0.77;
	float tb = dot(p, b) * 0.51 - TIME * 1.17;
	float tc = dot(p, c) * 1.73 + TIME * 1.93;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float fine_visible = 1.0 - smoothstep(0.12, 0.72, footprint);
	vec2 slope = a * cos(ta) * 0.055 + b * cos(tb) * 0.034 + c * cos(tc) * 0.013 * fine_visible;
	vec3 normal_world = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal_world, 0.0)).xyz);
	float crest = smoothstep(0.76, 1.0, sin(ta) * 0.63 + sin(tb) * 0.27 + sin(tc) * 0.10);
	float colour_wave = 0.46 + sin(ta) * 0.075 + sin(tb) * 0.035;
	ALBEDO = mix(deep_water.rgb, shallow_water.rgb, colour_wave) + crest * 0.035;
	ROUGHNESS = 0.25;
	METALLIC = 0.0;
	SPECULAR = 0.58;
}
