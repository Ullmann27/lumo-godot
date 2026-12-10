shader_type canvas_item;
// Glanzlauf über die Start-Schaltfläche des Kart-Menüs: ein schräges Lichtband
// wandert in Ruhe über die Fläche, dazu ein ganz leichtes Atmen. Rein additiv,
// nimmt keine Berührung an und ändert keine Größe.
render_mode blend_add;

uniform vec2 size_px = vec2(300.0, 64.0);
uniform float corner_px = 14.0;
uniform float period = 3.6;
// 0 bei „Weniger Bewegung“: kein Band, kein Atmen.
uniform float motion = 1.0;

void fragment() {
	vec2 p = UV * size_px;
	vec2 q = abs(p - size_px * 0.5) - (size_px * 0.5 - vec2(corner_px));
	float distance_to_edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_px;
	float mask = smoothstep(0.5, -1.5, distance_to_edge);
	float along = (p.x + p.y * 0.55) / (size_px.x + size_px.y * 0.55);
	float travel = fract(TIME / period) * 1.7 - 0.35;
	float band = smoothstep(0.085, 0.0, abs(along - travel));
	float breathe = 0.035 + 0.035 * sin(TIME * 1.7);
	COLOR = vec4(vec3(1.0, 0.98, 0.88), (band * 0.40 + breathe) * motion * mask);
}
