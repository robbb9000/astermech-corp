extends RefCounted
## Small building blocks for the game's low-poly models.

const FX := preload("res://vfx/arcane_fx.gd")
const TOON := preload("res://game/shaders/toon.gdshader")


static func mat(color: Color, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("glow", glow)
	return m


static func add(parent: Node3D, mesh: Mesh, m: Material, at := Vector3.ZERO, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = at
	n.rotation_degrees = rot_deg
	parent.add_child(n)
	return n


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func cyl(top: float, bottom: float, height: float, sides := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


## A tongue of flame standing on the origin: narrow foot, round belly, tip that leans and twists.
static func flame(radius: float, height: float) -> ArrayMesh:
	const SIDES := 6
	var profile := [[0.0, 0.55], [0.22, 1.0], [0.45, 0.8], [0.72, 0.36], [1.0, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var point := func(k: int, i: int) -> Vector3:
		var t: float = profile[k][0]
		var a := TAU * i / SIDES + t * 1.1
		var lean := sin(t * 4.2) * radius * 0.45
		return Vector3(cos(a) * profile[k][1] * radius + lean, t * height, sin(a) * profile[k][1] * radius)
	for k in profile.size() - 1:
		for i in SIDES:
			var a: Vector3 = point.call(k, i)
			var b: Vector3 = point.call(k, i + 1)
			var c: Vector3 = point.call(k + 1, i)
			var d: Vector3 = point.call(k + 1, i + 1)
			for v in [a, b, c, b, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func pivot(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


## Chunks thrown out of something that breaks.
static func debris(parent: Node3D, at: Vector3, color: Color, count: int, size: float) -> void:
	var mesh := box(Vector3.ONE * size)
	mesh.material = mat(color)
	var p := FX.particles({"amount": count, "lifetime": 0.9, "one_shot": true, "explosiveness": 1.0, "radius": size * 2.0,
		"direction": Vector3.UP, "spread": 70.0, "velocity": Vector2(2.5, 6.5), "gravity": Vector3(0, -15, 0), "spin": 400.0,
		"scale": Vector2(0.5, 1.3), "scale_curve": [Vector2(0, 1), Vector2(0.7, 0.8), Vector2(1, 0)], "mesh": mesh})
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.emitting = true
