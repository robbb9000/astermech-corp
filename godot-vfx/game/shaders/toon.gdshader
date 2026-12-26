// Flat facets with banded light: the look of every solid thing in the arena.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float glow = 0.0;     // self-lit amount
uniform float flash = 0.0;    // white hit flash

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = albedo.rgb * glow + vec3(1.0, 0.9, 1.0) * flash;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += floor(d * 5.0 + 0.5) / 5.0 * LIGHT_COLOR / PI;
}
