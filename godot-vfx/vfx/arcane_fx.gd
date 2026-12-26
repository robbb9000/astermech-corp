class_name ArcaneFX
extends RefCounted
## Shared building blocks for the arcane effects: colour palettes, materials, low-poly meshes and particle presets.

const GLOW := preload("res://vfx/shaders/arcane_glow.gdshader")
const TRAIL := preload("res://vfx/shaders/arcane_trail.gdshader")
const SPARK := preload("res://vfx/shaders/arcane_spark.gdshader")
const RUNE := preload("res://vfx/shaders/arcane_rune.gdshader")
const RING := preload("res://vfx/shaders/arcane_ring.gdshader")
const ROCK := preload("res://vfx/shaders/arcane_rock.gdshader")
const SMOKE := preload("res://vfx/shaders/arcane_smoke.gdshader")
const BEAM := preload("res://vfx/shaders/arcane_beam.gdshader")
const VORTEX := preload("res://vfx/shaders/arcane_vortex.gdshader")
const STARBURST := preload("res://vfx/shaders/arcane_starburst.gdshader")
const CRATER := preload("res://vfx/shaders/crater.gdshader")
const FIRE := preload("res://vfx/shaders/fire_puff.gdshader")
const TrailScript := preload("res://vfx/arcane_trail.gd")

enum Shape { DIAMOND, STAR, ORB }


## hot = the white-hot centre, main = the body colour, deep = edges and tails.
static func palette(name: String) -> Dictionary:
	match name:
		"seeker":
			return {"hot": Color(1.0, 0.86, 0.97), "main": Color(1.0, 0.32, 0.86), "deep": Color(0.48, 0.12, 0.8)}
		"missile":
			return {"hot": Color(1.0, 0.9, 1.0), "main": Color(0.95, 0.38, 1.0), "deep": Color(0.5, 0.22, 1.0)}
		"fire":
			return {"hot": Color(1.0, 0.92, 0.6), "main": Color(1.0, 0.42, 0.06), "deep": Color(0.75, 0.08, 0.02)}
		"water":
			return {"hot": Color(0.8, 0.97, 1.0), "main": Color(0.12, 0.6, 1.0), "deep": Color(0.03, 0.2, 0.75)}
		"earth":
			return {"hot": Color(1.0, 0.85, 0.5), "main": Color(0.95, 0.55, 0.12), "deep": Color(0.45, 0.2, 0.05)}
		"nature":
			return {"hot": Color(0.9, 1.0, 0.7), "main": Color(0.25, 0.85, 0.3), "deep": Color(0.03, 0.4, 0.22)}
		"holy":
			return {"hot": Color(1.0, 0.97, 0.8), "main": Color(1.0, 0.72, 0.2), "deep": Color(0.8, 0.35, 0.05)}
		"comet":
			return {"hot": Color(0.9, 0.97, 1.0), "main": Color(0.58, 0.38, 1.0), "deep": Color(0.22, 0.55, 1.0)}
		"orb":
			return {"hot": Color(1.0, 0.75, 1.0), "main": Color(0.92, 0.12, 0.88), "deep": Color(0.42, 0.08, 1.0)}
		"arcane_orb":
			return {"hot": Color(1.0, 0.86, 1.0), "main": Color(1.0, 0.3, 0.9), "deep": Color(0.55, 0.2, 1.0), "accent": Color(0.35, 0.85, 1.0)}
		"torrent":
			return {"hot": Color(0.97, 0.92, 1.0), "main": Color(0.66, 0.36, 1.0), "deep": Color(0.32, 0.3, 1.0)}
		_:
			return {"hot": Color(0.95, 0.9, 1.0), "main": Color(0.62, 0.32, 1.0), "deep": Color(0.28, 0.22, 0.95)}


# ---------- materials ----------

## Set this before making effects for a bright scene. Glows normally add light, which turns white over sunny ground;
## in daylight mode they cover what is behind them instead, so they keep their colour.
static var daylight := false
static var _day_shaders := {}


static func _lit(shader: Shader) -> Shader:
	if not daylight:
		return shader
	if not _day_shaders.has(shader):
		var s := Shader.new()
		var code := shader.code.replace("blend_add", "blend_mix").strip_edges()
		s.code = code.trim_suffix("}") + """
	float peak = max(max(ALBEDO.r, ALBEDO.g), ALBEDO.b);
	ALBEDO /= max(peak, 0.001);
	ALPHA *= clamp(peak, 0.0, 1.0);
}
"""
		_day_shaders[shader] = s
	return _day_shaders[shader]



