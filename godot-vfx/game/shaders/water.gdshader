shader_type spatial;
render_mode unshaded;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * 0.45;
	float n = noise(p + vec2(TIME * 0.3, TIME * 0.1)) * 0.6 + noise(p * 2.2 - vec2(TIME * 0.25, TIME * 0.2)) * 0.4;
	float shore = length(wpos.xz) + 3.0 * sin(TIME * 0.6);
	ALBEDO = n > 0.76 ? vec3(0.62, 0.85, 0.82) : (n > 0.5 ? vec3(0.07, 0.42, 0.47) : vec3(0.045, 0.34, 0.42));
	if (shore < 63.0) ALBEDO = mix(ALBEDO, vec3(0.2, 0.62, 0.6), 0.4);
}
