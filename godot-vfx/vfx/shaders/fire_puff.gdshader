// Low-poly flame blob for particles. The particle colour ramp gives the colour (white-hot to red), and its alpha
// burns the blob away with noise, so each puff breaks up instead of just fading.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform float intensity = 3.0;

varying vec3 obj_pos;
varying float seed;

void vertex() {
	obj_pos = VERTEX;
	seed = float(INSTANCE_ID);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float n = arc_noise(normalize(obj_pos) * 2.5 + vec3(seed * 3.7, TIME * 1.5, 0.0));
	float body = smoothstep(n - 0.15, n + 0.05, COLOR.a);
	ALBEDO = COLOR.rgb * (0.55 + 0.65 * facing) * intensity;
	ALPHA = clamp(body, 0.0, 1.0);
}
