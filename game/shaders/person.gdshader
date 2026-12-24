shader_type spatial;
render_mode cull_disabled;
// A whole crowd from one mesh: limbs swing about their joints, arms go up and mouths fly open when they spot him.
// INSTANCE_CUSTOM = stride phase, run 0..1, panic 0..1, outfit number (+0.5 when covered in weasel drool)
const vec3 SKIN[6] = { vec3(0.688, 0.416, 0.288), vec3(0.496, 0.256, 0.144), vec3(0.224, 0.104, 0.056), vec3(0.736, 0.496, 0.368), vec3(0.352, 0.168, 0.088), vec3(0.624, 0.352, 0.216) };
const vec3 SHIRT[9] = { vec3(0.496, 0.056, 0.043), vec3(0.025, 0.161, 0.360), vec3(0.589, 0.322, 0.025), vec3(0.031, 0.260, 0.136), vec3(0.533, 0.496, 0.422), vec3(0.260, 0.056, 0.248), vec3(0.012, 0.279, 0.298), vec3(0.558, 0.149, 0.211), vec3(0.570, 0.434, 0.050) };
const vec3 LEGS[5] = { vec3(0.034, 0.068, 0.170), vec3(0.272, 0.187, 0.102), vec3(0.043, 0.043, 0.051), vec3(0.111, 0.187, 0.306), vec3(0.204, 0.212, 0.187) };
const vec3 HAIR[6] = { vec3(0.030, 0.015, 0.009), vec3(0.170, 0.068, 0.021), vec3(0.527, 0.306, 0.076), vec3(0.383, 0.076, 0.017), vec3(0.017, 0.017, 0.021), vec3(0.255, 0.145, 0.068) };
uniform bool grey_hair = false;
uniform bool suit = false;
varying flat vec3 v_c[6];
uniform float cuff = 1.48;        // where sleeves end
uniform float belt = 1.32;        // where shirts tuck in
uniform bool bare_legs = false;
varying float v_g; varying flat int v_limb; varying float v_wet; varying vec3 v_o; varying float v_gloss;
mat3 rx(float a) { float c = cos(a), s = sin(a); return mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c)); }
mat3 rz(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, s, 0), vec3(-s, c, 0), vec3(0, 0, 1)); }
void turn(inout vec3 p, inout vec3 n, vec3 o, mat3 m) { p = o + m * (p - o); n = m * n; }
void vertex() {
	float ph = INSTANCE_CUSTOM.x, run = INSTANCE_CUSTOM.y, panic = INSTANCE_CUSTOM.z, id = floor(INSTANCE_CUSTOM.w); v_wet = step(0.4, fract(INSTANCE_CUSTOM.w));
	int limb = int(UV.x + 0.5); vec3 p = VERTEX, n = NORMAL; v_o = p; v_g = UV.y; v_limb = limb; v_gloss = COLOR.a;
	float sw = sin(ph) * run, side = p.x >= 0.0 ? 1.0 : -1.0;
	if (limb == 4 || limb == 5) {
		float s = limb == 4 ? 1.0 : -1.0, c = cos(ph) * s;
		if (p.y < 0.80) turn(p, n, vec3(0.0, 0.76, 0.0), rx(max(-c, 0.0) * run * 1.5 + 0.1 * run));
		turn(p, n, vec3(0.0, 1.30, 0.0), rx(-sw * s * 0.85 - 0.10 * run));
	} else if (limb == 2 || limb == 3) {
		float s = limb == 2 ? 1.0 : -1.0; vec3 sh = vec3(s * 0.46, 2.06, 0.0);
		float up = panic * (2.75 + 0.30 * sin(ph * 2.0 + s)), walk = sw * s * 0.75;
		if (p.y < 1.68) turn(p, n, vec3(s * 0.53, 1.68, 0.02), rx(-(0.15 + run * 0.9) * (1.0 - panic) - panic * 0.35));
		turn(p, n, sh, rz(s * (0.05 + panic * (0.35 + 0.18 * sin(ph * 2.0 + s * 1.7)))));
		turn(p, n, sh, rx(mix(walk, -up, panic)));
	} else if (limb == 6) p = vec3(p.x * mix(0.62, 1.0, panic), 2.54 + (p.y - 2.54) * mix(0.10, 1.25, panic) - 0.02 * panic, p.z + 0.02 * panic);
	else if (limb == 7) { vec3 e = vec3(side * 0.17, 2.86, 0.385); p = e + (p - e) * (1.0 + 0.30 * panic); }
	if (limb == 1 || limb == 6 || limb == 7) turn(p, n, vec3(0.0, 2.35, 0.0), rx(-0.22 * panic) * rz(sin(ph) * 0.09 * run));
	if (limb == 0 && p.y < 1.45) p.z += sw * 0.10 * (p.x >= 0.0 ? -1.0 : 1.0) * smoothstep(1.4, 0.7, p.y);
	turn(p, n, vec3(0.0, 1.2, 0.0), rx(0.20 * run));
	p.y += abs(cos(ph)) * 0.16 * run;
	VERTEX = p; NORMAL = n;
	int k = int(id);
	v_c[0] = vec3(1.0); v_c[1] = suit ? LEGS[(k / 2) % 5] : SHIRT[k % 9]; v_c[2] = suit ? LEGS[(k / 2) % 5] : LEGS[(k * 3 + 1) % 5]; v_c[3] = SKIN[(k * 5 + 2) % 6]; v_c[4] = grey_hair ? vec3(0.62, 0.61, 0.62) : HAIR[(k * 7 + 1) % 6]; v_c[5] = k % 3 == 0 ? vec3(0.75, 0.73, 0.68) : vec3(0.05, 0.03, 0.025);
}
void fragment() {
	int g = int(clamp(v_g + 0.5, 0.0, 5.0)); float y = v_o.y;
	if (v_limb == 2 || v_limb == 3) g = y < cuff ? 3 : 1;
	else if (v_limb == 4 || v_limb == 5) g = y < 0.29 ? 5 : (bare_legs ? 3 : 2);
	else if (v_limb == 0 && g != 0 && !(bare_legs && y < 1.0)) g = y > 2.25 ? 3 : (y < belt ? 2 : 1);
	vec3 c = COLOR.rgb * v_c[g];
	if (v_limb == 7) { float d = distance(vec2(abs(v_o.x), y), vec2(0.155, 2.85)), w = fwidth(d); c = mix(vec3(0.92, 0.90, 0.86), vec3(0.01), clamp((0.058 - d) / w + 0.5, 0.0, 1.0)); c = mix(c, vec3(1.0), clamp((0.016 - distance(vec2(abs(v_o.x), y), vec2(0.172, 2.872))) / w + 0.5, 0.0, 1.0)); }
	if (v_limb == 1 && g == 3 && v_o.z > 0.2) c = mix(c, c * vec3(1.15, 0.62, 0.58), smoothstep(0.13, 0.05, distance(abs(v_o.xy), vec2(0.27, 2.66))) * 0.6);     // rosy cheeks
	ALBEDO = mix(c, c * 0.62 + vec3(0.07, 0.10, 0.05), v_wet);
	ROUGHNESS = mix(mix(0.92, 0.30, v_gloss * float(g == 0)), 0.12, v_wet); SPECULAR = mix(0.25, 0.9, v_wet);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); EMISSION = c * rim * 0.22;
}
