// Low-poly smoke puff: solid faceted blobs that dissolve away as the particle's alpha drops, with a glowing edge
// where they break up. Opaque, so there's no transparency sorting to worry about.
shader_type spatial;
render_mode cull_back, shadows_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 base_color : source_color = vec4(0.22, 0.17, 0.32, 1.0);
uniform vec4 edge_color : source_color = vec4(0.65, 0.35, 1.0, 1.0);
uniform float edge_glow = 3.0;

varying vec3 obj_pos;
varying float seed;

void vertex() {
	obj_pos = VERTEX;
	seed = float(INSTANCE_ID);
}

void fragment() {
	float n = arc_noise(normalize(obj_pos) * 3.0 + vec3(seed * 7.13));
	float a = COLOR.a;
	if (n > a) {
		discard;
	}
	float edge = smoothstep(a - 0.12, a, n);
	ALBEDO = base_color.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	EMISSION = edge_color.rgb * edge * edge_glow;
}
