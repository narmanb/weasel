shader_type spatial;
render_mode cull_back, alpha_to_coverage, specular_disabled;
// Little shell-fur coat for prey. COLOR.a = fur length.
uniform sampler3D strands : filter_linear_mipmap, repeat_enable;
uniform float shell_count = 6.0;
uniform float fur_length = 0.10;
uniform float density = 1.1;
uniform float run = 0.0;
uniform float clock = 0.0;
varying vec3 q; varying float h; varying float ln;
void vertex() {
	h = float(INSTANCE_ID) / shell_count;
	q = VERTEX * density; ln = COLOR.a;
	float z = VERTEX.z;
	vec3 comb = normalize(vec3(0.0, -0.25, -1.0) - NORMAL * dot(vec3(0.0, -0.25, -1.0), NORMAL));
	VERTEX += (NORMAL * h + comb * h * h * 0.8) * COLOR.a * fur_length;
	VERTEX.y += run * (0.10 * sin(clock + z * 1.6) + 0.08);
	VERTEX.x += sin(clock * 0.5 + z * 2.4) * 0.10 * smoothstep(-0.6, -1.9, z) * (0.4 + run);
	VERTEX.z += run * 0.12 * sin(clock + 1.0) * smoothstep(-0.25, -0.40, VERTEX.y) * sign(z);
}
void fragment() {
	vec2 s = texture(strands, q).rg;
	float a = 1.0;
	if (h > 0.0) { float t = h / mix(0.5, 1.0, s.y); a = ((s.x - 0.08 - t * t * 0.7) * 4.0 + 0.5) * step(0.08, ln); }
	ALPHA = clamp(a, 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.35; ALPHA_ANTIALIASING_EDGE = 0.35; ALPHA_TEXTURE_COORDINATE = q.xy * 96.0;
	float root = mix(1.0, mix(0.45, 1.15, h), step(0.08, ln));
	ALBEDO = COLOR.rgb * root * (0.85 + 0.3 * s.y);
	ROUGHNESS = 0.9;
	EMISSION = COLOR.rgb * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.2;
}
void light() { float d = clamp((dot(NORMAL, LIGHT) + 0.3) / 1.3, 0.0, 1.0); DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI; }
