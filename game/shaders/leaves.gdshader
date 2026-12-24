shader_type spatial;
render_mode cull_disabled, specular_disabled, alpha_to_coverage;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.10, 0.20, 0.05);
uniform vec3 light_ : source_color = vec3(0.46, 0.58, 0.16);
uniform float shake = 0.0;
global uniform vec4 focus;        // xyz weasel, w clear radius: leaves never block the view of him
varying vec4 v_c;
varying flat float v_h;
uniform float vary = 0.0;         // every tree its own green
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float g = textureLod(noise, w.xz * 0.02 + TIME * vec2(0.035, 0.02), 0.0).r - 0.4;
	float f = sin(TIME * 4.0 + COLOR.r * 40.0 + w.x);
	VERTEX += vec3(g * 0.22 + f * 0.012, f * 0.010, g * 0.12) * smoothstep(0.0, 2.0, VERTEX.y);
	VERTEX += vec3(sin(TIME * 34.0 + COLOR.r * 9.0), cos(TIME * 29.0 + COLOR.r * 7.0), 0.0) * shake * 0.07;
	v_c = COLOR; v_h = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 cam = CAMERA_POSITION_WORLD; vec3 ab = focus.xyz - cam; vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = clamp(dot(q - cam, ab) / dot(ab, ab), 0.0, 1.0);
	v_c.a = smoothstep(focus.w * 0.7, focus.w * 1.5, length(q - cam - ab * t) + step(0.98, t) * 9.0);
}
float leaf(vec2 p) {            // a sprig of five leaflets
	float d = 1.0;
	for (int i = 0; i < 5; i++) {
		float a = (float(i) - 2.0) * 0.72;
		vec2 q = p - vec2(0.0, -0.30 + 0.10 * abs(float(i) - 2.0) * 0.6);
		q = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * q;
		q.y -= 0.34;
		d = min(d, length(q * vec2(2.9, 1.0) * (1.0 + 0.5 * q.y)) - 0.36);
	}
	return d;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = leaf(p) + (1.0 - v_c.a) * 0.6;
	ALPHA = clamp(0.5 - d / max(fwidth(d), 0.02) * 0.7, 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.4; ALPHA_ANTIALIASING_EDGE = 0.3; ALPHA_TEXTURE_COORDINATE = UV * 64.0;
	vec3 c = mix(dark, light_, v_c.g * 0.65 + 0.20 * v_c.r);
	c *= 0.80 + 0.35 * v_c.r; c = mix(c, c * mix(vec3(0.78, 0.92, 0.80), vec3(1.45, 1.12, 0.72), v_h), vary);
	ALBEDO = c; ROUGHNESS = 0.9;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
void light() {
	float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float back = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0) * 0.8;
	DIFFUSE_LIGHT += (d * d + back * vec3(0.9, 1.0, 0.4)) * mix(0.35, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
