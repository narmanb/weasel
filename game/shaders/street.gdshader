shader_type spatial;
render_mode cull_back;
// Cars, bins, gnomes: sculpted colour, a paint colour per instance, and razor-sharp window edges from a distance stored in UV.
// INSTANCE_CUSTOM = paint rgb + how squashed it is just now
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 wheel = vec4(0.0);          // front z, rear z, radius, how far out
varying flat vec3 v_tint;
varying float v_gloss;
varying vec3 v_o;
varying vec3 v_w;
varying vec4 v_eye;
global uniform vec4 focus;
#include "see.gdshaderinc"
void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_eye.xyz = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; v_eye.w = step(0.01, distance(v_eye.xyz, INV_VIEW_MATRIX[3].xyz));
	v_tint = INSTANCE_CUSTOM.rgb; v_gloss = COLOR.a; v_o = VERTEX;
	float s = INSTANCE_CUSTOM.a; VERTEX.xz *= 1.0 + s * 0.4; VERTEX.y *= 1.0 - s;
}
void fragment() {
	if (veiled(v_w, v_eye, focus, FRAGCOORD.xy, 0.90)) discard;
	vec3 c = COLOR.rgb * mix(vec3(1.0), v_tint, UV.x);
	float hub = 0.0;
	if (wheel.z > 0.0 && abs(v_o.x) > wheel.w - 0.62) {
		float r = length(vec2(v_o.y - wheel.z, v_o.z > 0.0 ? v_o.z - wheel.x : v_o.z - wheel.y)) / wheel.z, e = fwidth(r);
		c = mix(c, vec3(0.012), clamp((1.19 - r) / e + 0.5, 0.0, 1.0));
		c = mix(c, vec3(0.03, 0.03, 0.032) * (r > 0.86 ? 0.6 : 1.0), clamp((1.0 - r) / e + 0.5, 0.0, 1.0));
		hub = clamp((0.60 - r) / e + 0.5, 0.0, 1.0); c = mix(c, vec3(0.42, 0.44, 0.46) * (r < 0.20 || r > 0.50 ? 1.0 : 0.62), hub);
	}
	vec3 d = vec3(UV.y, UV2.x, UV2.y); vec3 w = max(fwidth(d), vec3(0.002));
	vec3 k = clamp(0.5 - d / w, 0.0, 1.0);                       // glass, trim, lamps
	float rim = clamp(0.5 - (d.x - 0.055) / w.x, 0.0, 1.0);
	c = mix(c, vec3(0.012), max(rim * 0.9, k.y)); 
	c = mix(c, vec3(0.045, 0.075, 0.095), k.x);
	vec3 lampc = v_o.z > 0.0 ? vec3(1.0, 0.93, 0.74) : vec3(0.75, 0.03, 0.02);
	c = mix(c, lampc, k.z);
	ALBEDO = c * 0.86; EMISSION = lampc * k.z * 0.35;
	float g = mix(v_gloss, 1.0, k.x);
	ROUGHNESS = mix(mix(0.95, 0.24, g), 0.05, k.x); SPECULAR = mix(mix(0.12, 0.55, g), 0.9, k.x);
	CLEARCOAT = 0.0;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0); EMISSION += mix(vec3(0.0), vec3(0.55, 0.62, 0.66), f * g * 0.18);
}
