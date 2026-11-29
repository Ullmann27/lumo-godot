shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 spark_tint : source_color = vec4(0.376, 0.808, 1.0, 1.0);
uniform float effect_time = 0.0;
uniform float rearward_speed = 1.2;
uniform float lateral_bias = 0.0;
uniform float charge = 0.0;
uniform float amount = 1.0;
varying float streak_fade;

void vertex() {
	float seed = UV2.x;
	float lifetime = 0.12 + 0.055 * seed;
	float age = fract(effect_time / lifetime + seed * 7.13);
	float seconds = age * lifetime;
	vec3 velocity = vec3((seed - 0.5) * 1.20 + lateral_bias, 0.30 + 0.35 * seed, rearward_speed);
	vec3 tangent = normalize(velocity + vec3(0.0, -4.8 * seconds, 0.0));
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), tangent));
	vec3 up = normalize(cross(tangent, across));
	float length_m = (0.030 + rearward_speed * 0.038) * (1.0 - 0.65 * age);
	float width_m = (0.007 + 0.005 * seed) * (1.0 + charge * 0.10);
	vec3 center = velocity * seconds + vec3(0.0, -2.4 * seconds * seconds, 0.0);
	center.y = max(center.y, 0.004);
	VERTEX = center + tangent * VERTEX.z * length_m + across * VERTEX.x * width_m + up * VERTEX.y * width_m;
	streak_fade = (1.0 - smoothstep(0.45, 1.0, age)) * step(seed, amount);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.20, 0.50, abs(UV.x - 0.5));
	float ends = 1.0 - smoothstep(0.25, 0.50, abs(UV.y - 0.5));
	ALBEDO = spark_tint.rgb * (0.70 + 0.10 * charge);
	ALPHA = streak_fade * edge * ends * 0.92;
}