static func glow_material(core: Color, rim: Color, intensity := 2.0, rim_power := 2.0, noise_amount := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _lit(GLOW)
	m.set_shader_parameter("core_color", core)
	m.set_shader_parameter("rim_color", rim)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("rim_power", rim_power)
	m.set_shader_parameter("noise_amount", noise_amount)
	return m


static func trail_material(head: Color, tail: Color, intensity := 2.5, breakup := 0.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _lit(TRAIL)
	m.set_shader_parameter("head_color", head)
	m.set_shader_parameter("tail_color", tail)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("breakup", breakup)
	return m


static func spark_material(shape: int, intensity := 3.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _lit(SPARK)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("intensity", intensity)
	return m


static func rune_material(color: Color, fill: Color, intensity := 2.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _lit(RUNE)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("fill_color", fill)
	m.set_shader_parameter("intensity", intensity)
	return m


static func ring_material(color: Color, hot: Color, intensity := 3.0, thickness := 0.14) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _lit(RING)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("hot_color", hot)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("thickness", thickness)
	return m


static func rock_material(vein: Color, heat := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROCK
	m.set_shader_parameter("vein_color", vein)
	m.set_shader_parameter("heat", heat)
	return m


static func smoke_material(base: Color, edge: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SMOKE
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("edge_color", edge)
	return m


## Beam body for a cylinder along its length. Set beam_length every frame as the beam stretches; animate fade.
static func beam_material(core: Color, edge: Color, intensity := 3.0, noise_amount := 0.6, flow := 9.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _lit(BEAM)
	m.set_shader_parameter("core_color", core)
	m.set_shader_parameter("edge_color", edge)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("noise_amount", noise_amount)
	m.set_shader_parameter("flow", flow)
	return m


## Swirling vortex (dark centre, curling arms, sparkles, rim). billboard = true makes a QuadMesh face the camera.
static func vortex_material(pal: Dictionary, arms := 4.0, twist := 2.6, spin := 1.4, hole := 0.14, billboard := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = VORTEX
	m.set_shader_parameter("hot_color", pal.hot)
	m.set_shader_parameter("main_color", pal.main)
	m.set_shader_parameter("deep_color", pal.deep)
	m.set_shader_parameter("arms", arms)
	m.set_shader_parameter("twist", twist)
	m.set_shader_parameter("spin", spin)
	m.set_shader_parameter("hole", hole)
	m.set_shader_parameter("billboard", billboard)
	m.set_shader_parameter("seed", randf() * 100.0)
	return m


## Spiky explosion flash (billboard) or a jagged ring on the ground (ring_mode). Scale it up, animate fade.
static func starburst_material(color: Color, hot: Color, intensity := 3.0, ring_mode := false, billboard := false, spikes := 22.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _lit(STARBURST)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("hot_color", hot)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("ring_mode", ring_mode)
	m.set_shader_parameter("billboard", billboard)
	m.set_shader_parameter("spikes", spikes)
	m.set_shader_parameter("seed", randf() * 100.0)
	return m


## Scorched ground with glowing cracks. Animate heat (1 = glowing, 0 = cooled) and fade.
static func crater_material(glow: Color, seed_value := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CRATER
	m.set_shader_parameter("glow_color", glow)
	m.set_shader_parameter("seed", seed_value)
	return m


## Low-poly flame blob for particles: colour and burn-away come from the particle colour ramp.
static func fire_puff_mesh(radius := 0.5, seed_value := 3, intensity := 3.0) -> ArrayMesh:
	var m := faceted_sphere(radius, 0.25, seed_value, 0)
	var mat := ShaderMaterial.new()
	mat.shader = _lit(FIRE)
	mat.set_shader_parameter("intensity", intensity)
	m.surface_set_material(0, mat)
	return m


## Sets a shader parameter over time on a tween (for fades).
static func tween_param(tw: Tween, mat: ShaderMaterial, param: String, from: float, to: float, time: float) -> MethodTweener:
	return tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(param, v), from, to, time)


# ---------- meshes (flat-shaded, low-poly) ----------

## Icosphere with flat facets. jitter pushes corners in and out for rocks; subdivisions 0 = 20 faces, 1 = 80 faces.
static func faceted_sphere(radius: float, jitter := 0.0, seed_value := 0, subdivisions := 1, stretch := Vector3.ONE) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in verts.size():
		verts[i] = verts[i].normalized()
	var faces: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for _s in subdivisions:
		var cache := {}
		var split: Array = []
		for f in faces:
			var a := _midpoint(verts, cache, f[0], f[1])
			var b := _midpoint(verts, cache, f[1], f[2])
			var c := _midpoint(verts, cache, f[2], f[0])
			split.append_array([[f[0], a, c], [f[1], b, a], [f[2], c, b], [a, b, c]])
		faces = split
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in verts.size():
		verts[i] = verts[i] * (1.0 + rng.randf_range(-jitter, jitter)) * radius * stretch
	return _build(verts, faces)


## Long eight-sided crystal (an octahedron), pointing along -Z / +Z.
static func crystal(size: Vector3) -> ArrayMesh:
	var verts: Array[Vector3] = [
		Vector3(size.x, 0, 0), Vector3(-size.x, 0, 0), Vector3(0, size.y, 0), Vector3(0, -size.y, 0),
		Vector3(0, 0, size.z), Vector3(0, 0, -size.z)]
	var faces: Array = [[0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4], [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5]]
	return _build(verts, faces)


static func _midpoint(verts: Array[Vector3], cache: Dictionary, i: int, j: int) -> int:
	var key := Vector2i(mini(i, j), maxi(i, j))
	if cache.has(key):
		return cache[key]
	verts.append((verts[i] + verts[j]).normalized())
	cache[key] = verts.size() - 1
	return verts.size() - 1


static func _build(verts: Array[Vector3], faces: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var a: Vector3 = verts[f[0]]
		var b: Vector3 = verts[f[1]]
		var c: Vector3 = verts[f[2]]
		var centre := (a + b + c) / 3.0
		var n := (b - a).cross(c - a)
		if n.dot(centre) < 0.0:
			n = -n
		if (b - a).cross(c - a).dot(n) > 0.0:  # Godot draws clockwise faces as the front
			var tmp := b
			b = c
			c = tmp
		st.set_normal(n.normalized())
		st.add_vertex(a)
		st.set_normal(n.normalized())
		st.add_vertex(b)
		st.set_normal(n.normalized())
		st.add_vertex(c)
	return st.commit()


static func quad_plane(size := 2.0) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2(size, size)
	return p


# ---------- nodes ----------

static func mesh_node(mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func light(color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.6
	l.shadow_enabled = false
	return l


static func trail(follow: Node3D, width: float, lifetime: float, head: Color, tail: Color, intensity := 2.5, breakup := 0.6) -> MeshInstance3D:
	var tr: MeshInstance3D = TrailScript.new()
	tr.follow = follow
	tr.width = width
	tr.lifetime = lifetime
	tr.material_override = trail_material(head, tail, intensity, breakup)
	return tr


## A basis whose Y axis points along normal, for laying flat things on a surface.
static func basis_from_normal(normal: Vector3) -> Basis:
	var y := normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	return Basis(x, y, z)


## Particle emitter from a short config. Keys (all optional): amount, lifetime, one_shot, explosiveness, local,
## radius, surface (bool), direction, spread, velocity (Vector2 min/max), gravity, damping, scale (Vector2), spin, radial, tangential,
## scale_curve (Array of Vector2), colors (Array of Color, spread evenly), size, shape (Shape), intensity, mesh.
static func particles(cfg: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = int(cfg.get("amount", 16))
	p.lifetime = float(cfg.get("lifetime", 0.6))
	p.one_shot = bool(cfg.get("one_shot", false))
	p.explosiveness = float(cfg.get("explosiveness", 0.0))
	p.local_coords = bool(cfg.get("local", false))
	p.fixed_fps = 0
	p.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE if cfg.get("surface", false) else ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = float(cfg.get("radius", 0.05))
	m.direction = cfg.get("direction", Vector3.UP)
	m.spread = float(cfg.get("spread", 180.0))
	var v: Vector2 = cfg.get("velocity", Vector2(0.2, 1.0))
	m.initial_velocity_min = v.x
	m.initial_velocity_max = v.y
	m.gravity = cfg.get("gravity", Vector3.ZERO)
	var damping := float(cfg.get("damping", 0.0))
	m.damping_min = damping * 0.7
	m.damping_max = damping
	var s: Vector2 = cfg.get("scale", Vector2(0.8, 1.2))
	m.scale_min = s.x
	m.scale_max = s.y
	m.angle_min = 0.0
	m.angle_max = 360.0
	var spin := float(cfg.get("spin", 0.0))
	m.angular_velocity_min = -spin
	m.angular_velocity_max = spin
	var radial := float(cfg.get("radial", 0.0))
	m.radial_accel_min = radial
	m.radial_accel_max = radial
	var tangential := float(cfg.get("tangential", 0.0))
	m.tangential_accel_min = tangential
	m.tangential_accel_max = tangential
	m.lifetime_randomness = float(cfg.get("lifetime_random", 0.35))
	m.scale_curve = _curve_texture(cfg.get("scale_curve", [Vector2(0, 1), Vector2(1, 0)]))
	m.color_ramp = _gradient_texture(cfg.get("colors", [Color.WHITE, Color(1, 1, 1, 0)]))
	p.process_material = m

	if cfg.has("mesh"):
		p.draw_pass_1 = cfg["mesh"]
	else:
		var q := QuadMesh.new()
		var size := float(cfg.get("size", 0.1))
		q.size = Vector2(size, size)
		q.material = spark_material(int(cfg.get("shape", Shape.DIAMOND)), float(cfg.get("intensity", 3.0)))
		p.draw_pass_1 = q
	return p


static func _curve_texture(points: Array) -> CurveTexture:
	var c := Curve.new()
	for pt in points:
		c.add_point(pt)
	var ct := CurveTexture.new()
	ct.curve = c
	return ct


static func _gradient_texture(colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / maxf(colors.size() - 1, 1))
		cols.append(colors[i])
	g.offsets = offsets
	g.colors = cols
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt
