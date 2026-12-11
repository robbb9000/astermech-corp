// Scorched patch left on the ground: a dark burn with glowing cracks that cool down.
// heat 1 = cracks glowing, 0 = cooled; fade clears the whole patch.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(0.65, 0.35, 1.0, 1.0);
uniform vec4 scorch_color : source_color = vec4(0.03, 0.025, 0.04, 1.0);
uniform float intensity = 4.0;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// distance to the nearest cell border: small values = a crack
float cells(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + h2(n + g + vec2(seed)) - f;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return sqrt(f2) - sqrt(f1);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float e = cells(p * 3.2);
	float aa = fwidth(e) * 1.5;
	float crack = 1.0 - smoothstep(0.05, 0.05 + aa, e);
	float reach = 1.0 - smoothstep(0.45, 0.9, r);
	float centre = (1.0 - smoothstep(0.0, 0.32, r)) * 0.6;
	float hot = clamp(crack * reach + centre, 0.0, 1.0) * heat;
	float disc = 1.0 - smoothstep(0.55, 1.0, r);
	ALBEDO = mix(scorch_color.rgb, glow_color.rgb * intensity, hot);
	ALPHA = clamp(max(disc * 0.85, hot) * fade, 0.0, 1.0);
}
