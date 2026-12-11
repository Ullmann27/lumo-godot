shader_type sky;
// Abendhimmel des Sternwarten-Gipfels: Verlauf vom warmen Horizont zum blauen Zenit,
// feste Sterne (Zellrauschen auf der Blickrichtung) und ein Mond. Keine Zeitabhängigkeit:
// der Himmel wird nur einmal für das Umgebungslicht gerechnet.
uniform vec3 zenith : source_color = vec3(0.10, 0.16, 0.42);
uniform vec3 horizon : source_color = vec3(1.0, 0.72, 0.52);
uniform vec3 ground : source_color = vec3(0.20, 0.24, 0.36);
uniform vec3 moon_direction = vec3(-0.45, 0.55, -0.70);
uniform float star_amount = 0.02;
uniform float star_glow = 1.8;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 colour = mix(horizon, zenith, pow(up, 0.42));
	if (dir.y < 0.0) {
		colour = mix(horizon, ground, clamp(-dir.y * 5.0, 0.0, 1.0));
	}
	vec3 grid = dir * 70.0;
	vec3 cell = floor(grid);
	vec3 local = fract(grid) - 0.5;
	float seed = hash(cell);
	float star = step(1.0 - star_amount, seed) * smoothstep(0.22, 0.0, length(local));
	star *= smoothstep(0.08, 0.45, dir.y) * (0.5 + 0.5 * hash(cell + 7.0));
	colour += vec3(1.0, 0.95, 0.84) * star * star_glow;
	float moon = dot(dir, normalize(moon_direction));
	colour += vec3(1.0, 0.97, 0.88) * (smoothstep(0.9988, 0.9992, moon) * 1.6 + pow(max(moon, 0.0), 220.0) * 0.25);
	COLOR = colour;
}
