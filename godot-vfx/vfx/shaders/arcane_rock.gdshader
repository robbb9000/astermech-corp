// Comet rock and debris: dark faceted stone with glowing arcane veins. heat 1 = blazing, 0 = cooled.
shader_type spatial;
render_mode cull_back;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 rock_color : source_color = vec4(0.13, 0.1, 0.18, 1.0);
uniform vec4 vein_color : source_color = vec4(0.65, 0.35, 1.0, 1.0);
uniform float heat = 1.0;
uniform float vein_intensity = 5.0;
uniform float vein_scale = 2.2;

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	float n = arc_fbm(normalize(obj_pos) * vein_scale * 2.0);
	float vein = 1.0 - smoothstep(0.015, 0.05, abs(n - 0.45));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = rock_color.rgb;
	ROUGHNESS = 0.95;
	EMISSION = vein_color.rgb * (vein * vein_intensity + rim * 1.2) * heat;
}
