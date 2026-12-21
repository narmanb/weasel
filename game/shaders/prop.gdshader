shader_type spatial;
render_mode cull_back;
// Sculpted props: vertex colour + gloss, with a touch of light bleeding through.
uniform float wobble = 0.0;
uniform float glow = 0.0;
uniform float soft = 0.25;
varying float v_gloss;
void vertex() {
	v_gloss = COLOR.a;
	VERTEX.xz *= 1.0 + wobble * 0.5; VERTEX.y *= 1.0 - wobble;
}
void fragment() {
	ALBEDO = COLOR.rgb * (1.0 + glow * 0.35);
	ROUGHNESS = mix(0.95, 0.20, v_gloss);
	SPECULAR = mix(0.12, 0.55, v_gloss);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = COLOR.rgb * rim * soft * 0.5 + vec3(1.0, 0.85, 0.5) * rim * glow * 0.7;
}
