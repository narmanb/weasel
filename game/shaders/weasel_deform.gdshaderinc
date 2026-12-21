// ---- Weasel body deformation -------------------------------------------------------------
// The weasel is a single sculpted surface. Every vertex is re-posed on the GPU from a live
// spine: position, frame, girth, jiggle, fat rolls, head/jaw/ears and four legs.

const int NODES = 60;
const float HEAD_Z = 8.4;
const float TAIL_Z = -5.4;
const float TAIL_NODES = 14.0;
const float TRUNK_NODES = 39.0;

uniform vec4 spine_p[60];   // xyz position, w girth multiplier
uniform vec4 spine_q[60];   // orientation quaternion
uniform vec4 spine_j[60];   // xyz jiggle offset (local), w radial pulse
uniform vec4 spine_r[60];   // x roll phase, y roll depth, z local fatness, w ground height
uniform vec4 spine_k[60];   // xy curvature (local), z roll seed, w unused
uniform mat4 head_m;
uniform mat4 leg_m[12];
uniform vec2 ear_rot;       // left/right ear swing
uniform vec2 ear_fold;
uniform float jaw;          // 0 shut .. 1 wide open
uniform float face_fat;
uniform float unit = 0.1;   // world size of one sculpt unit
uniform float stretch = 1.0;
uniform vec4 face_expr;     // x brow raise, y cheek puff, z nose wiggle, w sniff

struct Spine { vec4 p; vec4 q; vec4 j; vec4 r; vec4 k; vec4 dp; vec4 dq; vec4 dj; vec4 dr; };

float node_of(float z) {
	return z < 0.0 ? (z - TAIL_Z) / -TAIL_Z * TAIL_NODES : TAIL_NODES + z / HEAD_Z * TRUNK_NODES;
}

Spine sample_spine(float u) {
	u = clamp(u, 1.0, float(NODES) - 2.0);
	int i = int(floor(u + 0.5));
	i = clamp(i, 1, NODES - 2);
	float t = u - float(i);
	vec3 w = vec3(0.5 * (0.5 - t) * (0.5 - t), 0.75 - t * t, 0.5 * (0.5 + t) * (0.5 + t));
	vec3 d = vec3(t - 0.5, -2.0 * t, 0.5 + t);
	Spine s;
	vec4 a = spine_p[i - 1], b = spine_p[i], c = spine_p[i + 1];
	s.p = a * w.x + b * w.y + c * w.z; s.dp = a * d.x + b * d.y + c * d.z;
	a = spine_q[i - 1]; b = spine_q[i]; c = spine_q[i + 1];
	s.q = a * w.x + b * w.y + c * w.z; s.dq = a * d.x + b * d.y + c * d.z;
	a = spine_j[i - 1]; b = spine_j[i]; c = spine_j[i + 1];
	s.j = a * w.x + b * w.y + c * w.z; s.dj = a * d.x + b * d.y + c * d.z;
	a = spine_r[i - 1]; b = spine_r[i]; c = spine_r[i + 1];
	s.r = a * w.x + b * w.y + c * w.z; s.dr = a * d.x + b * d.y + c * d.z;
	s.k = spine_k[i - 1] * w.x + spine_k[i] * w.y + spine_k[i + 1] * w.z;
	return s;
}

vec3 qrot(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }

float h11(float x) { return fract(sin(x * 12.9898) * 43758.5453); }
float roll_size(float id) { return (mod(id, 2.0) < 0.5 ? 1.0 : 0.70) * (0.88 + 0.24 * h11(id + 3.0)); }

// Fat rolls: big, slightly smaller, big... Folds start at the belly and climb a different distance
// up each flank, lean and wander, so they never read as rings or stripes.
float roll_height(float ph, vec2 dir, out float crease) {
	float low = 0.5 - 0.5 * dir.y;
	float p = ph + 0.42 * low * low + 0.17 * dir.x * sin(ph * 0.9 + 1.0)
		+ 0.17 * sin(2.3 * dir.y + ph * 1.35) + 0.09 * sin(4.1 * dir.y - 2.0 * dir.x + ph * 0.8);
	float c = floor(p + 0.5);
	float x = p - c;
	float f = 1.0 - 2.0 * abs(x);
	float side = dir.x > 0.0 ? 0.0 : 17.0;
	float reach = mix(-0.12, 1.02, h11(c * 1.7 + side));
	float hold = 1.0 - smoothstep(reach - 0.45, reach + 0.26, dir.y);
	float deep = hold * mix(0.78, 1.0, h11(c + 5.0)) * mix(1.0, 0.45, smoothstep(0.1, 0.95, dir.y));
	float body = mix(roll_size(c - 1.0), roll_size(c), smoothstep(-0.42, 0.42, x));
	float cut = deep * pow(f, 3.0);
	crease = deep * pow(f, 9.0);
	return body * (1.0 - cut);
}

float pow2(float x) { return x * x; }

