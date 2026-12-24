shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// The bare patch where a house used to be: trodden earth, a cracked slab and a dusting of plaster.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray mats : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise, wp.xz * 0.045).r, b = texture(noise, wp.zx * 0.13 + 0.3).r;
	vec2 e = abs(UV - 0.5) * 2.0; float d = max(e.x, e.y) + (a - 0.5) * 0.45 + (b - 0.5) * 0.22;
	vec4 slab = texture(mats, vec3(wp.xz / 4.0, 5.0));
	vec3 earth = vec3(0.115, 0.080, 0.050) * (0.6 + 0.8 * b), floor_ = vec3(0.23, 0.215, 0.19) * slab.r * 2.0 * mix(1.0, 0.45, slab.a);
	vec3 c = mix(earth, floor_, smoothstep(0.44, 0.52, a + (b - 0.5) * 0.4) * smoothstep(0.80, 0.70, d));
	ALBEDO = c; ALPHA = smoothstep(0.95, 0.80, d) * 0.94; ROUGHNESS = 0.97; SPECULAR = 0.1;
}
