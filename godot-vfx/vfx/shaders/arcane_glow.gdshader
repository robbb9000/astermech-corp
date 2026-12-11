// Glowing energy for cores, shells, flashes and domes.
// core_color fills the middle, rim_color the edges. Set core_color to black for a hollow shell that only glows at the rim.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.9, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.6, 0.3, 1.0, 1.0);
uniform float intensity = 2.0;
uniform float rim_power = 2.0;
uniform float flicker = 0.12;
uniform float noise_amount = 0.0;   // 0 = smooth, 1 = broken up like flame
uniform float noise_scale = 3.0;
uniform float noise_speed = 3.0;
uniform vec3 noise_dir = vec3(0.0, 1.0, 0.0);
uniform float fade = 1.0;           // scripts animate this to fade it out

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	vec3 col = mix(core_color.rgb, rim_color.rgb, rim);
	float n = arc_fbm(obj_pos * noise_scale - noise_dir * TIME * noise_speed);
	float breakup = mix(1.0, smoothstep(0.3, 0.65, n), noise_amount);
	float fl = 1.0 + flicker * sin(TIME * 27.0 + obj_pos.y * 9.0);
	float hollow = length(core_color.rgb) > 0.01 ? 1.0 : rim;
	ALBEDO = col * intensity * fl;
	ALPHA = clamp(fade * breakup * hollow, 0.0, 1.0);
}
