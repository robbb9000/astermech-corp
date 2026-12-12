// Swirling arcane vortex: a dark centre, bright curling arms, fine streaks, sparkles and a glowing rim.
// Flat on a PlaneMesh for the ground, or set billboard = true on a QuadMesh to face the camera (the orb's heart).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 hot_color : source_color = vec4(1.0, 0.88, 1.0, 1.0);
uniform vec4 main_color : source_color = vec4(1.0, 0.28, 0.92, 1.0);
uniform vec4 deep_color : source_color = vec4(0.5, 0.18, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.3, 0.45, 1.0, 1.0);
uniform vec4 hole_color : source_color = vec4(0.04, 0.0, 0.07, 1.0);
uniform float intensity = 1.25;
uniform float arms = 4.0;          // number of spiral arms
uniform float twist = 2.6;         // how tightly they curl
uniform float spin = 1.4;          // turning speed
uniform float hole = 0.14;         // size of the dark centre
uniform float body_alpha = 0.9;    // lower it for a see-through ground swirl
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform bool billboard = false;

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
				normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0].xyz),
				normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1].xyz),
				normalize(INV_VIEW_MATRIX[2]) * length(MODEL_MATRIX[2].xyz),
				MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float t = TIME * spin;
	float lr = log(max(r, 0.002));

	// swirled noise for organic breakup (rotates faster near the centre)
	vec2 q = rot(p, t * 1.3 + twist * (1.0 - r) * 1.6);
	float n = arc_fbm(vec3(q * 3.5, TIME * 0.35 + seed));

	// the main arms and a finer set of streaks between them
	float phase = arms * (a + twist * lr) + t * arms;
	float band = 0.5 + 0.5 * cos(phase + (n - 0.5) * 2.5);
	float arm = smoothstep(0.3, 0.95, band);
	float fine = 0.5 + 0.5 * cos(phase * 3.0 + n * 4.0 + 1.7);
	float streak = smoothstep(0.82, 1.0, fine) * (0.35 + 0.65 * arm);

	// colour: magenta inside, violet in the middle, blue at the edge; dark gaps between arms
	vec3 col = mix(main_color.rgb, deep_color.rgb, smoothstep(0.25, 0.85, r));
	col = mix(col, outer_color.rgb, smoothstep(0.7, 1.0, r) * 0.7);
	col = mix(col * 0.12, col, arm);
	col += hot_color.rgb * (pow(arm, 6.0) * (1.0 - r) * 0.7 + streak * 0.55);

	// twinkling sparkles riding the swirl
	float sa = (a + twist * lr * 0.5 + t * 0.8) / 6.2831853;
	vec2 cell = vec2(floor(fract(sa) * 46.0), floor(r * 14.0));
	float hcell = arc_hash(vec3(cell, seed + 3.0));
	vec2 f = vec2(fract(fract(sa) * 46.0), fract(r * 14.0)) - 0.5;
	float twinkle = 0.5 + 0.5 * sin(TIME * 7.0 + hcell * 40.0);
	float spark = step(0.86, hcell) * (1.0 - smoothstep(0.05, 0.22, length(f))) * twinkle;
	col += hot_color.rgb * spark * 1.8;

	// dark heart with a hot glowing edge
	float inside = 1.0 - smoothstep(hole, hole + 0.07, r);
	float horizon = exp(-pow((r - hole - 0.045) / 0.03, 2.0));
	// bright rim, plus a dashed ring turning just inside it
	float rim = exp(-pow((r - 0.94) / 0.022, 2.0));
	float dash = exp(-pow((r - 0.86) / 0.012, 2.0)) * step(0.5, fract(a / 6.2831853 * 36.0 - TIME * 0.25));
	float edge_fade = 1.0 - smoothstep(0.93, 1.0, r);

	vec3 lit = col * intensity;
	lit += (hot_color.rgb * 0.6 + main_color.rgb) * horizon * intensity * 1.2;
	lit += mix(main_color.rgb, hot_color.rgb, 0.25) * (rim * 1.2 + dash * 0.8) * intensity;
	vec3 final_col = mix(lit, hole_color.rgb, inside);

	float body = mix(0.55, 1.0, max(arm, streak)) * body_alpha * edge_fade;
	float alpha = max(max(body, inside * 0.97), max(horizon, max(rim, dash)));
	ALBEDO = final_col;
	ALPHA = clamp(alpha * fade, 0.0, 1.0);
}
