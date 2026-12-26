extends Node3D
## The island: a stepped mountain in the sea. Its height is a plain function, so walking, climbing and prop
## placement all read height_at() instead of using the physics engine.

const Kit := preload("res://game/kit.gd")
const FX := preload("res://vfx/arcane_fx.gd")

const HALF := 80              # the grid runs from -HALF to HALF metres
const N := HALF * 2 + 1
const COAST := 60.0
## Each step up the mountain: radius, height of its top, and centre z. The cliffs get taller as you go, and each
## needs one more spark than the last (see SPARK_CLIMB in hiker.gd).
const TIERS := [
	{"r": 41.0, "h": 5.6, "z": 0.0}, {"r": 32.0, "h": 12.5, "z": -2.0}, {"r": 23.5, "h": 22.5, "z": -4.0},
	{"r": 15.5, "h": 35.5, "z": -6.0}, {"r": 8.0, "h": 51.5, "z": -7.0}]
const PEAK := Vector3(0, 0, -7)

var solids: Array = []        # props you cannot walk through: [x, z, radius, top height]

var _h := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	_noise.seed = 5
	_noise.frequency = 0.045
	_h.resize(N * N)
	for j in N:
		for i in N:
			_h[j * N + i] = _shape(i - HALF, j - HALF)
	_build_ground()
	_build_water()
	_build_collision()


func _shape(x: float, z: float) -> float:
	var w := _noise.get_noise_2d(x, z)
	var h := lerpf(-4.0, 2.0, smoothstep(COAST + 7.0, COAST - 7.0, Vector2(x, z).length() + w * 9.0))
	h += _noise.get_noise_2d(x * 1.7 + 90.0, z * 1.7) * 0.45
	for t in TIERS:
		var d := Vector2(x, z - t.z).length() + _noise.get_noise_2d(x + t.h * 13.0, z) * minf(t.r * 0.18, 5.0)
		var top: float = t.h + _noise.get_noise_2d(x * 1.7, z * 1.7 + t.h * 7.0) * 0.45
		h = lerpf(h, top, smoothstep(t.r + 1.2, t.r - 1.2, d))
	return h


func _at(i: int, j: int) -> float:
	return _h[clampi(j, 0, N - 1) * N + clampi(i, 0, N - 1)]


## Ground height, matching the triangles you see.
func height_at(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, N - 1.001)
	var fz := clampf(z + HALF, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	if u + v < 1.0:
		var a := _at(i, j)
		return a + (_at(i + 1, j) - a) * u + (_at(i, j + 1) - a) * v
	var d := _at(i + 1, j + 1)
	return d + (_at(i, j + 1) - d) * (1.0 - u) + (_at(i + 1, j) - d) * (1.0 - v)


## Uphill direction times steepness (metres up per metre along), smoothed over about a metre.
func slope_at(x: float, z: float) -> Vector2:
	const E := 0.45
	return Vector2(height_at(x + E, z) - height_at(x - E, z), height_at(x, z + E) - height_at(x, z - E)) / (2.0 * E)


func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)


## Nearest flat, dry spot to a place, so hand-placed things never end up on a cliff.
func flat_spot(x: float, z: float) -> Vector3:
	for ring in 24:
		for k in 12:
			var p := Vector2(x, z) + Vector2.from_angle(TAU * k / 12.0) * ring * 0.5
			var ok := height_at(p.x, p.y) > 1.0
			for q in 6:
				var o := p + Vector2.from_angle(TAU * q / 6.0) * 1.6
				ok = ok and slope_at(o.x, o.y).length() < 0.6
			if ok:
				return on_ground(p.x, p.y)
	return on_ground(x, z)


