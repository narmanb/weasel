shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// The bare patch where a house used to be: dust, broken floor and a ragged edge.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 a = texture(noise, wp.xz * 0.05), b = texture(noise, wp.xz * 0.31);
	vec2 e = abs(UV - 0.5) * 2.0; float d = max(e.x, e.y) + (a.r - 0.5) * 0.35 + (b.g - 0.5) * 0.12;
	vec3 c = mix(vec3(0.33, 0.27, 0.20), vec3(0.46, 0.42, 0.36), smoothstep(0.35, 0.7, a.g)); c *= 0.7 + 0.6 * b.r;
	ALBEDO = c; ALPHA = smoothstep(0.92, 0.72, d) * 0.92; ROUGHNESS = 0.97; SPECULAR = 0.1;
}
