shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.86, 0.78, 0.62);
varying vec2 seed;
void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	seed = fract(MODEL_MATRIX[3].xz * 0.37 + INSTANCE_CUSTOM.xy);
	VERTEX *= s; MODELVIEW_MATRIX = mv;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p);
	float n = texture(noise, UV * 0.22 + seed).r;
	float a = smoothstep(0.95, 0.0, r + (n - 0.5) * 0.7) * 0.75;
	ALBEDO = tint * (0.86 + 0.24 * smoothstep(0.6, -0.6, p.y)) * COLOR.rgb; ALPHA = a * COLOR.a;
}
