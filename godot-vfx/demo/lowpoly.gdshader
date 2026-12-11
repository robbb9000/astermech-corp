// Flat-shaded lit surface for the demo set (ground, pillars), so smooth meshes read as low-poly facets.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.2, 0.18, 0.25, 1.0);
uniform float roughness = 1.0;

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
}
