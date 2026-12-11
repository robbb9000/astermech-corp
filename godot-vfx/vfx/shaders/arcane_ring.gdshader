// Shockwave ring on a flat quad: a bright band at the outer edge. Scale the mesh to expand it, animate fade to clear it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.6, 0.3, 1.0, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.9, 1.0, 1.0);
uniform float intensity = 3.0;
uniform float thickness = 0.14;
uniform float fade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float d = (1.0 - r) / thickness;   // 0 at the outer edge, 1 at the inner edge of the band
	float band = smoothstep(0.0, 0.12, d) * (1.0 - smoothstep(0.35, 1.0, d));
	float a = atan(p.y, p.x);
	band *= 0.65 + 0.7 * arc_noise(vec3(cos(a) * 3.0, sin(a) * 3.0, TIME * 2.0));
	vec3 col = mix(hot_color.rgb, color.rgb, smoothstep(0.0, 0.5, d));
	ALBEDO = col * intensity;
	ALPHA = clamp(band * fade, 0.0, 1.0);
}
