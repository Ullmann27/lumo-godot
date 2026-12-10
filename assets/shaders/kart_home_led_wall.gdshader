shader_type spatial;
// LED-Wand der Kart-Startbühne: zeigt das Bühnenbild der gewählten Strecke, blendet
// beim Streckenwechsel weich über und bewegt das Bild ganz langsam (Kamerafahrt-Gefühl).
// mirror = 1: dieselbe Wand als auslaufende Spiegelung auf dem Hallenboden.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix;

uniform sampler2D image_a : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D image_b : source_color, filter_linear_mipmap, repeat_disable;
uniform float blend = 0.0;
uniform float mirror = 0.0;
// 0 bei „Weniger Bewegung“: Bild und Licht stehen still.
uniform float motion = 1.0;

vec3 picture(vec2 uv) {
	// Langsame Fahrt: unter 0,05 Hz, höchstens 3 % Bildweg.
	float drift = motion * sin(TIME * 0.21);
	float zoom = 0.94 - motion * 0.015 * (0.5 + 0.5 * sin(TIME * 0.13));
	// Die Wand ist breiter als das Bild: in der Mitte steht das ganze Streckenbild,
	// an den Rändern (selten im Blick) läuft es gespiegelt weiter statt zu zerren.
	vec2 centred = (uv - vec2(0.5)) * vec2(zoom * 1.5, zoom) + vec2(0.5 + drift * 0.015, 0.5);
	centred.x = abs(mod(centred.x + 1.0, 2.0) - 1.0);
	vec3 a = texture(image_a, centred).rgb;
	vec3 b = texture(image_b, centred).rgb;
	return mix(a, b, clamp(blend, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV;
	if (mirror > 0.5) {
		// UV.y: 0 an der Wand, 1 am Kart. Gespiegeltes, gestauchtes Bild, das ausläuft.
		float reach = clamp(uv.y, 0.0, 1.0);
		vec3 colour = picture(vec2(uv.x, 1.0 - reach * 0.55));
		float fade = pow(1.0 - reach, 2.2) * 0.42;
		float sides = smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x);
		ALBEDO = colour;
		ALPHA = fade * sides;
	} else {
		vec3 colour = picture(uv);
		// Feines LED-Raster und ein ruhig wanderndes Lichtband.
		float grid = 0.94 + 0.06 * sin(uv.y * 620.0) * sin(uv.x * 1500.0);
		float sweep = motion * 0.10 * smoothstep(0.10, 0.0, abs(fract(uv.x * 0.5 - TIME * 0.045) - 0.5));
		float vignette = smoothstep(0.0, 0.07, uv.x) * smoothstep(1.0, 0.93, uv.x);
		float lift = mix(0.78, 1.0, smoothstep(1.0, 0.25, uv.y));
		ALBEDO = (colour * grid * 1.08 + vec3(sweep)) * mix(0.35, 1.0, vignette) * lift;
	}
}
