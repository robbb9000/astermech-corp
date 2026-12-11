// Camera-facing particle sprite drawn from maths: 0 = hard diamond (low-poly look), 1 = four-point star, 2 = soft orb.
// Colour and fade come from the particle colour ramp.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform int shape = 0;
uniform float intensity = 3.0;

void vertex() {
	// Billboard each particle towards the camera, keeping its spin (INSTANCE_CUSTOM.x) and size.
	mat4 mat_world = mat4(
			normalize(INV_VIEW_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]),
			MODEL_MATRIX[3]);
	mat_world = mat_world * mat4(
			vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0),
			vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float m;
	if (shape == 0) {
		float d = abs(p.x) + abs(p.y);
		m = (1.0 - smoothstep(0.82, 1.0, d)) * 0.55 + (1.0 - smoothstep(0.0, 0.5, d)) * 0.7;
	} else if (shape == 1) {
		float arms = max(1.0 - (abs(p.x) * 5.0 + abs(p.y)), 1.0 - (abs(p.y) * 5.0 + abs(p.x)));
		float centre = 1.0 - smoothstep(0.0, 0.35, length(p));
		m = clamp(arms, 0.0, 1.0) + centre;
	} else {
		m = pow(clamp(1.0 - length(p), 0.0, 1.0), 2.0);
	}
	ALBEDO = COLOR.rgb * intensity;
	ALPHA = clamp(m * COLOR.a, 0.0, 1.0);
}
