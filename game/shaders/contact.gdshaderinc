// Soft contact shade under the weasel, from a handful of body spheres.
float contact(vec3 p, vec4 bl[12]) {
	float o = 1.0;
	for (int i = 0; i < 12; i++) {
		vec3 d = bl[i].xyz - p;
		float r2 = bl[i].w * bl[i].w;
		float l2 = dot(d, d) + 1e-5;
		float k = clamp(d.y / sqrt(l2), 0.0, 1.0) * r2 / l2;
		o *= 1.0 - clamp(k, 0.0, 1.0) * 0.42;
	}
	return o;
}
