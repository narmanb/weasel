shader_type spatial;
render_mode cull_back;
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 lush : source_color = vec3(0.25, 0.37, 0.12);
uniform vec3 dry : source_color = vec3(0.44, 0.46, 0.20);
uniform vec3 soil : source_color = vec3(0.36, 0.25, 0.15);
uniform vec4 blob[12];
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
#include "contact.gdshaderinc"
void fragment() {
	vec2 p = wp.xz;
	vec4 a = texture(noise, p * 0.021);
	vec4 b = texture(noise, p * 0.13 + 0.3);
	vec4 c = texture(noise, p * 0.71);
	float far = smoothstep(20.0, 70.0, length(p));
	vec3 col = mix(lush, dry, smoothstep(0.35, 0.8, a.r * 0.7 + b.g * 0.3));
	col = mix(col, soil, smoothstep(0.70, 0.86, a.g * 0.55 + b.r * 0.45) * 0.55 * (1.0 - far));
	col *= 0.72 + 0.36 * c.g + 0.20 * (b.b - 0.5);
	ALBEDO = col * contact(wp, blob);
	ROUGHNESS = 0.95; SPECULAR = 0.1;
	vec2 g = vec2(dFdx(c.g), dFdy(c.g));
	NORMAL = normalize(NORMAL - vec3(g * 0.35, 0.0));
}
