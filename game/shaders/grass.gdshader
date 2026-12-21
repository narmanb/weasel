shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 lush : source_color = vec3(0.25, 0.37, 0.12);
uniform vec3 dry : source_color = vec3(0.44, 0.46, 0.20);
uniform vec4 blob[12];
uniform float wind = 1.0;
varying vec3 v_col;
varying float v_h;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	vec3 w = VERTEX;
	float tall = length(MODEL_MATRIX[1].xyz);
	vec4 n = textureLod(noise, root.xz * 0.021, 0.0);
	vec4 g = textureLod(noise, root.xz * 0.030 + vec2(TIME * 0.040, TIME * 0.022), 0.0);
	float gust = (g.r - 0.35) * wind;
	vec2 sway = vec2(0.9, 0.45) * gust * 0.75 + vec2(sin(TIME * 3.1 + root.x * 5.0), cos(TIME * 2.7 + root.z * 5.0)) * 0.05;
	w.xz += sway * tall * h * h * 0.42;
	w.y -= abs(gust) * h * h * 0.08 * tall;
	// step aside for the weasel
	float flat_ = 0.0;
	vec2 mid = blob[5].xz;
	if (distance(root.xz, mid) < distance(blob[0].xz, mid) + distance(blob[11].xz, mid) + blob[5].w * 2.5) for (int i = 0; i < 12; i++) {
		vec2 d = root.xz - blob[i].xz;
		float r = blob[i].w * 1.15 + 0.05;
		float k = smoothstep(r * 1.35, r * 0.55, length(d)) * smoothstep(blob[i].w * 2.4, blob[i].w * 1.0, blob[i].y);
		w.xz += normalize(d + 1e-4) * k * h * tall * 0.75;
		flat_ = max(flat_, k);
	}
	w.y *= 1.0 - 0.86 * flat_ * h;
	VERTEX = w;
	vec3 base = mix(lush, dry, smoothstep(0.35, 0.8, n.r * 0.7 + 0.15));
	float rnd = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_col = base * (0.85 + 0.45 * rnd) * mix(vec3(0.42, 0.46, 0.40), vec3(1.42, 1.36, 1.05), h) * (1.0 - 0.45 * flat_);
	v_h = h;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + normalize(NORMAL) * 0.35);
}
void fragment() { ALBEDO = v_col; ROUGHNESS = 0.9; if (!FRONT_FACING) NORMAL = -NORMAL; }
void light() {
	float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float back = pow(max(dot(-VIEW, LIGHT), 0.0), 4.0) * v_h * 0.9;
	DIFFUSE_LIGHT += (d * d + back) * ATTENUATION * LIGHT_COLOR / PI;
}
