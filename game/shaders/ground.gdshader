shader_type spatial;
render_mode cull_back;
// Lawn, soil, and the whole street plan: roads every 100 along z, side streets every 220 along x, pavements, crossings and garden paths.
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mats : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 lush : source_color = vec3(0.25, 0.37, 0.12);
uniform vec3 dry : source_color = vec3(0.44, 0.46, 0.20);
uniform vec3 soil : source_color = vec3(0.36, 0.25, 0.15);
uniform vec4 blob[12];
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
#include "contact.gdshaderinc"
float line(float d, float half_, float w) { return clamp((half_ - abs(d)) / w + 0.5, 0.0, 1.0); }
void fragment() {
	vec2 p = wp.xz;
	vec4 a = texture(noise, p * 0.021);
	vec4 b = texture(noise, p * 0.13 + 0.3);
	vec4 c = texture(noise, p * 0.71);
	float px = max(fwidth(p.x), fwidth(p.y));
	vec2 g = vec2(mod(p.x, 220.0) - 110.0, mod(p.y + 4.0, 100.0) - 50.0);          // to the nearest side street, to the nearest street
	vec2 e = abs(g) - 6.0;
	float d = e.x < 4.0 && e.y < 4.0 ? 4.0 - length(max(4.0 - e, 0.0)) : min(e.x, e.y);
	float path = 0.0;
	if (e.y > 3.9 && e.y < 9.5) {                                                    // front paths, one per house
		float xb = abs(mod(p.x + 110.0, 220.0) - 110.0), u = mod(xb, 30.0) - 15.0;
		path = xb < 90.0 && !(abs(p.x) < 31.0 && p.y < 46.0 && p.y > 0.0) ? line(u, 1.3, px) : 0.0;
	}
	if (abs(p.x) < 4.0 && p.y > 20.0 && p.y < 40.0) path = 0.0;
	vec2 pz = abs(p - vec2(150.0, 80.0)) - vec2(19.0, 21.0); float plaza = step(max(pz.x, pz.y), 0.0);
	float far = smoothstep(20.0, 70.0, length(p));
	vec3 col = mix(lush, dry, smoothstep(0.35, 0.8, a.r * 0.7 + b.g * 0.3));
	float worn = smoothstep(2.6, 0.6, abs(p.x + (b.r - 0.5) * 3.0)) * smoothstep(20.0, 25.0, p.y) * step(p.y, 37.0);          // the way out of the yard
	col = mix(col, soil, max(smoothstep(0.70, 0.86, a.g * 0.55 + b.r * 0.45) * 0.55 * (1.0 - far), worn * (0.55 + 0.35 * c.r)));
	col *= 0.72 + 0.36 * c.g + 0.20 * (b.b - 0.5);
	vec2 n = vec2(dFdx(c.g), dFdy(c.g)) * 0.35;
	ROUGHNESS = 0.95; SPECULAR = 0.1;
	float soft = clamp((4.0 - d + (b.r - 0.5) * 0.18) / px + 0.5, 0.0, 1.0); soft = max(soft, max(path, plaza));
	if (soft > 0.0) {
		vec3 h; float road = clamp(0.5 - d / px, 0.0, 1.0) * (1.0 - plaza);
		vec4 m = texture(mats, vec3(p / 6.4, 6.0)); h = vec3(0.40, 0.375, 0.33) * (m.r * 1.9) * mix(1.0, 0.62, m.a) * (0.86 + 0.28 * a.b);
		h = mix(h, vec3(0.50, 0.48, 0.44) * (0.8 + 0.4 * c.r), line(d - 0.18, 0.18, px) * (1.0 - plaza));
		vec2 slope = m.gb - 0.5;
		if (road > 0.0) {
			vec4 r = texture(mats, vec3(p / 10.0, 9.0)); vec3 q = vec3(0.118, 0.116, 0.120) * r.r * 2.2; q *= 1.0 - 0.45 * r.a; slope = mix(slope, r.gb - 0.5, road);
			q *= 1.0 + 0.22 * exp(-pow((abs(g.y) - 2.8) * 1.1, 2.0)) * step(e.y, 0.0) - 0.25 * smoothstep(-0.9, 0.0, d);
			float paint = 0.0;
			if (e.x > 4.0) paint = line(g.y, 0.13, px) * step(fract(p.x / 7.0), 0.5);
			else if (e.y > 4.0) paint = line(g.x, 0.13, px) * step(fract(p.y / 7.0), 0.5);
			if (e.x > 0.8 && e.x < 3.8 && e.y < 0.0) paint = max(paint, line(mod(p.y, 1.5) - 0.75, 0.36, px));
			if (e.y > 0.8 && e.y < 3.8 && e.x < 0.0) paint = max(paint, line(mod(p.x, 1.5) - 0.75, 0.36, px));
			q = mix(q, vec3(0.62, 0.60, 0.54), paint * (0.55 + 0.4 * r.r) * smoothstep(0.20, 0.42, c.r + 0.12)); h = mix(h, q, road);
			ROUGHNESS = mix(0.9, 0.80, road); SPECULAR = 0.25;
		}
		col = mix(col, h, soft); n = mix(n, slope * 0.8, soft);
	}
	ALBEDO = col * contact(wp, blob);
	NORMAL = normalize(NORMAL - vec3(n, 0.0));
}
