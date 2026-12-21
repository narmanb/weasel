shader_type sky;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.22, 0.47, 0.80);
uniform vec3 mid : source_color = vec3(0.60, 0.80, 0.93);
uniform vec3 low : source_color = vec3(1.0, 0.90, 0.74);
void sky() {
	vec3 d = EYEDIR; float y = max(d.y, 0.0);
	vec3 c = mix(low, mid, smoothstep(0.0, 0.20, y)); c = mix(c, top, smoothstep(0.12, 0.75, y));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += vec3(1.0, 0.78, 0.45) * (pow(s, 6.0) * 0.18 + pow(s, 90.0) * 0.5) + vec3(1.0, 0.95, 0.85) * smoothstep(0.9994, 0.9998, s) * 3.0;
	if (d.y > 0.02) {
		vec2 p = d.xz / (d.y + 0.16) * 0.085;   // no TIME here: a moving sky would re-light the whole scene every frame
		float n = texture(noise, p).r * 0.62 + texture(noise, p * 2.7 + 0.2).r * 0.26 + texture(noise, p * 6.1).g * 0.12;
		float n2 = texture(noise, p + LIGHT0_DIRECTION.xz * 0.012).r * 0.62 + texture(noise, p * 2.7 + 0.2).r * 0.26 + 0.06;
		float m = smoothstep(0.56, 0.76, n) * smoothstep(0.02, 0.22, d.y);
		vec3 cl = mix(vec3(0.74, 0.76, 0.84), vec3(1.0, 0.98, 0.94), clamp(0.55 + (n - n2) * 6.0, 0.0, 1.0));
		c = mix(c, cl, m * 0.88);
	}
	if (d.y < 0.0) c = mix(low, vec3(0.42, 0.47, 0.25), smoothstep(0.0, -0.12, d.y));
	COLOR = c;
}