vec3 pose_trunk(vec3 q, Spine s, float du, out float crease) {
	vec4 sp = s.p + s.dp * du;
	vec4 sr = s.r + s.dr * du;
	vec4 sj = s.j + s.dj * du;
	vec4 sq = normalize(s.q + s.dq * du);
	vec2 o = q.xy;
	float rad = max(length(o), 1e-4);
	vec2 dir = o / rad;
	float fat = sr.z;
	float side = 1.0 - dir.y * dir.y;
	float low = 0.5 - 0.5 * dir.y;
	// soft body cross-section: wide flanks, hanging belly, gently flattened back
	o.x *= 1.0 + fat * (0.10 + 0.12 * low);
	o.y *= dir.y > 0.0 ? 1.0 - 0.12 * fat * dir.y : 1.0 + 0.05 * fat;
	float rh = roll_height(sr.x, dir, crease);
	float k = sr.y;
	crease *= clamp(k * 6.0, 0.0, 1.0);
	// the flank hangs over the belly: one long wavering fold that comes and goes
	float lf = (dir.y + 0.50 + 0.13 * sin(sr.x * 1.15 + dir.x * 2.0)) / 0.16;
	float apron = exp(-lf * lf) * smoothstep(0.35, 0.95, fat) * (0.55 + 0.45 * sin(sr.x * 0.9 + dir.x * 1.5 + 0.8));
	apron *= clamp(k * 8.0, 0.0, 1.0);
	rh -= apron * 0.55;
	crease = max(crease, apron * 0.35);
	o *= sp.w * unit * (1.0 + k * (rh - 0.62) + sj.w * (0.45 + 0.55 * low));
	// jiggle hangs from the spine: least on the back, most on the flanks and belly
	float jw = 0.22 + 0.78 * smoothstep(1.0, -0.5, dir.y);
	vec3 lo = vec3(o + sj.xy * jw, sj.z * jw * (0.5 + side * 0.5));
	// inside of a tight bend: fat bunches up instead of folding through itself
	float t = dot(lo.xy, s.k.xy);
	if (t > 0.0) {
		float t2 = t / pow(1.0 + pow2(pow2(t / 0.80)), 0.25);
		lo.xy *= mix(1.0, t2 / t, step(1e-4, t));
	}
	vec3 w = sp.xyz + qrot(sq, lo);
	// rest on the ground: flatten and spread sideways
	float m = 0.32 * unit * (0.4 + sp.w);
	float h = w.y - sr.w;
	if (h < m) {
		float h2 = m * exp((h - m) / m);
		vec3 out_dir = qrot(sq, vec3(lo.x, 0.0, 0.0));
		w.xz += out_dir.xz / (abs(lo.x) + 0.4 * unit * sp.w) * (h2 - h) * 0.42;
		w.y = sr.w + h2;
	}
	return w;
}

vec3 pose_head(vec3 q, vec3 fat_delta, float w_jaw, float w_ear, float brow) {
	vec3 h = q - vec3(0.0, 0.0, HEAD_Z);
	h += fat_delta * face_fat;
	if (w_jaw > 0.0) {
		const vec3 hinge = vec3(0.0, -0.26, 0.95);
		float a = (jaw * 1.55 - 1.0) * 0.4189 * w_jaw;
		float c = cos(a), sn = sin(a);
		vec3 d = h - hinge;
		h = hinge + vec3(d.x, c * d.y - sn * d.z, sn * d.y + c * d.z);
	}
	if (w_ear > 0.0) {
		bool left = q.x > 0.0;
		vec3 base = vec3(left ? 0.70 : -0.70, 0.52, 0.42);
		float a = (left ? ear_rot.x : ear_rot.y) * w_ear;
		float b = (left ? ear_fold.x : ear_fold.y) * w_ear;
		vec3 d = h - base;
		float c = cos(a), sn = sin(a);
		d = vec3(d.x, c * d.y - sn * d.z, sn * d.y + c * d.z);
		c = cos(b); sn = sin(left ? -b : b);
		d = vec3(c * d.x - sn * d.y, sn * d.x + c * d.y, d.z);
		h = base + d;
	}
	h.y += brow * face_expr.x * 0.10;
	float pad = smoothstep(1.7, 2.2, h.z);
	h.y += pad * face_expr.z * 0.035;
	h.x *= 1.0 + pad * face_expr.w * 0.05;
	return (head_m * vec4(h, 1.0)).xyz;
}

struct Rig { float w_head; float w_leg; vec3 bone; int leg; float w_jaw; float w_ear; float brow; vec3 fat_delta; };

vec3 pose(vec3 q, Rig g, Spine s, float u0, out float crease) {
	crease = 0.0;
	vec3 r = vec3(0.0);
	if (g.w_head < 1.0) {
		r = pose_trunk(q, s, node_of(q.z) - u0, crease);
		if (g.w_leg > 0.0) {
			int b = g.leg * 3;
			vec4 h = vec4(q, 1.0);
			vec3 l = (leg_m[b] * h).xyz * g.bone.x + (leg_m[b + 1] * h).xyz * g.bone.y + (leg_m[b + 2] * h).xyz * g.bone.z;
			r = mix(r, l, g.w_leg);
			crease *= 1.0 - g.w_leg;
		}
	}
	if (g.w_head > 0.0) {
		vec3 h = pose_head(q, g.fat_delta, g.w_jaw, g.w_ear, g.brow);
		r = mix(r, h, g.w_head);
		crease *= 1.0 - g.w_head;
	}
	return r;
}
