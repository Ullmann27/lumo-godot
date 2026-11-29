shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform float effect_time = 0.0;
uniform vec4 stream_colour : source_color = vec4(0.25, 0.66, 0.83, 1.0);
uniform vec4 foam_colour : source_color = vec4(0.86, 0.96, 0.98, 1.0);
varying float drop_life;
varying vec2 drop_corner;

vec3 stream_point(float phase, float u) {
	float angle = 6.283185307 * phase;
	int strand = int(round(phase * 18.0));
	float band = strand % 3 != 0 ? 1.0 : 0.54;
	float radial = mix(0.29, 2.12 * band, 1.0 - pow(1.0 - u, 2.4));
	float wobble = sin(u * 6.283185307 * 1.5 + angle * 2.0) * 0.025 * sin(3.141592654 * u);
	return vec3(cos(angle) * (radial + wobble), 2.3 - u * 4.53, sin(angle) * radial * 0.31);
}

void vertex() {
	drop_life = 0.0;
	drop_corner = vec2(0.0);
	if (COLOR.b > 0.5) {
		// Clock-driven spray is deterministic through pause and replay.
		float age = fract(UV.y + effect_time * 1.65 + COLOR.r * 7.13);
		drop_life = age * age;
		drop_corner = VERTEX.xy;
		// Road emitter transforms are orthonormal. Rows of MODELVIEW map
		// camera right/up into this emitter's local coordinates.
		vec3 camera_right = normalize(vec3(MODELVIEW_MATRIX[0].x, MODELVIEW_MATRIX[1].x, MODELVIEW_MATRIX[2].x));
		vec3 camera_up = normalize(vec3(MODELVIEW_MATRIX[0].y, MODELVIEW_MATRIX[1].y, MODELVIEW_MATRIX[2].y));
		VERTEX = stream_point(COLOR.r, drop_life) +
			(camera_right * drop_corner.x + camera_up * drop_corner.y * 1.25) * UV.x;
		NORMAL = normalize(vec3(MODELVIEW_MATRIX[0].z, MODELVIEW_MATRIX[1].z, MODELVIEW_MATRIX[2].z));
	}
}

void fragment() {
	float phase = COLOR.r * 6.283185307;
	float splash = COLOR.g;
	if (COLOR.b > 0.5) {
		ALBEDO = foam_colour.rgb;
		ROUGHNESS = 0.28;
		SPECULAR = 0.15;
		METALLIC = 0.0;
		float soft_disc = 1.0 - smoothstep(0.12, 1.0, dot(drop_corner, drop_corner));
		ALPHA = 0.64 * soft_disc * smoothstep(0.01, 0.08, drop_life)
			* (1.0 - smoothstep(0.90, 1.0, drop_life));
	} else {
		// Break up long parallel lines: clear gaps, independently phased
		// flowing packets and fine bright beads communicate moving water.
		float flow = UV.y * 48.0 - effect_time * (22.0 + 3.0 * sin(phase)) + phase * 19.0;
		float packet = smoothstep(0.35, 0.90, sin(flow + sin(UV.y * 11.0 + phase) * 0.65));
		float bead = pow(max(0.0, cos(flow * 1.83 + phase)), 7.0);
		float foam = clamp(packet * 0.65 + bead * 0.30 + splash * 0.40, 0.0, 1.0);
		ALBEDO = mix(stream_colour.rgb, foam_colour.rgb, foam);
		ROUGHNESS = 0.20 + foam * 0.10;
		SPECULAR = 0.65;
		METALLIC = 0.0;
		float fade = (1.0 - splash) + splash * (1.0 - smoothstep(0.35, 1.0, UV.y));
		ALPHA = (0.010 + packet * 0.28 + bead * 0.12) * fade;
	}
}
