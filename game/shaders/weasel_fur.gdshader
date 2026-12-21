shader_type spatial;
render_mode cull_back, alpha_to_coverage, specular_disabled;

#include "weasel_deform.gdshaderinc"

uniform sampler3D strands : filter_linear_mipmap, repeat_enable;
uniform float shell_first = 0.0;     // 0 = skin, 1.. = fur layers
uniform float shell_count = 16.0;
uniform float fur_length = 0.235;
uniform float fur_density = 1.30;    // strand tiles per sculpt unit
uniform float strand_grow = 0.0;    // coat gets longer on a fat body
uniform float comb = 1.0;
uniform vec3 wind = vec3(0.0);
uniform vec3 col_back : source_color = vec3(0.52, 0.325, 0.195);
uniform vec3 col_tip : source_color = vec3(0.95, 0.75, 0.53);
uniform vec3 col_belly : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 col_dark : source_color = vec3(0.085, 0.045, 0.030);
uniform vec3 col_nose : source_color = vec3(0.30, 0.13, 0.12);
uniform vec3 col_mouth : source_color = vec3(0.62, 0.20, 0.20);
uniform vec3 col_flush : source_color = vec3(1.0, 1.0, 1.0);
uniform float flush = 0.0;

varying vec3 v_fur;      // strand-space coordinate (never touched by jiggle, so fur stays glued on)
varying vec4 v_mask;     // belly, dark, skin, pink
varying vec4 v_misc;     // layer height, crease, ao, clump
varying vec3 v_flow;
varying float v_bend;
varying float v_fine;
varying float v_shine;

void vertex() {
	Rig g;
	g.w_head = CUSTOM2.x; g.w_leg = CUSTOM2.y;
	g.bone = vec3(max(1.0 - CUSTOM2.z - CUSTOM2.w, 0.0), CUSTOM2.z, CUSTOM2.w);
	g.leg = int(CUSTOM3.y * 3.0 + 0.5);
	g.w_jaw = CUSTOM1.w; g.w_ear = CUSTOM3.x; g.brow = CUSTOM3.w;
	g.fat_delta = CUSTOM0.xyz;

	float layer = (shell_first + float(INSTANCE_ID)) / shell_count;
	float len = CUSTOM0.w * fur_length * unit;

	vec3 p = VERTEX;
	vec3 n0 = normalize(mix(NORMAL, CUSTOM1.xyz, face_fat * step(0.001, g.w_head)));
	vec3 t1 = normalize(TANGENT - n0 * dot(TANGENT, n0));
	vec3 t2 = cross(n0, t1);
	float u0 = node_of(p.z);
	Spine s = sample_spine(u0);
	const float e = 0.035;
	float cr, c1, c2;
	vec3 P = pose(p, g, s, u0, cr);
	vec3 A = pose(p + t1 * e, g, s, u0, c1);
	vec3 B = pose(p + t2 * e, g, s, u0, c2);
	vec3 flow = normalize(A - P);
	vec3 n = normalize(cross(A - P, B - P));

	// strand space: continuous over the whole animal, anchored at the head and at each hip
	float gx = mix(s.p.w, 1.0, g.w_head);
	vec3 body_f = vec3(p.xy * gx, (p.z - HEAD_Z) * (p.z < HEAD_Z && p.z > 0.0 ? stretch : 1.0));
	if (p.z <= 0.0) body_f.z -= HEAD_Z * (stretch - 1.0);
	vec3 hip = vec3(p.x > 0.0 ? 0.6 : -0.6, -0.35, g.leg < 2 ? 6.05 : 1.30);
	vec3 leg_f = vec3(hip.xy * gx, (hip.z - HEAD_Z) * stretch) + (p - hip);
	float big = 1.0 + strand_grow * (1.0 - g.w_head) * (1.0 - g.w_leg) * smoothstep(-0.5, 1.0, p.z);
	// hair lies along the comb: stretch each strand's footprint that way
	v_fur = mix(body_f * vec3(1.0, 1.0, 0.52), leg_f * vec3(1.0, 0.55, 1.0), g.w_leg) * fur_density * 1.12;
	len *= big;
	v_fine = smoothstep(0.75, 0.30, CUSTOM0.w);
	// broad tufts so the coat reads as clumps, not a uniform pile
	float cl = sin(v_fur.x * 5.1 + v_fur.y * 2.3) * sin(v_fur.y * 4.7 - v_fur.z * 3.4) * sin(v_fur.z * 5.9 + v_fur.x * 2.1);
	float cl2 = sin(v_fur.x * 2.1 - v_fur.z * 3.7 + 1.7) * sin(v_fur.y * 2.6 + v_fur.z * 1.6);
	float lean = layer * layer;
	vec3 side = cross(n, flow);
	vec3 dir = n * layer * (1.0 + 0.16 * cl) + (flow * comb + side * (0.30 * cl2) + vec3(0.0, -0.22, 0.0) + wind) * lean;
	P += dir * len * (1.0 - 0.35 * cr);

	VERTEX = P;
	NORMAL = n;
	v_flow = (MODELVIEW_MATRIX * vec4(normalize(flow * (0.35 + comb * layer) + n * 0.6), 0.0)).xyz;
	v_mask = COLOR;
	v_misc = vec4(layer, max(cr, 0.0), CUSTOM3.z, cl);
	v_bend = CUSTOM0.w;
}

