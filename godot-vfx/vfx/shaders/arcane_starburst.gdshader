// Spiky starburst for explosions. As a camera-facing flash (billboard = true, ring_mode = false) it is a hot core
// with uneven rays. On the ground (ring_mode = true) it is a bright ring with jagged spikes shooting outward.
// Scale the mesh to expand it and animate fade to clear it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx/shaders/arcane_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.3, 0.9, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.9, 1.0, 1.0);
uniform float intensity = 3.0;
uniform float spikes = 22.0;
uniform bool ring_mode = false;
uniform bool billboard = false;
uniform float fade = 1.0;
uniform float seed = 0.0;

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

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float u = atan(p.y, p.x) / 6.2831853 + 0.5;
	float cell = floor(u * spikes);
	float f = fract(u * spikes) - 0.5;
	float h = arc_hash(vec3(cell, seed, 1.0));
	float h2 = arc_hash(vec3(cell, seed, 7.0));
	float start = ring_mode ? 0.55 : 0.0;
	float len = mix(start + 0.25, 1.0, h);
	float k = clamp((r - start) / max(len - start, 0.001), 0.0, 1.0);
	float w = (1.0 - k) * (0.28 + 0.2 * h2);
	float spike = (1.0 - smoothstep(w * 0.6, w, abs(f))) * step(start, r) * step(r, len);
	spike *= ring_mode ? 1.0 : smoothstep(0.05, 0.2, r);

	float m;
	float hot;
	if (ring_mode) {
		float band = exp(-pow((r - 0.57) / 0.035, 2.0));
		float inner = (1.0 - smoothstep(0.35, 0.56, r)) * 0.12 * (0.6 + 0.4 * arc_noise(vec3(p * 6.0, seed)));
		m = spike * (0.6 + 0.4 * (1.0 - k)) + band + inner;
		hot = band + spike * (1.0 - k) * 0.5;
	} else {
		float core = 1.0 - smoothstep(0.0, 0.32, r);
		float glow = exp(-r * 4.5);
		m = spike * (1.0 - k * 0.5) + core + glow * 0.6;
		hot = core + glow * 0.5 + spike * (1.0 - k) * 0.4;
	}
	vec3 col = mix(color.rgb, hot_color.rgb, clamp(hot, 0.0, 1.0));
	ALBEDO = col * intensity * m;
	ALPHA = clamp(m * fade, 0.0, 1.0);
}
