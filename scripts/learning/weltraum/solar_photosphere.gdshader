shader_type spatial;
render_mode unshaded;
varying vec3 sphere_direction;

void vertex() {
	sphere_direction = NORMAL;
}

void fragment() {
	vec3 p = normalize(sphere_direction);
	float granulation = sin(p.x*92.0+sin(p.z*91.0))*sin(p.z*117.0+sin(p.y*83.0))*sin(p.y*111.0+sin(p.x*79.0));
	float patch = sin(p.x*14.0+sin(p.z*14.0)*1.3)*sin(p.y*19.0+sin(p.x*12.0));
	float cos_theta = max(0.0, dot(normalize(NORMAL), normalize(VIEW)));
	float limb_darkening = 0.53 + 0.47 * cos_theta;
	float detail = 0.94 + granulation*0.055 + patch*0.055;
	ALBEDO = vec3(1.0, 0.72, 0.32) * limb_darkening * detail;
}