void fragment() {
	float h = v_misc.x;
	vec2 st = texture(strands, v_fur).rg;
	if (v_fine > 0.01) st = mix(st, texture(strands, v_fur * 2.3 + 0.37).rg, v_fine);
	vec2 tuft = texture(strands, v_fur * vec3(0.33, 0.33, 0.24) + vec3(0.13, 0.41, 0.77)).rg;     // clumps of hair
	float tf = mix(tuft.x * 1.9, 0.75, v_fine);
	float skin = smoothstep(0.3, 0.6, v_mask.z);
	float a = 1.0;
	if (h > 0.0) {
		float tall = mix(0.55, 1.0, st.y) * mix(0.72, 1.08, clamp(tf, 0.0, 1.0));
		float t = h / tall;
		a = (st.x - 0.10 - t * t * 0.72) * 4.0 + 0.5;
		a *= step(0.02, v_bend) * (1.0 - step(0.5, v_mask.z));
	}
	ALPHA = clamp(a, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = v_fur.xy * 128.0;
	v_shine = 0.35 + 1.1 * st.y * clamp(tf, 0.3, 1.0);
	float jitter = st.y - 0.5;
	float belly = smoothstep(0.40, 0.60, v_mask.x + jitter * 0.36 + (tuft.y - 0.5) * 0.30 + 0.06 * v_misc.w);
	float dark = smoothstep(0.05, 0.95, v_mask.y + jitter * 0.30 * h);
	float tip = smoothstep(0.25, 1.0, h);
	vec3 back = mix(col_back, col_tip, tip * (0.20 + 0.42 * st.y + 0.30 * clamp(tf, 0.0, 1.0)));
	back = mix(back, back * vec3(1.10, 0.92, 0.80), tuft.y * 0.6);
	vec3 bel = mix(col_belly * vec3(0.80, 0.66, 0.52), col_belly, 0.35 + 0.65 * tip);
	vec3 col = mix(back, bel, belly);
	col = mix(col, mix(col_dark, col_dark * 2.2, tip * st.y), dark);
	col *= (0.92 + 0.20 * jitter) * mix(0.86, 1.05, clamp(tf, 0.0, 1.0));
	// light dies off towards the roots, in the creases and in the tucked-away places
	float root = mix(0.38, 1.0, pow(h, 0.70));
	float occ = root * mix(1.0, 0.58, v_misc.y) * mix(0.35, 1.0, v_misc.z);
	vec3 pinkc = mix(col_nose, col_mouth, v_mask.w);
	col = mix(col * mix(vec3(0.62, 0.42, 0.34), vec3(1.0), occ) * mix(0.45, 1.0, occ), pinkc * mix(0.35, 1.0, v_misc.z), skin);
	col = mix(col, col_flush, flush * 0.6);
	ALBEDO = col;
	ROUGHNESS = mix(0.85, 0.28, skin);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	AO = mix(occ, 1.0, skin * 0.5);
	AO_LIGHT_AFFECT = 0.0;
	// soft sky-lit fuzz around the silhouette
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * rim * 0.22 * h * (1.0 - skin) * occ;
}

void light() {
	float skin = smoothstep(0.3, 0.6, v_mask.z);
	vec3 T = normalize(v_flow);
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.32) / 1.32, 0.0, 1.0);
	wrap *= wrap * 0.35 + 0.65;
	float tdl = dot(T, LIGHT);
	float strand = sqrt(max(1.0 - tdl * tdl, 0.0));
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	vec3 H = normalize(LIGHT + VIEW);
	vec3 fur = lit * wrap * mix(1.0, strand, 0.45);
	// light glowing through the tips when back-lit
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 3.0) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	fur += lit * back * 1.6 * v_misc.x;
	DIFFUSE_LIGHT += mix(fur, lit * clamp(ndl * 0.8 + 0.2, 0.0, 1.0), skin);
	// two silky highlights that run along the coat
	float tdh = dot(normalize(T + NORMAL * 0.10), H);
	float tdh2 = dot(normalize(T - NORMAL * 0.18), H);
	float s1 = pow(sqrt(max(1.0 - tdh * tdh, 0.0)), 160.0) * 0.05 * v_shine;
	float s2 = pow(sqrt(max(1.0 - tdh2 * tdh2, 0.0)), 30.0) * 0.17 * v_shine;
	float gate = clamp(ndl * 2.0 + 0.3, 0.0, 1.0) * v_misc.x * (1.0 - v_misc.y * 0.8);
	vec3 sf = lit * (vec3(s1) + s2 * ALBEDO * 2.2) * gate;
	float wet = pow(max(dot(NORMAL, H), 0.0), 70.0) * 1.6 * step(0.0, ndl);
	SPECULAR_LIGHT += mix(sf, lit * wet, skin);
}
