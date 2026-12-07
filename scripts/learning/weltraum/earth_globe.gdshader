shader_type spatial;
render_mode unshaded;

uniform sampler2D earth_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_direction = vec3(-0.49, 0.31, 0.82);
varying vec3 world_normal;

void vertex() {
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base = texture(earth_map, UV).rgb;
	float sunlight = smoothstep(-0.17, 0.42, dot(normalize(world_normal), normalize(sun_direction)));
	float limb = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.2);
	vec3 night = base * vec3(0.19, 0.27, 0.46) + vec3(0.007, 0.012, 0.025);
	vec3 day = base * 1.05;
	ALBEDO = mix(night, day, sunlight) + vec3(0.08, 0.27, 0.54) * limb * (0.25 + 0.75 * sunlight);
}
