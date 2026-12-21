// Sculpted props: vertex colour + gloss, with a touch of light bleeding through.
uniform float wobble = 0.0;
uniform float glow = 0.0;
uniform float soft = 0.25;
varying float v_gloss;
#ifdef SEE_THROUGH
global uniform vec4 focus;        // xyz weasel, w clear radius
varying vec3 v_at;
varying vec4 v_eye;               // the player's camera; w = 1 while drawing shadows, which stay whole
#endif
void vertex() {
	v_gloss = COLOR.a;
#ifdef SEE_THROUGH
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_eye.xyz = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	v_eye.w = step(0.01, distance(v_eye.xyz, INV_VIEW_MATRIX[3].xyz));
#endif
	VERTEX.xz *= 1.0 + wobble * 0.5; VERTEX.y *= 1.0 - wobble;
}
void fragment() {
#ifdef SEE_THROUGH
	vec3 ab = focus.xyz - v_eye.xyz, q = v_at - v_eye.xyz;
	float t = clamp(dot(q, ab) / dot(ab, ab), 0.0, 1.0);
	float solid = max(smoothstep(focus.w * 0.45, focus.w * 0.95, length(q - ab * t)), smoothstep(0.80, 0.92, t));
	if (solid + v_eye.w < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * 0.98 + 0.01) discard;
#endif
	ALBEDO = COLOR.rgb * (1.0 + glow * 0.35);
	ROUGHNESS = mix(0.95, 0.20, v_gloss);
	SPECULAR = mix(0.12, 0.55, v_gloss);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = COLOR.rgb * rim * soft * 0.5 + vec3(1.0, 0.85, 0.5) * rim * glow * 0.7;
}
