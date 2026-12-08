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
		float m = relief(p * 18.0);
		float basin = smoothstep(0.57, 0.67, m) - smoothstep(0.67, 0.80, m);
		color *= 0.86 + 0.24 * m - 0.23 * basin + 0.11 * relief(p * 70.0);
	} else if (atmosphere_pattern == 2) {
		// A sulfuric cloud deck, not exposed surface geography.
		float swirl = relief(p * vec3(6.0, 3.2, 6.0));
		float filament = sin(p.y * 19.0 + swirl * 5.2 + sin(p.z * 5.0));
		color *= 0.87 + swirl * 0.12 + filament * 0.075;
	} else if (atmosphere_pattern >= 3) {
		float turbulence = sin(p.x * 9.0 + p.z * 5.0) * sin(p.z * 9.0 + p.x);
		float strip = 0.60 * sin(p.y * 38.0 + turbulence * 0.15) + 0.22 * sin(p.y * 83.0);
		float amplitude = atmosphere_pattern == 3 ? 0.14 : (atmosphere_pattern == 4 ? 0.028 : 0.065);
		color *= 1.0 + amplitude * strip;
	}
	float limb = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.6);
	float lit_air = smoothstep(-0.15, 0.37, sun_angle);
	ALBEDO = color * (0.008 + 0.992 * insolation) + atmosphere.rgb * atmosphere.a * limb * lit_air;
}
