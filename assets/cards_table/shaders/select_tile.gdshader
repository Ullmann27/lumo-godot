shader_type canvas_item;
// Hintergrund einer Spielkachel in der Kartenauswahl: Farbverlauf der Spielfarbe,
// Lichtschein hinter dem Kartenfächer, feine Strahlen, Sternenfunkeln und ein
// langsam wandernder Glanzstreifen. motion = 0 hält alles still.
uniform vec3 accent : source_color = vec3(0.58, 0.38, 0.22);
uniform vec2 size_px = vec2(320.0, 120.0);
uniform float corner_px = 12.0;
uniform vec2 glow_px = vec2(70.0, 60.0);
uniform float phase = 0.0;
uniform float motion = 1.0;
uniform float lift = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * size_px;
	vec2 half_size = size_px * 0.5;
	vec2 q = abs(p - half_size) - (half_size - vec2(corner_px));
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_px;
	float mask = 1.0 - smoothstep(-1.0, 0.5, edge);
	float t = TIME * motion;
	// Grundverlauf: links kräftig, rechts tief und ruhig (dort steht der Text).
	float slope = clamp(UV.x * 0.85 + UV.y * 0.3, 0.0, 1.0);
	vec3 colour = mix(accent * 0.78, accent * 0.2 + vec3(0.01, 0.02, 0.06), smoothstep(0.0, 1.0, slope));
	// Lichtschein und Strahlen hinter dem Fächer.
	vec2 from_glow = (p - glow_px) / max(size_px.y, 1.0);
	float glow = exp(-dot(from_glow, from_glow) * 2.2);
	float rays = 0.5 + 0.5 * sin(atan(from_glow.y, from_glow.x) * 16.0 + t * 0.35 + phase * 6.283);
	colour += (accent * 0.75 + vec3(0.22, 0.2, 0.12)) * glow * (0.62 + 0.3 * rays);
	// Sternenfunkeln im dunklen Teil.
	vec2 cell = floor(p / 22.0);
	vec2 inside = fract(p / 22.0) - vec2(0.5);
	float seed = hash(cell + vec2(phase * 31.0, 7.0));
	vec2 jitter = vec2(hash(cell + 3.1), hash(cell + 9.7)) - vec2(0.5);
	float star = smoothstep(0.11, 0.0, length(inside - jitter * 0.6));
	float twinkle = 0.55 + 0.45 * sin(t * (1.2 + seed * 2.0) + seed * 40.0);
	colour += vec3(1.0, 0.95, 0.8) * star * step(0.72, seed) * twinkle * 0.5 * smoothstep(0.25, 0.8, UV.x);
	// Glanz von oben und dunkler Fuß geben der Kachel Wölbung.
	colour += vec3(1.0) * 0.09 * smoothstep(0.5, 0.0, UV.y);
	colour *= 1.0 - 0.22 * smoothstep(0.62, 1.0, UV.y);
	// Wandernder Glanzstreifen.
	float sweep = fract(t / 5.5 + phase) * 2.4 - 0.7;
	float band = smoothstep(0.12, 0.0, abs((UV.x + UV.y * 0.35 * size_px.y / max(size_px.x, 1.0)) - sweep));
	colour += vec3(1.0, 0.97, 0.9) * band * 0.16 * motion;
	// Innenkante in der Spielfarbe.
	float rim = smoothstep(-3.5, -0.5, edge);
	colour = mix(colour, accent * 1.35 + vec3(0.12), rim * 0.55);
	colour += vec3(0.08) * lift;
	COLOR = vec4(colour, mask);
}
