// Rune circle for the ground: two rings, a band of glyphs, a dashed ring and a ring of small circles turning inside.
// progress 0..1 fills it from the centre (the comet's warning); fade fades the whole thing.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.65, 0.35, 1.0, 1.0);
uniform vec4 fill_color : source_color = vec4(0.35, 0.15, 0.9, 1.0);
uniform float intensity = 2.5;
uniform float fade = 1.0;
uniform float progress = 1.0;
uniform float spin = 0.4;
uniform float line = 0.022;

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float stroke(float d, float w, float aa) {
	return 1.0 - smoothstep(w, w + aa, abs(d));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float aa = fwidth(r) * 1.5;
	float m = stroke(r - 0.95, line * 1.3, aa) + stroke(r - 0.80, line * 0.8, aa);

	// glyph band between the rings
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5 + TIME * spin * 0.05;
	float cells = 28.0;
	float cell = floor(ang * cells);
	float f = fract(ang * cells);
	float h = arc_hash(vec3(cell, 7.0, 3.0));
	float rr = (r - 0.83) / 0.09;
	if (rr > 0.0 && rr < 1.0) {
		m += step(abs(f - 0.5), 0.08) * step(0.25, h);
		m += step(abs(rr - (0.3 + 0.4 * h)), 0.1) * step(abs(f - 0.5), 0.3) * step(0.55, h);
		m += step(abs(f - 0.5 - (rr - 0.5) * 0.6), 0.07) * (1.0 - step(0.25, h));
	}

	// inside: a dashed ring turning the other way, six small circles orbiting, and a centre eye
	float ang2 = atan(p.y, p.x) / 6.2831853 - TIME * spin * 0.12;
	m += stroke(r - 0.64, line, aa) * step(0.45, fract(ang2 * 24.0));
	vec2 q = rot(p, TIME * spin * 0.7);
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0471976;
		m += stroke(length(q - vec2(cos(a), sin(a)) * 0.42) - 0.085, line * 0.8, aa);
	}
	m += stroke(r - 0.42, line * 0.5, aa) * 0.5;
	m += stroke(r - 0.17, line, aa) + (1.0 - smoothstep(0.05, 0.05 + aa, r));
	m = clamp(m, 0.0, 1.0);

	float edge = progress * 0.95;
	float fillm = (1.0 - smoothstep(edge - 0.03, edge, r)) * 0.3;
	fillm += stroke(r - edge, line, aa) * (1.0 - step(0.999, progress)) * 0.9;

	ALBEDO = (color.rgb * m + fill_color.rgb * fillm) * intensity;
	ALPHA = clamp((m + fillm) * fade, 0.0, 1.0);
}
