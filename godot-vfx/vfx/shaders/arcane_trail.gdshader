// Ribbon trail (arcane_trail.gd builds the mesh). UV.x = age (0 at the head, 1 at the tail), UV.y = across,
// UV2.x = distance travelled, so the breakup noise stays put in the world instead of sliding with the missile.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 head_color : source_color = vec4(0.9, 0.8, 1.0, 1.0);
uniform vec4 tail_color : source_color = vec4(0.3, 0.1, 0.9, 1.0);
uniform float intensity = 2.5;
uniform float breakup = 0.6;
uniform float noise_scale = 1.5;
uniform float scroll = 1.5;

void fragment() {
	float age = UV.x;
	float across = abs(UV.y * 2.0 - 1.0);
	float body = 1.0 - smoothstep(0.45, 1.0, across);
	float core = 1.0 - smoothstep(0.0, 0.4, across);
	float n = arc_fbm(vec3(UV2.x * noise_scale, UV.y * 2.0, TIME * scroll));
	float holes = mix(1.0, smoothstep(0.25 + 0.5 * age, 0.6 + 0.4 * age, n), breakup);
	float life = pow(1.0 - age, 1.4);
	vec3 col = mix(head_color.rgb, tail_color.rgb, smoothstep(0.0, 0.7, age));
	col += head_color.rgb * core * (1.0 - age) * 0.8;
	ALBEDO = col * intensity;
	ALPHA = clamp(body * life * holes, 0.0, 1.0);
}
