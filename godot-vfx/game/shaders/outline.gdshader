// One-pixel dark outline wherever something stands in front of something further away. Full-screen quad on the camera.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float strength = 0.6;

float dist(float d, vec2 uv, mat4 inv_p) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	vec4 v = inv_p * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float c = dist(texture(depth_tex, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX);
	float far = 0.0;
	far = max(far, dist(texture(depth_tex, SCREEN_UV + vec2(px.x, 0.0)).r, SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - c);
	far = max(far, dist(texture(depth_tex, SCREEN_UV - vec2(px.x, 0.0)).r, SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - c);
	far = max(far, dist(texture(depth_tex, SCREEN_UV + vec2(0.0, px.y)).r, SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - c);
	far = max(far, dist(texture(depth_tex, SCREEN_UV - vec2(0.0, px.y)).r, SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX) - c);
	ALBEDO = vec3(0.015, 0.01, 0.03);
	ALPHA = step(0.35 + c * 0.035, far) * strength * (1.0 - smoothstep(35.0, 80.0, c));
}
