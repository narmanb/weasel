// Everything built by people: painted, bricked, tiled... and, once BITE is on, full of weasel-shaped holes.
// UV2.x = material layer, UV2.y = what it looks like broken (0 brick, 1 concrete, 2 wood, 3 plaster) + 8 glass + 16 paper-thin
uniform sampler2DArray mats : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 blob[12];
varying flat vec2 v_m;
varying vec3 v_o;
varying vec3 v_w;
#include "contact.gdshaderinc"
#ifdef BITE
global uniform vec4 focus;                                     // xyz weasel, w clear radius
uniform sampler3D left : filter_linear, repeat_disable;       // how much of each spot is still there
uniform vec3 grid_lo;
uniform vec3 grid_inv;
uniform float crumble = 0.0;
varying vec4 v_eye;
#endif
#ifdef TINTED
varying flat vec3 v_tint;
#endif
void vertex() {
	v_m = UV2; v_o = VERTEX; v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef TINTED
	v_tint = INSTANCE_CUSTOM.rgb;
#endif
#ifdef BITE
	v_eye.xyz = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	v_eye.w = step(0.01, distance(v_eye.xyz, INV_VIEW_MATRIX[3].xyz));
#endif
}
void fragment() {
	float kind = floor(v_m.y + 0.5), thin = step(15.5, kind); kind -= thin * 16.0;
	float glass = step(7.5, kind); kind -= glass * 8.0;
	float layer = floor(v_m.x + 0.5);
	vec4 m = texture(mats, vec3(UV, layer));
	vec3 col = COLOR.rgb * (m.r * 2.0);
	col = mix(col, layer == 3.0 ? col * vec3(0.55, 0.75, 0.35) : mix(col, vec3(0.62, 0.57, 0.50), layer == 1.0 ? 0.75 : 0.25) * (layer == 4.0 || layer == 9.0 ? 0.35 : 1.0), m.a);
	vec3 n = NORMAL + (TANGENT * (m.g - 0.5) - BINORMAL * (m.b - 0.5)) * 1.7;
	float rough = mix(0.92, 0.62, step(7.5, layer) * step(layer, 8.5)), ao = COLOR.a, spec = 0.25;
#ifdef BITE
	if (v_eye.w < 0.5) {
		vec3 ab = focus.xyz - v_eye.xyz, q = v_w - v_eye.xyz;
		float t = clamp(dot(q, ab) / dot(ab, ab), 0.0, 1.0);
		float solid = max(smoothstep(focus.w * 0.45, focus.w * 0.95, length(q - ab * t)), smoothstep(0.86, 0.95, t));
		if (solid < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * 0.98 + 0.01) discard;
	}
	if (v_w.y < -0.4) discard;
	vec3 size = kind < 0.5 ? vec3(0.55, 0.25, 0.55) : (kind < 1.5 ? vec3(0.8, 0.7, 0.8) : (kind < 2.5 ? vec3(0.45, 0.45, 0.45) : vec3(0.9)));
	vec3 blk = floor((v_o + vec3(0.0, 0.0, 0.0)) / size) ;
	float chip = fract(sin(dot(blk, vec3(12.99, 78.23, 37.72))) * 43758.55);                   // breaks brick by brick, lump by lump
	float grain = texture(noise, vec2(v_o.x + v_o.z * 0.7, v_o.y + v_o.z * 0.4) * 0.21).r;
	float here = textureLod(left, (v_o - grid_lo) * grid_inv, 0.0).r + (chip - 0.5) * 0.10 + (grain - 0.5) * 0.22 - crumble * (0.35 + chip);
	if (here < 0.5) discard;
	float raw = 1.0 - smoothstep(0.53, 0.60, here + (chip - 0.5) * 0.06);
	if (!FRONT_FACING) { if (thin > 0.5) discard; raw = 1.0; }
	if (raw > 0.0) {
		vec3 a = abs(normalize((vec4(NORMAL, 0.0) * VIEW_MATRIX).xyz)); vec2 u = a.y > 0.6 ? v_o.xz : vec2(v_o.x + v_o.z, -v_o.y);
		float l2 = kind < 0.5 ? 1.0 : (kind < 1.5 ? 5.0 : (kind < 2.5 ? 4.0 : 5.0));
		vec4 r = texture(mats, vec3(u / 3.0, l2));
		vec3 c2 = (kind < 0.5 ? vec3(0.50, 0.17, 0.10) : (kind < 1.5 ? vec3(0.44, 0.41, 0.37) : (kind < 2.5 ? vec3(0.62, 0.38, 0.17) : vec3(0.60, 0.54, 0.45)))) * r.r * 2.0;
		c2 = mix(c2, vec3(0.45, 0.41, 0.36), r.a * 0.8);
		col = mix(col, c2 * (FRONT_FACING ? 1.0 : 0.72), raw * (1.0 - glass * float(FRONT_FACING))); rough = mix(rough, 0.95, raw); glass *= 1.0 - raw;
	}
	if (!FRONT_FACING) n = -n;
#endif
#ifdef TINTED
	col *= v_tint;
#endif
	if (glass > 0.5) { rough = 0.08; spec = 0.9; col *= 0.55 + 0.7 * smoothstep(0.35, 0.7, texture(noise, v_w.xy * 0.02 + v_w.z * 0.013).r); }
	NORMAL = normalize(n);
	float under = v_w.y < 0.35 ? contact(v_w, blob) : 1.0;
	ALBEDO = col * 0.84 * mix(1.0, ao, 0.45) * under; AO = ao; AO_LIGHT_AFFECT = 0.25; ROUGHNESS = rough; SPECULAR = spec;
}
