// True where something stands between the player's camera and the weasel: those pixels melt away in a fine dither.
// eye.w = 1 while drawing shadows, which stay whole. reach = how much of the way to him still counts.
bool veiled(vec3 at, vec4 eye, vec4 foc, vec2 px, float reach) {
	if (eye.w > 0.5) return false;
	vec3 ab = foc.xyz - eye.xyz, q = at - eye.xyz;
	float t = clamp(dot(q, ab) / dot(ab, ab), 0.0, 1.0);
	float solid = max(smoothstep(foc.w * 0.60, foc.w * 0.86, length(q - ab * t)), smoothstep(reach - 0.09, reach, t));
	return solid < fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715)))) * 0.98 + 0.01;
}
