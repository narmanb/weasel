shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Hair-thin ribbons that always face the camera and never get thinner than a pixel.
uniform vec3 sway = vec3(0.0);
uniform vec3 color : source_color = vec3(0.95, 0.90, 0.82);
varying float v_a;
void vertex() {
	float t = UV.x;
	vec3 p = VERTEX + vec3(sway.x + 0.0, sway.y, 0.0) * t * t + vec3(0.0, 0.0, sway.z) * t * t * (0.7 + 0.6 * UV2.x);
	vec4 vp = MODELVIEW_MATRIX * vec4(p, 1.0);
	vec3 td = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 s = normalize(cross(td, normalize(vp.xyz)));
	float w = length(MODELVIEW_MATRIX[0].xyz) * 0.0075 * (1.0 - 0.85 * t);
	float px = -vp.z / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float mn = px * 1.1;
	v_a = clamp(w / mn, 0.18, 1.0) * (1.0 - 0.5 * t);
	vp.xyz += s * UV.y * max(w, mn);
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() { ALBEDO = color; ALPHA = v_a * 0.85; }
