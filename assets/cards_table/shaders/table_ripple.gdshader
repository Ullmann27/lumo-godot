shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Lichtring auf dem Tisch, wenn eine Karte aufsetzt oder ein Stich gewonnen
// wird. t läuft von 0 bis 1; der Ring wächst und verblasst dabei.

uniform vec4 tint : source_color = vec4(1.0, 0.84, 0.42, 1.0);
uniform float t = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// Der Ring startet am Kartenrand und läuft nach außen, ein zweiter folgt.
	float radius = mix(0.30, 0.92, t);
	float ring = smoothstep(0.085, 0.0, abs(r - radius));
	float echo = smoothstep(0.05, 0.0, abs(r - radius * 0.72)) * 0.45;
	float inner = smoothstep(radius, 0.0, r) * 0.16;
	float fade = pow(1.0 - t, 1.3);
	float light = clamp(ring + echo, 0.0, 1.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), light * 0.55);
	ALPHA = clamp((light + inner) * fade * tint.a, 0.0, 1.0) * step(r, 1.0);
}
