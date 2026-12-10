shader_type spatial;
// Additive Lichteffekte der Kart-Startbühne. kind 0: laufender Energiering am
// Drehteller, kind 1: Scheinwerferkegel, kind 2: weicher Lichtfunke (Partikel).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float kind = 0.0;
uniform vec4 tint : source_color = vec4(0.37, 0.89, 1.0, 1.0);
uniform vec4 tint_b : source_color = vec4(1.0, 0.78, 0.35, 1.0);
// 0 bei „Weniger Bewegung“.
uniform float motion = 1.0;

void vertex() {
	if (kind > 1.5) {
		// Partikel immer zur Kamera drehen.
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	vec3 colour = vec3(0.0);
	if (kind < 0.5) {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r = length(p);
		float angle = atan(p.y, p.x);
		// Zwei gegenläufige Strichringe und ein weicher Schein dazwischen.
		float outer = smoothstep(0.035, 0.0, abs(r - 0.86));
		float inner = smoothstep(0.022, 0.0, abs(r - 0.70));
		float dash_a = smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(angle * 14.0 - motion * TIME * 0.9));
		float dash_b = smoothstep(0.55, 0.75, 0.5 + 0.5 * sin(angle * 9.0 + motion * TIME * 0.6));
		float halo = pow(clamp(1.0 - abs(r - 0.78) * 4.2, 0.0, 1.0), 2.0) * 0.16;
		float pulse = 0.85 + motion * 0.15 * sin(TIME * 1.1);
		colour = (tint.rgb * outer * mix(0.35, 1.0, dash_a) + tint_b.rgb * inner * mix(0.25, 1.0, dash_b)
			+ tint.rgb * halo) * pulse;
	} else if (kind < 1.5) {
		// UV.y: 0 oben (weit), 1 unten (Lampe). Kegel wird nach oben dünner im Licht.
		float along = clamp(UV.y, 0.0, 1.0);
		float body = pow(along, 1.3) * 0.55 + 0.05;
		float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
		colour = tint.rgb * body * pow(rim, 1.4) * (0.85 + motion * 0.15 * sin(TIME * 0.5 + tint.r * 6.0));
	} else {
		float d = length(UV - vec2(0.5)) * 2.0;
		float dot_mask = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
		colour = mix(tint.rgb, tint_b.rgb, COLOR.r * 0.0 + 0.5 + 0.5 * sin(TIME * 0.7 + COLOR.a * 12.0)) * dot_mask * COLOR.a;
	}
	ALBEDO = colour;
}
