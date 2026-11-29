shader_type spatial;
// UVs are authored in metres along the unchanged road and around its vault.
// Uniform branching keeps the two authored wall treatments on one surface.
uniform bool masonry = false;
uniform bool fine_detail = true;
uniform float relief_metres : hint_range(0.0, 0.08) = 0.026;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.88;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise21(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float near_detail = 1.0 - smoothstep(0.05, 0.28, footprint);
	float weather = noise21(p * 0.43);
	float micro = fine_detail ? noise21(p * 2.6) - 0.5 : 0.0;
	float pigment = 1.0;
	float height = 0.0;
	float recess = 0.0;
	if (masonry) {
		// The offset courses wrap the vault continuously; no screen-space tile.
		float row = floor(p.y / 0.84);
		vec2 brick = vec2(p.x / 1.92 + mod(row, 2.0) * 0.5, p.y / 0.84);
		vec2 cell = floor(brick);
		vec2 edge = min(fract(brick), 1.0 - fract(brick)) * vec2(1.92, 0.84);
		float nearest_edge = min(edge.x, edge.y);
		float aa = max(footprint * 0.75, 0.003);
		float face = smoothstep(0.018 - aa, 0.052 + aa, nearest_edge);
		float block = hash21(cell);
		pigment = mix(0.77, 0.94 + block * 0.11, face);
		pigment *= 0.97 + weather * 0.06 + micro * near_detail * 0.032;
		height = face + (weather - 0.5) * 0.35;
		recess = 1.0 - face;
	} else {
		// Broad mineral bands are subordinate to the original crystal palette.
		float vein = abs(sin(p.y * 1.07 + p.x * 0.16 + weather * 1.8));
		float aa = max(footprint * 0.6, 0.004);
		float seam = 1.0 - smoothstep(0.025 - aa, 0.095 + aa, vein);
		pigment = 0.96 + (weather - 0.5) * 0.16 - seam * 0.09;
		pigment += micro * near_detail * 0.035;
		height = (weather - 0.5) * 0.7 - seam * 0.22;
		recess = seam * 0.35;
	}
	// Retain the original mesh palette and topology. This material does not
	// emit light or touch warning, item, road or collision materials.
	ALBEDO = COLOR.rgb * pigment;
	ROUGHNESS = surface_roughness;
	METALLIC = 0.0;
	SPECULAR = 0.20;
	AO = 1.0 - recess * 0.07;
	if (fine_detail) {
		vec3 n = normalize(NORMAL);
		vec3 dp_x = dFdx(VERTEX);
		vec3 dp_y = dFdy(VERTEX);
		vec3 r_x = cross(dp_y, n);
		vec3 r_y = cross(n, dp_x);
		float determinant = dot(dp_x, r_x);
		vec3 gradient = (dFdx(height) * r_x + dFdy(height) * r_y);
		gradient *= sign(determinant) / max(abs(determinant), 0.000001);
		NORMAL = normalize(n - gradient * relief_metres * near_detail);
	}
}
