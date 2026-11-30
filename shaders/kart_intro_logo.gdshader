shader_type canvas_item;

uniform float sweep : hint_range(-1.0, 2.0) = -1.0;
varying vec4 item_color;

void vertex() {
	item_color = COLOR;
}

void fragment() {
	vec4 original = texture(TEXTURE, UV);
	float edge_x = smoothstep(0.0, 0.055, min(UV.x, 1.0 - UV.x));
	float edge_y = smoothstep(0.0, 0.08, min(UV.y, 1.0 - UV.y));
	float streak = pow(max(0.0, 1.0 - abs(UV.x + UV.y * 0.23 - sweep) / 0.11), 3.0);
	float bright_ink = smoothstep(0.35, 0.8, max(original.r, max(original.g, original.b)));
	vec3 light = vec3(0.28, 0.22, 0.12) * streak * bright_ink;
	COLOR = vec4(original.rgb + light, original.a * edge_x * edge_y) * item_color;
}
