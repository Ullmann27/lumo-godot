shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float inner_radius = 5.23;
uniform float outer_radius = 6.55;
uniform float effect_time = 0.0;
// Interpolate a continuous position, never the discontinuous atan result.
varying vec2 ring_point;

void vertex() {
	float angle = atan(VERTEX.z, VERTEX.x);
	float radius = length(VERTEX.xz);
	ring_point = VERTEX.xz;
	float edge = clamp((radius - inner_radius) / (outer_radius - inner_radius), 0.0, 1.0);
	VERTEX.y += sin(angle * 13.0 - effect_time * 5.5) * edge * 0.15;
}

void fragment() {
	float angle = atan(ring_point.y, ring_point.x);
	float radius = (length(ring_point) - inner_radius) / max(outer_radius - inner_radius, 0.01);
	float curl = sin(angle * 11.0 - effect_time * 4.0 + radius * 6.0);
	float tongue = 0.57 + 0.20 * sin(angle * 19.0 - effect_time * 5.1 + curl)
		+ 0.14 * sin(angle * 37.0 + effect_time * 6.8) + 0.09 * sin(angle * 61.0 - effect_time * 8.4);
	if (radius > tongue || radius < 0.0) {
		discard;
	}
	float heat = clamp(radius / max(tongue, 0.04), 0.0, 1.0);
	vec3 core = vec3(1.0, 0.94, 0.48);
	vec3 flame = vec3(1.0, 0.46, 0.025);
	vec3 tip = vec3(0.96, 0.105, 0.008);
	ALBEDO = mix(mix(core, flame, smoothstep(0.03, 0.42, heat)), tip, smoothstep(0.46, 1.0, heat));
	EMISSION = ALBEDO * (0.32 + (1.0 - heat) * 0.36);
}
