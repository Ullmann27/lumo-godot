shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 polar;
uniform float inner_radius = 5.26;
uniform float outer_radius = 6.15;

void vertex() {
	polar = vec2(atan(VERTEX.z, VERTEX.x), length(VERTEX.xz));
}

void fragment() {
	float a = polar.x;
	float r = (polar.y - inner_radius) / max(outer_radius - inner_radius, 0.01);
	float tongue = 0.49 + 0.24 * sin(a * 17.0 - TIME * 5.0)
		+ 0.17 * sin(a * 31.0 + TIME * 8.0) + 0.10 * sin(a * 47.0 - TIME * 3.0);
	if (r > tongue || r < 0.0) {
		discard;
	}
	vec3 core = vec3(1.0, 0.82, 0.18);
	vec3 tip = vec3(1.0, 0.12, 0.012);
	ALBEDO = mix(core, tip, smoothstep(0.08, 0.75, r));
	EMISSION = ALBEDO * 0.65;
}
