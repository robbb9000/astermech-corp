// Shared value noise for the arcane shaders. No textures needed.
float arc_hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float arc_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(arc_hash(i + vec3(0.0, 0.0, 0.0)), arc_hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(arc_hash(i + vec3(0.0, 1.0, 0.0)), arc_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(arc_hash(i + vec3(0.0, 0.0, 1.0)), arc_hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(arc_hash(i + vec3(0.0, 1.0, 1.0)), arc_hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}

float arc_fbm(vec3 p) {
	return 0.5 * arc_noise(p) + 0.25 * arc_noise(p * 2.03 + 11.7) + 0.125 * arc_noise(p * 4.01 + 3.1) + 0.125 * 0.5;
}
