shader_type spatial;
render_mode unshaded;

uniform sampler2D surface_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool measured_map = false;
uniform vec4 base_color : source_color = vec4(0.7, 0.6, 0.5, 1.0);
uniform vec4 atmosphere : source_color = vec4(0.0);
uniform vec3 sun_direction;
uniform int atmosphere_pattern = 0;
varying vec3 sphere_direction;
varying vec3 solar_normal;

void vertex() {
	sphere_direction = NORMAL;
	solar_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(27.13, 61.07, 15.41))) * 43758.5453);
}

float relief(vec3 p) {
	vec3 i = floor(p);
	vec3 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(
		mix(mix(hash3(i), hash3(i + vec3(1,0,0)), t.x), mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), t.x), t.y),
		mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), t.x), mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), t.x), t.y),
		t.z);
}

float cloud_bands(vec3 p, int pattern) {
	float wind = relief(p * vec3(8.0, 4.0, 8.0)) - 0.5;
	float wave = sin(p.x * 7.0 + p.z * 11.0) * sin(p.z * 9.0 + p.x);
	float latitude = p.y * 39.0 + 1.15 * wind + 0.35 * wave;
	// Avoid thin shimmer at a distance; keep the broad bands even when small.
	float band = sin(latitude);
	float filaments = sin(latitude * 2.67 + 0.45 * wave)
			* (1.0 - smoothstep(0.22, 1.0, fwidth(latitude)));
	float amplitude = pattern == 3 ? 0.17 : (pattern == 4 ? 0.042 : 0.098);
	return amplitude * (0.66 * band + 0.28 * filaments + 0.34 * wind);
}

void fragment() {
	vec3 p = normalize(sphere_direction);
	float sun_angle = dot(normalize(solar_normal), normalize(sun_direction));
	// Nearly dark night side; the atmosphere alone introduces a short soft terminator.
	float insolation = pow(max(sun_angle, 0.0), 0.72);
	vec3 color = base_color.rgb;
	if (measured_map) {
		color = texture(surface_map, UV).rgb;
	} else if (atmosphere_pattern == 1) {
		// Mercury: original illustrative relief, no geographic claim. Directional sampling has no UV seam.
		float basin = relief(p * 19.0);
		float crater_depth = smoothstep(0.61, 0.80, basin);
		float crater_rim = smoothstep(0.56, 0.65, basin) - smoothstep(0.65, 0.73, basin);
		float grain = relief(p * 73.0) - 0.5;
		grain *= 1.0 - smoothstep(0.25, 1.25, 73.0 * length(fwidth(p)));
		color *= 0.85 + 0.20 * basin + 0.31 * crater_rim - 0.36 * crater_depth + 0.18 * grain;
	} else if (atmosphere_pattern == 2) {
		// A sulfuric cloud deck, not exposed surface geography.
		float swirl = relief(p * vec3(6.0, 3.2, 6.0));
		float filament = sin(p.y * 19.0 + swirl * 5.2 + sin(p.z * 5.0));
		float streak = relief(vec3(p.x * 13.0, p.y * 32.0 + 5.0 * swirl, p.z * 13.0));
		color *= 0.82 + swirl * 0.17 + filament * 0.11 + 0.15 * streak;
	} else if (atmosphere_pattern >= 3) {
		color *= 1.0 + cloud_bands(p, atmosphere_pattern);
	}
	float limb = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.6);
	float lit_air = smoothstep(-0.15, 0.37, sun_angle);
	ALBEDO = color * (0.008 + 0.992 * insolation) + atmosphere.rgb * atmosphere.a * limb * lit_air;
}
