shader_type canvas_item;
render_mode unshaded;

// A bounded teaching visualization, not a Schwarzschild/Kerr ray tracer. The separate
// trajectory exercise must remain the source for the three simulated educational outcomes.
uniform sampler2D survey : source_color, filter_linear, repeat_enable;
uniform float panel_aspect = 2.4;
uniform float camera_elevation : hint_range(3.0, 60.0) = 14.0;
uniform bool animate_gas = true;
uniform bool simple_visuals = false;

vec2 tilt(vec2 p) {
	return vec2(0.9916 * p.x - 0.1294 * p.y, 0.1294 * p.x + 0.9916 * p.y);
}

float swirls(vec2 p, float r, float flow) {
	float angle = atan(p.y, p.x);
	float spiral = sin(95.0 * r + 4.0 * angle - flow + sin(9.0 * r - 2.0 * angle) * 1.8);
	float small = simple_visuals ? 0.0 : sin(175.0 * r - 7.0 * angle - flow * 1.6) * sin(21.0 * angle + 74.0 * r);
	return 0.78 + 0.16 * spiral + 0.07 * small;
}

vec3 hot_gas(float r) {
	return mix(vec3(0.92, 0.23, 0.053), vec3(1.0, 0.87, 0.52), exp(-4.3 * max(r - 0.42, 0.0)));
}

void fragment() {
	vec2 q = (UV - vec2(0.5)) * vec2(clamp(panel_aspect, 1.0, 5.0), 1.0) * 2.24;
	vec2 p = tilt(q);
	float d = length(p);
	float shadow_radius = 0.29;
	float aa = max(fwidth(d), 0.0015);
	float outside_shadow = smoothstep(shadow_radius - aa, shadow_radius + aa, d);

	// Change the sampled direction, so the survey structures bend around the silhouette.
	// Falloff and capped radius avoid singularities and leave the far field unchanged.
	float lens_weight = 1.0 - smoothstep(0.37, 1.03, d);
	vec2 apparent = p * (1.0 - 0.12 * lens_weight / (d * d + 0.075));
	float elevation = radians(camera_elevation);
	vec3 sky_ray = normalize(vec3(apparent.x * 0.55, apparent.y * 0.65, 1.0));
	vec2 sample_uv = vec2(0.78 + atan(sky_ray.x, sky_ray.z) / 6.2831853,
		0.44 + asin(clamp(sky_ray.y, -1.0, 1.0)) / 3.1415927 + elevation * 0.045);
	vec3 light = texture(survey, sample_uv).rgb * 0.73;
	light *= outside_shadow;

	// An equatorial disk projected at the current viewing angle. The near side can occlude
	// part of the central shadow, the direct far side cannot.
	float projected_thickness = max(0.075, sin(elevation) * 0.91);
	vec2 plane = vec2(p.x, p.y / projected_thickness);
	float r = length(plane);
	float gas = smoothstep(0.40, 0.49, r) * (1.0 - smoothstep(0.76, 1.04, r));
	gas *= exp(-1.9 * max(r - 0.46, 0.0));
	float flow = animate_gas ? TIME * 0.65 : 0.0;
	float beaming = clamp(0.78 - p.x * 0.32 / max(r, 0.2), 0.32, 1.06);
	float direct = p.y > 0.0 ? 1.0 : outside_shadow;
	light += hot_gas(r) * gas * swirls(plane, r, flow) * beaming * direct;

	// An additional image of the far-side disk appears above/below the shadow. This
	// lightweight analytic arch conveys bending without claiming computed GR lightpaths.
	float arch = sqrt(max(1.0 - (p.x * p.x) / 0.72, 0.0));
	float curve = (0.32 + projected_thickness * 0.23) * arch;
	float ridge = abs(p.y + curve) / (0.013 + projected_thickness * 0.077);
	float inner_arch = abs(p.y - curve * 0.88) / 0.026;
	float taper = 1.0 - smoothstep(0.25, 0.85, abs(p.x));
	float lensed_gas = (exp(-ridge * ridge) * 0.48 + exp(-inner_arch * inner_arch) * 0.19) * taper;
	lensed_gas *= outside_shadow * (0.86 + 0.14 * sin(40.0 * p.x + abs(p.y) * 17.0 - flow));
	light += vec3(1.0, 0.64, 0.25) * lensed_gas;

	float photon_ring = exp(-abs(d - (shadow_radius + 0.013)) / max(0.008, aa * 1.05));
	light += vec3(0.78, 0.42, 0.17) * photon_ring * (0.46 - 0.12 * p.x);
	COLOR = vec4(clamp(light, vec3(0.0), vec3(1.0)), 1.0);
}
