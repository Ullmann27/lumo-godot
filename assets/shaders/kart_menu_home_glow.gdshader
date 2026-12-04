shader_type spatial;
// Ruhiges Zusatzlicht für die Kart-Startbühne: ein Lichtteich unter dem Kart
// (horizon = 0) oder ein Horizontschein an der Rückwand (horizon = 1).
// Rein additiv und unbeleuchtet; ersetzt keine Geometrie und keine Figur.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 inner_color : source_color = vec4(0.35, 0.80, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.16, 0.25, 0.95, 1.0);
uniform float strength = 1.0;
uniform float horizon = 0.0;
// 0 bei „Weniger Bewegung“: dann bleibt das Licht völlig ruhig.
uniform float motion = 1.0;

void fragment() {
	float mask;
	if (horizon > 0.5) {
		float rise = clamp(UV.y, 0.0, 1.0);
		float side = clamp(1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.4), 0.0, 1.0);
		mask = pow(rise, 2.6) * side;
	} else {
		float distance_to_centre = length(UV - vec2(0.5)) * 2.0;
		mask = pow(clamp(1.0 - distance_to_centre, 0.0, 1.0), 1.7);
	}
	float breathe = 1.0 + motion * 0.07 * sin(TIME * 0.65);
	ALBEDO = mix(outer_color.rgb, inner_color.rgb, mask) * mask * strength * breathe;
}
