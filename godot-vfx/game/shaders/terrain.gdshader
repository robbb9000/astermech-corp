// The island: sand, grass and snow by height, banded rock wherever it is too steep to walk.
shader_type spatial;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	NORMAL = n;
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	float m = noise(wpos.xz * 0.35) * 0.65 + noise(wpos.xz * 1.9) * 0.35;
	vec3 low = m < 0.4 ? vec3(0.13, 0.27, 0.11) : (m < 0.6 ? vec3(0.2, 0.34, 0.11) : vec3(0.31, 0.41, 0.12));
	vec3 high = m < 0.45 ? vec3(0.17, 0.27, 0.2) : vec3(0.28, 0.35, 0.22);
	vec3 col = mix(low, high, step(11.0, wpos.y + m * 3.0));
	if (wpos.y + m * 5.0 > 36.0) col = m < 0.5 ? vec3(0.4, 0.47, 0.62) : vec3(0.5, 0.55, 0.66);
	if (wpos.y + m * 0.8 < 1.45) col = m < 0.5 ? vec3(0.55, 0.45, 0.28) : vec3(0.64, 0.53, 0.33);
	if (up < 0.68) {
		float strata = floor(wpos.y * 1.1 + noise(wpos.xz * 0.4) * 2.0);
		col = mix(vec3(0.25, 0.225, 0.25), vec3(0.4, 0.35, 0.34), hash(vec2(strata, 3.0)));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += floor(d * 5.0 + 0.5) / 5.0 * LIGHT_COLOR / PI;
}
