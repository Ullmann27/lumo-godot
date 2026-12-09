shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 solar_direction;
uniform float planet_radius = 1.0;
varying vec3 ring_offset;

void vertex() {
	// w=0 keeps the ring-to-centre vector independent of any floating-origin translation.
	ring_offset = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

void fragment() {
	vec2 centered = UV * 2.0 - vec2(1.0);
	float r = length(centered) * 2.32;
	float footprint = fwidth(r);
	float fine = 1.0 - smoothstep(0.002, 0.016, footprint);
	float medium = 1.0 - smoothstep(0.008, 0.037, footprint);
	// Finite bounds and unfilled rings, with a true gap rather than a dark part of a torus.
	if (r < 1.26 || r > 2.32 || (r > 1.94 && r < 2.03)) { discard; }
	float bands = 0.19 * sin(r * 16.0) + 0.09 * medium * sin(r * 80.0)
			+ fine * (0.045 * sin(r * 203.0) + 0.022 * sin(r * 341.0));
	float brightness = (r < 1.53 ? 0.54 : (r < 1.94 ? 0.95 : 0.75)) + bands;
	vec3 dir = normalize(solar_direction);
	float along = dot(ring_offset, dir);
	float perpendicular = length(ring_offset - dir * along) / planet_radius;
	float shadow = along < 0.0 ? smoothstep(0.97, 1.04, perpendicular) : 1.0;
	ALBEDO = vec3(0.61, 0.52, 0.41) * max(0.11, brightness) * (0.075 + shadow * 0.925);
}
