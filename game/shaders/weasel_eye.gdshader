shader_type spatial;
render_mode cull_back;
// Eyeball, iris, catch-lights AND eyelids in one surface, so expressions never clip.
uniform float lid_top = 0.30;      // -1 shut .. 1 wide open (edge height on the ball)
uniform float lid_bottom = -0.72;
uniform float slant = 0.0;         // + angry, - worried
uniform float arch = 0.35;
uniform float smile = 0.0;         // pushes the lower lid up into a happy curve
uniform float side = 1.0;
uniform vec2 look = vec2(0.0);
uniform float pupil = 0.50;
uniform vec3 iris_col : source_color = vec3(0.24, 0.095, 0.03);
uniform vec3 lid_col : source_color = vec3(0.42, 0.25, 0.15);
uniform vec3 rim_col : source_color = vec3(0.035, 0.018, 0.014);
varying vec3 p0;

float top_edge(float x) { return lid_top - arch * x * x + slant * x * side; }
float bot_edge(float x) { return lid_bottom + smile * (0.75 - 0.9 * x * x) + 0.25 * x * x; }

void vertex() {
	p0 = normalize(VERTEX);
	float in_lid = max(smoothstep(-0.02, 0.07, p0.y - top_edge(p0.x)), smoothstep(-0.02, 0.07, bot_edge(p0.x) - p0.y));
	VERTEX *= 1.0 + 0.085 * in_lid;
}

void fragment() {
	vec3 p = normalize(p0);
	float dt = p.y - top_edge(p.x);
	float db = bot_edge(p.x) - p.y;
	float d = max(dt, db);
	float aa = fwidth(d) + 0.004;
	float lid = smoothstep(-aa, aa, d);
	// gaze direction
	vec3 g = normalize(vec3(look.x, look.y, 1.0));
	float c = dot(p, g);
	float r = acos(clamp(c, -1.0, 1.0));
	float pr = pupil * 0.95;
	float iris = smoothstep(1.02, 0.94, r);
	float pup = smoothstep(pr + 0.05, pr - 0.05, r);
	vec3 up = normalize(cross(g, cross(vec3(0.0, 1.0, 0.0), g)));
	float low = clamp(-dot(p, up) * 1.1 + 0.25, 0.0, 1.0);
	float ang = atan(dot(p, cross(up, g)), dot(p, up));
	float fib = 0.85 + 0.15 * sin(ang * 34.0 + sin(ang * 9.0) * 2.0);
	vec3 ic = iris_col * mix(0.55, 4.2, low * low) * fib;
	vec3 col = mix(vec3(0.055, 0.030, 0.024), ic, iris);
	col = mix(col, vec3(0.006, 0.004, 0.005), pup);
	col *= mix(0.55, 1.0, smoothstep(0.0, -0.25, dt));       // lid shadow on the ball
	float line = smoothstep(0.10, 0.02, abs(d - 0.02));
	vec3 lc = mix(lid_col, rim_col, clamp(line + smoothstep(0.5, 1.0, abs(p.x)) * 0.5, 0.0, 1.0));
	ALBEDO = mix(col, lc, lid);
	ROUGHNESS = mix(0.10, 0.8, lid);
	SPECULAR = mix(0.22, 0.15, lid);
	// painted catch-lights: the spark of life, whatever the lighting does
	vec3 vn = normalize(NORMAL);
	vec2 q = vn.xy;
	float big = smoothstep(0.255, 0.200, length((q - vec2(-0.28, 0.36)) * vec2(1.0, 0.82)));
	float small = smoothstep(0.115, 0.075, length(q - vec2(0.27, -0.30)));
	float sheen = smoothstep(0.55, 1.0, r) * low * iris * 0.35;
	EMISSION = (vec3(1.0, 0.97, 0.92) * (big * 1.15 + small * 0.45) + iris_col * sheen) * (1.0 - lid);
}
