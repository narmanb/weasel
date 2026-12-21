shader_type spatial;
render_mode cull_disabled;
// Gingham picnic cloth: woven checks, soft creases, frayed fringe.
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 red : source_color = vec3(0.80, 0.10, 0.10);
uniform vec3 white : source_color = vec3(0.86, 0.81, 0.72);
uniform vec2 size = vec2(12.0, 9.0);
uniform float check = 0.40;
uniform vec4 blob[12];
varying vec3 wp; varying vec2 lp;
#include "contact.gdshaderinc"
float crease(vec2 p) { return textureLod(noise, p * 0.055, 1.0).r * 0.7 + textureLod(noise, p * 0.13 + 0.4, 1.0).r * 0.3; }
void vertex() {
	lp = VERTEX.xz;
	vec2 e = smoothstep(size * 0.5 - 0.5, size * 0.5, abs(lp));
	VERTEX.y += (crease(lp) - 1.0) * 0.010 + max(e.x, e.y) * 0.02 * max(sin(lp.x * 4.0 + lp.y * 3.0), 0.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 u = lp / check;
	vec2 aa = fwidth(u) * 0.7;
	vec2 tri = abs(fract(u * 0.5) - 0.5) * 2.0;
	vec2 s = smoothstep(0.5 - aa, 0.5 + aa, tri);
	float m = (s.x + s.y) * 0.5;
	vec2 th = lp * 46.0;
	float weave = 0.5 + 0.5 * sin(th.x * PI) * sin(th.y * PI);
	float fade = clamp(1.0 - fwidth(th.x) * 1.2, 0.0, 1.0);
	vec3 c = mix(white, red, m * 0.93);
	c = mix(c, c * (0.80 + 0.30 * weave), fade);
	c *= 0.90 + 0.18 * texture(noise, lp * 0.6).g;
	vec2 ed = abs(lp) - (size * 0.5 - 0.16);
	float d = max(ed.x, ed.y);
	if (d > 0.0) {
		float along = ed.x > ed.y ? lp.y : lp.x;
		float strand = abs(fract(along * 13.0 + sin(d * 30.0 + along * 7.0) * 0.12) - 0.5);
		if (strand > 0.30 - d * 0.8) discard;
		c = white * 0.92;
	}
	ALBEDO = c * contact(wp, blob);
	ROUGHNESS = 0.92; SPECULAR = 0.15;
	float e = 0.05;
	float h0 = crease(lp);
	vec3 n = normalize(vec3((h0 - crease(lp + vec2(e, 0.0))) * 2.6, 1.0, (h0 - crease(lp + vec2(0.0, e))) * 2.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
