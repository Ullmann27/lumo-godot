shader_type spatial;
render_mode cull_disabled;
// Candy icing remains a continuous rainbow. Its response is dielectric glaze,
// not mirror-like coloured metal, so the real daylight preserves the bands.
void fragment() {
	float lane = (UV.x + 5.4) / 10.8;
	vec3 rainbow = 0.34 + 0.26 * cos(6.2831853 * (vec3(0.02, 0.35, 0.68) + lane * 0.78));
	float band_coordinate = lane * 7.0;
	float band_edge_metres = min(fract(band_coordinate), 1.0 - fract(band_coordinate)) * (10.8 / 7.0);
	float footprint = max(length(dFdx(UV)), length(dFdy(UV)));
	float aa = max(footprint * 0.65, 0.002);
	float seams = 1.0 - smoothstep(0.012 - aa, 0.030 + aa, band_edge_metres);
	float sheen = pow(0.5 + 0.5 * sin(UV.y * 0.12 + UV.x * 0.5), 14.0);
	ALBEDO = rainbow * (0.93 + sheen * 0.035) * (1.0 - seams * 0.12);
	ROUGHNESS = 0.36 + sheen * 0.04;
	SPECULAR = 0.38;
	METALLIC = 0.0;
	EMISSION = rainbow * 0.012;
}
