shader_type spatial;
render_mode cull_disabled;
uniform vec4 deep_water : source_color = vec4(0.025, 0.25, 0.39, 1.0);
uniform vec4 shallow_water : source_color = vec4(0.035, 0.53, 0.61, 1.0);
// Only the exposed Apex sea enables this treatment. Existing mine water keeps
// its previous quiet-wave response until separately reviewed.
uniform bool open_sea = false;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Shading-height and both analytic spatial derivatives of a bent wave.
// The transverse phase bends long crests instead of painting parallel bars.
vec3 sea_wave(vec2 p, vec2 direction, float frequency, float amplitude,
		float phase_time, float bend, float bend_frequency) {
	vec2 across = vec2(-direction.y, direction.x);
	float modulation = dot(p, across) * bend_frequency + phase_time * 0.17;
	float phase = dot(p, direction) * frequency + phase_time + bend * sin(modulation);
	vec2 phase_gradient = direction * frequency
		+ across * bend * bend_frequency * cos(modulation);
	return vec3(amplitude * sin(phase), amplitude * cos(phase) * phase_gradient);
}

void fragment() {
	vec2 p = world_position.xz;
	vec2 a = normalize(vec2(0.81, 0.58));
	vec2 b = normalize(vec2(-0.37, 0.93));
	vec2 c = normalize(vec2(0.94, -0.34));
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	if (open_sea) {
		float near_detail = 1.0 - smoothstep(0.08, 0.48, footprint);
		float small_detail = 1.0 - smoothstep(0.04, 0.20, footprint);
		vec3 broad = sea_wave(p, a, 0.42, 0.14, TIME * 0.83, 0.78, 0.17);
		vec3 middle = sea_wave(p, b, 0.96, 0.038, -TIME * 1.27, 0.62, 0.29);
		vec3 fine = sea_wave(p, c, 2.80, 0.007, TIME * 2.07, 0.35, 0.61) * near_detail;
		vec3 small = sea_wave(p, normalize(vec2(-0.73, -0.68)), 6.30, 0.0028,
			-TIME * 3.13, 0.22, 0.91) * small_detail;
		vec3 field = broad + middle + fine + small;
		vec3 normal_world = normalize(vec3(-field.y, 1.0, -field.z));
		NORMAL = normalize((VIEW_MATRIX * vec4(normal_world, 0.0)).xyz);
		float tint = 0.38 + field.x * 0.15;
		// No white crest stripe: the glints come from the actual light response.
		ALBEDO = mix(deep_water.rgb, shallow_water.rgb, tint);
		ROUGHNESS = mix(0.36, 0.29, near_detail);
		SPECULAR = 0.42;
	} else {
		float ta = dot(p, a) * 0.22 + TIME * 0.77;
		float tb = dot(p, b) * 0.51 - TIME * 1.17;
		float tc = dot(p, c) * 1.73 + TIME * 1.93;
		float fine_visible = 1.0 - smoothstep(0.12, 0.72, footprint);
		vec2 slope = a * cos(ta) * 0.055 + b * cos(tb) * 0.034 + c * cos(tc) * 0.013 * fine_visible;
		vec3 normal_world = normalize(vec3(-slope.x, 1.0, -slope.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(normal_world, 0.0)).xyz);
		float crest = smoothstep(0.76, 1.0, sin(ta) * 0.63 + sin(tb) * 0.27 + sin(tc) * 0.10);
		float colour_wave = 0.46 + sin(ta) * 0.075 + sin(tb) * 0.035;
		ALBEDO = mix(deep_water.rgb, shallow_water.rgb, colour_wave) + crest * 0.035;
		ROUGHNESS = 0.25;
		SPECULAR = 0.58;
	}
	METALLIC = 0.0;
}
