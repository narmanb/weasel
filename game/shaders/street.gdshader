shader_type spatial;
render_mode cull_back;
// Cars, bins, gnomes: sculpted colour, a paint colour per instance, and razor-sharp window edges from a distance stored in UV.
// INSTANCE_CUSTOM = paint rgb + how squashed it is just now
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 wheel = vec4(0.0);          // front z, rear z, radius, how far out
uniform int car = 0;                     // 1 hatchback, 2 pickup, 3 van, 4 bus: windows, trim and lamps are worked out per pixel, so they stay sharp however close
float rb(vec3 p, vec3 c, vec3 h, float r) { vec3 q = abs(p - c) - h + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float el(vec3 p, vec3 c, vec3 r) { vec3 q = p - c; float a = length(q / r), b = length(q / (r * r)); return a * (a - 1.0) / max(b, 0.0001); }
vec3 marks(vec3 p) {                      // distance to glass, to black trim, to lamps
	float ax = abs(p.x), az = abs(p.z), x = p.x, y = p.y, z = p.z; vec3 m = vec3(ax, y, z); float g = 9.0, t = 9.0, l = 9.0;
	if (car == 1) {
		float s = min(rb(vec3(0.0, y, z - 0.22 * (2.3 - y)), vec3(0.0, 2.13, 0.22), vec3(1.0, 0.36, 0.66), 0.14), rb(vec3(0.0, y, z - 0.12 * (y - 2.3)), vec3(0.0, 2.13, -1.28), vec3(1.0, 0.36, 0.60), 0.14));
		g = min(max(s, 1.0 - ax), max(rb(vec3(x, y, 0.0), vec3(0.0, 2.13, 0.0), vec3(1.12, 0.40, 1.0), 0.16), 0.75 - abs(z + 0.55)));
		l = min(length(m - vec3(1.12, 1.18, 3.30)) - 0.32, el(m, vec3(1.32, 1.28, -3.30), vec3(0.26, 0.20, 0.3))); t = rb(p, vec3(0.0, 1.10, 3.35), vec3(0.62, 0.13, 0.3), 0.08);
		t = min(t, max(abs(y - 0.62) - 0.20, 3.22 - az));
	} else if (car == 2) {
		float s = min(rb(vec3(0.0, y, z - 0.22 * (2.6 - y)), vec3(0.0, 2.58, 0.85), vec3(1.0, 0.36, 0.58), 0.1), rb(vec3(0.0, y, z), vec3(0.0, 2.58, -0.52), vec3(1.0, 0.36, 0.52), 0.1));
		g = min(max(s, 1.05 - ax), max(rb(vec3(x, y, 0.0), vec3(0.0, 2.58, 0.0), vec3(1.25, 0.38, 1.0), 0.12), 0.9 - abs(z - 0.35)));
		l = min(rb(m, vec3(1.36, 1.42, 4.35), vec3(0.26, 0.2, 0.3), 0.08), rb(m, vec3(1.60, 1.38, -4.35), vec3(0.14, 0.28, 0.3), 0.05)); t = rb(p, vec3(0.0, 1.40, 4.35), vec3(0.92, 0.22, 0.3), 0.06);
		t = min(t, max(abs(y - 0.62) - 0.20, 4.27 - az));
	} else if (car == 3) {
		float s = max(rb(vec3(0.0, y, z - 0.45 * (2.6 - y)), vec3(0.0, 2.72, 2.15), vec3(1.0, 0.44, 0.72), 0.12), 1.2 - ax), f = max(rb(vec3(x, y, 0.0), vec3(0.0, 2.62, 0.0), vec3(1.42, 0.56, 1.0), 0.14), 2.7 - z);
		g = min(min(s, f), max(rb(vec3(ax, y, 0.0), vec3(0.72, 2.75, 0.0), vec3(0.55, 0.42, 1.0), 0.1), z + 3.8));
		l = min(rb(m, vec3(1.36, 1.28, 4.3), vec3(0.28, 0.22, 0.35), 0.1), rb(m, vec3(1.68, 1.55, -4.3), vec3(0.12, 0.45, 0.3), 0.05)); t = min(rb(p, vec3(0.0, 1.22, 4.3), vec3(0.85, 0.15, 0.35), 0.06), max(y - 0.92, 0.2 - ax));
		t = min(t, max(abs(y - 0.62) - 0.20, 4.17 - az));
	} else {
		float zz = clamp(floor((z + 7.9) / 2.05), 0.0, 7.0), r = z + 7.9 - zz * 2.05 - 1.02;
		float a = rb(vec3(0.0, y, r), vec3(0.0, 2.85, 0.0), vec3(1.0, 0.62, 0.86), 0.14), b = rb(vec3(0.0, y, r), vec3(0.0, 5.55, 0.0), vec3(1.0, 0.62, 0.86), 0.14);
		float f = min(rb(vec3(x, y, 0.0), vec3(0.0, 5.55, 0.0), vec3(1.85, 0.62, 1.0), 0.2), rb(vec3(x, y, 0.0), vec3(0.0, 2.75, 0.0), vec3(1.85, 0.85, 1.0), 0.2));
		g = min(max(min(a, b), 1.6 - ax), max(f, 7.9 - az)); l = min(length(m - vec3(1.65, 1.35, 8.6)) - 0.34, rb(m, vec3(1.9, 1.5, -8.6), vec3(0.16, 0.4, 0.3), 0.06));
		t = min(abs(y - 4.25) - 0.17, max(abs(y - 0.85) - 0.20, 8.47 - az));
	}
	return vec3(g, t, l);
}
varying flat vec3 v_tint;
varying float v_gloss;
varying vec3 v_o;
varying float v_side;
varying vec3 v_w;
varying vec4 v_eye;
global uniform vec4 focus;
#include "see.gdshaderinc"
void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_eye.xyz = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; v_eye.w = step(0.01, distance(v_eye.xyz, INV_VIEW_MATRIX[3].xyz));
	v_tint = INSTANCE_CUSTOM.rgb; v_gloss = COLOR.a; v_o = VERTEX; v_side = abs(NORMAL.x);
	float s = INSTANCE_CUSTOM.a; VERTEX.xz *= 1.0 + s * 0.4; VERTEX.y *= 1.0 - s;
}
void fragment() {
	if (veiled(v_w, v_eye, focus, FRAGCOORD.xy, 0.90)) discard;
	vec3 c = COLOR.rgb * mix(vec3(1.0), v_tint, UV.x);
	float hub = 0.0, v_gl = v_gloss;
	if (wheel.z > 0.0 && abs(v_o.x) > wheel.w - 0.62) {
		float r = length(vec2(v_o.y - wheel.z, v_o.z > 0.0 ? v_o.z - wheel.x : v_o.z - wheel.y)) / wheel.z, e = fwidth(r);
		if (UV.x > 0.5) { float arch = clamp((1.22 - r) / e + 0.5, 0.0, 1.0) * smoothstep(0.45, 0.55, v_side); c = mix(c, vec3(0.010), arch); v_gl *= 1.0 - arch; }      // the wheel arch is painted on
		else hub = clamp((0.60 - r) / e + 0.5, 0.0, 1.0); c = mix(c, vec3(0.42, 0.44, 0.46) * (r < 0.20 || r > 0.50 ? 1.0 : 0.62), hub);
	}
	vec3 d = car > 0 ? marks(v_o) : vec3(9.0); vec3 w = max(fwidth(v_o.x) + fwidth(v_o.y) + fwidth(v_o.z), 0.002) * vec3(0.75);
	vec3 k = clamp(0.5 - d / w, 0.0, 1.0);                       // glass, trim, lamps
	float rim = clamp(0.5 - (d.x - 0.055) / w.x, 0.0, 1.0);
	c = mix(c, vec3(0.012), max(rim * 0.9, k.y)); 
	c = mix(c, vec3(0.045, 0.075, 0.095), k.x);
	vec3 lampc = v_o.z > 0.0 ? vec3(1.0, 0.93, 0.74) : vec3(0.75, 0.03, 0.02);
	c = mix(c, lampc, k.z);
	ALBEDO = c * 0.86; EMISSION = lampc * k.z * 0.35;
	float g = mix(max(v_gl, hub * 0.7), 1.0, k.x);
	ROUGHNESS = mix(mix(0.95, 0.24, g), 0.05, k.x); SPECULAR = mix(mix(0.12, 0.55, g), 0.9, k.x);
	CLEARCOAT = 0.0;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0); EMISSION += mix(vec3(0.0), vec3(0.55, 0.62, 0.66), f * g * 0.18 * smoothstep(0.0, 0.5, (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y));
}
