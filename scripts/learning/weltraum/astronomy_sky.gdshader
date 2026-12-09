shader_type sky;

uniform sampler2D star_survey : source_color, filter_linear, repeat_enable;
uniform float diffuse_gain : hint_range(0.0, 0.3) = 0.18;

void sky() {
	// Preserve the survey's actual directions and point sources. Grade the broad
	// galactic glow separately so it no longer reads as an illuminated gray sky.
	vec2 uv = vec2(SKY_COORDS.x, clamp(SKY_COORDS.y, 0.0015, 0.9985));
	vec2 sample_step = vec2(0.0012, 0.0012);
	vec3 survey = texture(star_survey, uv).rgb;
	vec3 surround = (texture(star_survey, uv + vec2(sample_step.x, 0.0)).rgb
			+ texture(star_survey, uv - vec2(sample_step.x, 0.0)).rgb
			+ texture(star_survey, uv + vec2(0.0, sample_step.y)).rgb
			+ texture(star_survey, uv - vec2(0.0, sample_step.y)).rgb) * 0.25;
	vec3 diffuse = max(vec3(0.0), min(survey, surround) - vec3(0.017)) * diffuse_gain;
	vec3 points = max(vec3(0.0), survey - surround);
	COLOR = clamp(diffuse + points * (1.0 + 1.8 * smoothstep(0.018, 0.28, length(points))), vec3(0.0), vec3(1.0));
}
