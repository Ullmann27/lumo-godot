shader_type spatial;
render_mode cull_disabled;
uniform vec4 stone_color : source_color = vec4(0.64, 0.46, 0.30, 1.0);
uniform float strata_strength : hint_range(0.0, 1.0) = 0.07;
uniform float vegetation_cover : hint_range(0.0, 1.0) = 0.0;
uniform float weathering : hint_range(0.0, 0.5) = 0.20;
varying vec3 world_position;
varying vec3 world_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float rock_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(cell), hash31(cell + vec3(1.0, 0.0, 0.0)), f.x),
		mix(hash31(cell + vec3(0.0, 1.0, 0.0)), hash31(cell + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash31(cell + vec3(0.0, 0.0, 1.0)), hash31(cell + vec3(1.0, 0.0, 1.0)), f.x),
		mix(hash31(cell + vec3(0.0, 1.0, 1.0)), hash31(cell + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void fragment() {
	vec3 p = world_position;
	float broad = rock_noise(p * 0.055);
	float middle = rock_noise(p * 0.43 + vec3(0.0, broad, 0.0));
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float relief_fade = 1.0 - smoothstep(0.25, 1.6, footprint);
	float contour = p.y * 0.18 + broad * 2.6;
	float strata = smoothstep(0.10, 0.50, abs(sin(contour)));
	float grain_fade = 1.0 - smoothstep(0.02, 0.09, max(length(dFdx(p)), length(dFdy(p))));
	float grain = hash31(floor(p * 20.0)) - 0.5;
	vec3 pigment = stone_color.rgb * (0.97 + (broad - 0.5) * 0.17 + (middle - 0.5) * 0.11 - (1.0 - strata) * strata_strength + grain * grain_fade * 0.055);
	float plants = smoothstep(0.57, 0.84, normalize(world_normal).y) * vegetation_cover;
	ALBEDO = mix(pigment, vec3(0.10, 0.23, 0.07), plants);
	// A world-metre surface gradient adds bounded weathering to real facets.
	// Derivatives fade before subpixel detail can shimmer in racing views.
	vec3 view_position = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 dp_x = dFdx(view_position);
	vec3 dp_y = dFdy(view_position);
	vec3 n = normalize(NORMAL);
	vec3 r_x = cross(dp_y, n);
	vec3 r_y = cross(n, dp_x);
	float determinant = dot(dp_x, r_x);
	vec3 gradient = (dFdx(middle) * r_x + dFdy(middle) * r_y);
	gradient *= sign(determinant) / max(abs(determinant), 0.000001);
	NORMAL = normalize(n - gradient * weathering * relief_fade);
	ROUGHNESS = 0.91;
	METALLIC = 0.0;
	SPECULAR = 0.22;
}