func _build_ground() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/shaders/terrain.gdshader")
	const STEP := 20
	for cj in range(0, N - 1, STEP):
		for ci in range(0, N - 1, STEP):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in range(cj, cj + STEP):
				for i in range(ci, ci + STEP):
					for q in [[i, j], [i + 1, j], [i, j + 1], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						st.set_normal(Vector3.UP)
						st.add_vertex(Vector3(q[0] - HALF, _at(q[0], q[1]), q[1] - HALF))
			Kit.add(self, st.commit(), m)


# Only the spells use this, to find the ground and stop at cliffs.
func _build_collision() -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = N
	shape.map_depth = N
	shape.map_data = _h
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.add_child(col)
	add_child(body)


func _build_water() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/shaders/water.gdshader")
	Kit.add(self, FX.quad_plane(3000.0), m)


# ---------- props ----------

func scatter(keep_clear: Array) -> void:
	var leaves := [Kit.mat(Color(0.5, 0.52, 0.1)), Kit.mat(Color(0.32, 0.45, 0.12)), Kit.mat(Color(0.1, 0.36, 0.3)), Kit.mat(Color(0.14, 0.4, 0.2))]
	var bark := Kit.mat(Color(0.32, 0.2, 0.14))
	var stone := Kit.mat(Color(0.42, 0.39, 0.38))
	var blobs := []
	for i in 4:
		blobs.append(FX.faceted_sphere(1.0, 0.18, i + 1, 1, Vector3(1, 0.8, 1)))
	var trunk := Kit.cyl(0.14, 0.24, 1.0, 5)
	var pine := Kit.cyl(0.0, 1.0, 1.0, 6)
	var trees := 0
	for attempt in 1500:
		if trees >= 130:
			break
		var x := _rng.randf_range(-62, 62)
		var z := _rng.randf_range(-62, 62)
		var p := on_ground(x, z)
		if p.y < 1.6 or p.y > 45.0 or slope_at(x, z).length() > 0.4 or not _clear(p, keep_clear, 3.2) or not _clear_solids(p, 2.0):
			continue
		trees += 1
		var s := _rng.randf_range(0.8, 1.35)
		var t := Kit.pivot(self, p)
		t.rotation.y = _rng.randf() * TAU
		t.scale = Vector3.ONE * s
		var leaf: Material = leaves[_rng.randi() % 4]
		if p.y > 11.0 or _rng.randf() < 0.25:   # pines up high
			Kit.add(t, trunk, bark, Vector3(0, 0.5, 0))
			for k in 3:
				Kit.add(t, pine, leaves[2 + k % 2], Vector3(0, 1.4 + k * 0.85, 0)).scale = Vector3(1.2 - k * 0.3, 1.5, 1.2 - k * 0.3)
		else:
			Kit.add(t, trunk, bark, Vector3(0, 0.8, 0)).scale = Vector3(1, 1.8, 1)
			Kit.add(t, blobs[trees % 4], leaf, Vector3(0, 2.4, 0)).scale = Vector3.ONE * 1.25
			Kit.add(t, blobs[(trees + 1) % 4], leaf, Vector3(0.7, 1.9, 0.3)).scale = Vector3.ONE * 0.8
			Kit.add(t, blobs[(trees + 2) % 4], leaf, Vector3(-0.6, 2.1, -0.4)).scale = Vector3.ONE * 0.85
		solids.append([x, z, 0.35 * s, p.y + 3.0 * s])
	# boulders and fallen ruin blocks
	var rock := FX.faceted_sphere(1.0, 0.28, 9, 0, Vector3(1, 0.75, 1))
	for i in 70:
		var x := _rng.randf_range(-62, 62)
		var z := _rng.randf_range(-62, 62)
		var p := on_ground(x, z)
		if p.y < 0.4 or slope_at(x, z).length() > 0.5 or not _clear(p, keep_clear, 3.0) or not _clear_solids(p, 1.0):
			continue
		var s := _rng.randf_range(0.35, 1.0)
		if i % 3 == 0:
			Kit.add(self, Kit.box(Vector3(1.5, 0.9, 1.0) * s * 1.3), stone, p + Vector3(0, 0.3 * s, 0), Vector3(_rng.randf_range(-9, 9), _rng.randf() * 360, _rng.randf_range(-9, 9)))
		else:
			Kit.add(self, rock, stone, p + Vector3(0, 0.2 * s, 0), Vector3(0, _rng.randf() * 360, 0)).scale = Vector3.ONE * s
		solids.append([x, z, 0.8 * s, p.y + 0.8 * s])
	_multi(Kit.cyl(0.0, 0.07, 0.42, 3), Color(0.36, 0.46, 0.12), 1500, 1.6, 34.0, 0.12, true)
	_multi(Kit.box(Vector3(0.14, 0.12, 0.14)), Color(0.45, 0.6, 1.0), 130, 1.6, 20.0, 0.3)
	_multi(Kit.box(Vector3(0.14, 0.12, 0.14)), Color(1.0, 0.7, 0.75), 130, 1.6, 20.0, 0.3)


func _clear(p: Vector3, spots: Array, gap: float) -> bool:
	for s in spots:
		if Vector2(s.x - p.x, s.z - p.z).length() < gap:
			return false
	return true


func _clear_solids(p: Vector3, gap: float) -> bool:
	for s in solids:
		if Vector2(s[0] - p.x, s[1] - p.z).length() < gap + s[2]:
			return false
	return true


func _multi(mesh: Mesh, color: Color, count: int, low: float, high: float, lift := 0.12, sway := false) -> void:
	var places: Array[Transform3D] = []
	for attempt in count * 6:
		if places.size() >= count:
			break
		var x := _rng.randf_range(-62, 62)
		var z := _rng.randf_range(-62, 62)
		var y := height_at(x, z)
		if y > low and y < high and slope_at(x, z).length() < 0.5:
			places.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.4)), Vector3(x, y + lift, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = Kit.mat(color)
	if sway:
		node.material_override.set_shader_parameter("sway", 0.16)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
