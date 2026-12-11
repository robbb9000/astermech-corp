// Body of the Arcane Torrent beam, on a low-poly tube whose UV.y runs from 0 at the caster to 1 at the tip.
// Bright where it faces the camera, flowing noise streaming away from the caster, a soft pulse at the tip.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.92, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.55, 0.3, 1.0, 1.0);
uniform float intensity = 3.0;
uniform float beam_length = 10.0;        // world length, so the noise keeps its size as the beam stretches
uniform float flow = 9.0;            // how fast the energy streams outward
uniform float noise_amount = 0.6;
uniform float noise_scale = 0.6;
uniform float edge_power = 1.5;
uniform float fade = 1.0;

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float side = FRONT_FACING ? 1.0 : 0.35;   // the far wall of the tube shows through, dimmer
	float along = UV.y * beam_length;
	float n = arc_fbm(vec3(along * noise_scale - TIME * flow, UV.x * 6.0, TIME * 0.7));
	float streaks = smoothstep(0.35, 0.75, n);
	float body = mix(1.0, 0.35 + 0.9 * streaks, noise_amount);
	float rim = pow(1.0 - facing, edge_power);
	vec3 col = mix(core_color.rgb, edge_color.rgb, rim);
	// fade in over the first metre and out at the very end so the ends are not hard cuts
	float ends = smoothstep(0.0, 0.8, along) * (1.0 - smoothstep(beam_length - 0.6, beam_length, along));
	float a = clamp((facing * 0.8 + 0.2) * body * ends * fade, 0.0, 1.0);
	ALBEDO = col * intensity * body;
	ALPHA = a * side;
}
