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
	float sun_angle = dot(normalize(world_normal), normalize(sun_direction));
	float daylight = pow(max(0.0, sun_angle), 0.58);
	float horizon = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float scatter = smoothstep(-0.12, 0.39, sun_angle);
	vec3 night = base * vec3(0.018, 0.026, 0.05);
	vec3 exposed = base * daylight * vec3(1.04, 1.02, 0.98);
	// The narrower blue limb reads as atmosphere, not a halo over dark oceans.
	vec3 air = vec3(0.026, 0.13, 0.31) * pow(horizon, 3.1)
			+ vec3(0.054, 0.19, 0.34) * pow(horizon, 11.0);
	ALBEDO = night + exposed + air * scatter;
}
