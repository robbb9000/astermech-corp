class_name ArcaneOrb
extends Node3D
## Arcane Orb: energy streams into the caster's hand and forms a glassy orb with a white-hot core and crackling
## cyan arcs. It floats slowly forward trailing twisting pink and cyan ribbons, passes through enemies (sparks fly
## off each one), and at the end of its path implodes and detonates: a spiky flash, debris, a jagged ground ring,
## rising sparks, lightning skittering over the ground, a ring of sparkles, smoke and a glowing ember scorch.
##
## Usage: add the scene, then call cast(hand_node, aim_point). hit(collider, position) fires once per body the orb
## passes through (set collision_mask to your enemy layer). exploded(position, radius) fires at the end.

signal hit(collider: Object, position: Vector3)
signal exploded(position: Vector3, radius: float)
signal shake_requested(strength: float, duration: float)
signal finished

const FX := preload("res://vfx/arcane_fx.gd")
const BurstScript := preload("res://vfx/arcane_burst.gd")

@export var wind_up := 0.75
@export var speed := 6.0
@export var travel := 16.0
@export var orb_radius := 0.7
@export var blast_radius := 5.0
@export_flags_3d_physics var collision_mask := 2   ## bodies the orb passes through and hits (not the ground)
@export_flags_3d_physics var ground_mask := 1      ## used to find the ground under the explosion
@export var palette_name := "arcane_orb"

var _pal: Dictionary
var _hand: Node3D
var _dir := Vector3.FORWARD
var _orb: Node3D
var _shell: MeshInstance3D
var _shell_mat: ShaderMaterial
var _core: MeshInstance3D
var _heart_mat: ShaderMaterial
var _light: OmniLight3D
var _braid: Node3D
var _arcs: Array[Node3D] = []
var _gather: GPUParticles3D
var _gather_arcs: Array[Node3D] = []
var _gather_trails: Array = []
var _emitters: Array[GPUParticles3D] = []
var _trails: Array = []
var _flying := false
var _done := false
var _travelled := 0.0
var _age := 0.0
var _already_hit := {}
var _ground_arcs: MeshInstance3D
var _ground_arc_time := 0.0
var _ground_center := Vector3.ZERO


func cast(hand_node: Node3D, at: Vector3) -> void:
	_hand = hand_node
	top_level = true
	_pal = FX.palette(palette_name)
	global_position = _hand.global_position
	var d := at - global_position
	d.y = 0.0
	_dir = d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD
	_build_orb()
	_charge()


# ---------- the orb ----------

func _build_orb() -> void:
	_orb = Node3D.new()
	add_child(_orb)
	_orb.scale = Vector3.ONE * 0.05

	# glassy faceted shell, a swirling heart and a white-hot core
	_shell_mat = FX.glow_material(Color(0.12, 0.02, 0.18), _pal.hot, 1.6, 2.2, 0.15)
	_shell = FX.mesh_node(FX.faceted_sphere(orb_radius, 0.04, 5, 1), _shell_mat)
	_orb.add_child(_shell)
	_heart_mat = FX.vortex_material(_pal, 3.0, 2.6, 2.2, 0.0, true)
	_heart_mat.set_shader_parameter("intensity", 1.4)
	_heart_mat.set_shader_parameter("body_alpha", 0.7)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var heart := FX.mesh_node(q, _heart_mat)
	heart.scale = Vector3.ONE * orb_radius * 0.85
	_orb.add_child(heart)
	_core = FX.mesh_node(FX.faceted_sphere(orb_radius * 0.33, 0.0, 1, 1), FX.glow_material(_pal.hot, _pal.main, 3.2, 1.0))
	_orb.add_child(_core)
	_light = FX.light(_pal.main, 0.0, 6.0)
	_orb.add_child(_light)

	# cyan arcs flickering over the surface
	for i in 4:
		var a := Node3D.new()
		_orb.add_child(a)
		_arcs.append(a)
		var tr := FX.trail(a, 0.05, 0.1, Color(1, 1, 1), _pal.accent, 3.2, 0.05)
		add_child(tr)
		_trails.append(tr)

	# two anchors circling behind it draw the twisting pink and cyan ribbons
	_braid = Node3D.new()
	_orb.add_child(_braid)
	var cols := [_pal.main, _pal.accent]
	for i in 2:
		var anchor := Node3D.new()
		var a := PI * i
		anchor.position = Vector3(cos(a), sin(a), 0.0) * orb_radius * 0.6
		_braid.add_child(anchor)
		var tr := FX.trail(anchor, 0.34, 1.0, cols[i], _pal.deep, 2.8, 0.4)
		tr.emitting = false
		add_child(tr)
		_trails.append(tr)
	var soft := FX.trail(_orb, orb_radius * 1.1, 0.5, _pal.main, _pal.deep, 1.0, 0.7)
	soft.emitting = false
	add_child(soft)
	_trails.append(soft)

	# sparkles shed behind it, and a few around it
	_add_emitter(FX.particles({
		"amount": 70, "lifetime": 0.9, "radius": orb_radius * 0.8, "velocity": Vector2(0.1, 0.6), "damping": 1.0,
		"size": 0.09, "shape": FX.Shape.STAR, "intensity": 3.5, "colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]}), _orb)
	_add_emitter(FX.particles({
		"amount": 30, "lifetime": 0.6, "radius": orb_radius, "velocity": Vector2(0.2, 0.8), "damping": 1.0,
		"size": 0.07, "shape": FX.Shape.DIAMOND, "intensity": 3.5, "colors": [Color(1, 1, 1), _pal.accent, Color(_pal.accent, 0.0)]}), _orb)


func _add_emitter(e: GPUParticles3D, parent: Node3D) -> void:
	e.emitting = false
	_emitters.append(e)
	parent.add_child(e)


# ---------- timeline ----------

func _charge() -> void:
	# streaks of energy spiral into the hand while the orb swells there
	_gather = FX.particles({
		"amount": 60, "lifetime": 0.55, "radius": 1.8, "surface": true, "velocity": Vector2(0.0, 0.2), "local": true,
		"radial": -6.0, "tangential": 5.0, "size": 0.12, "shape": FX.Shape.DIAMOND, "intensity": 4.0,
		"scale_curve": [Vector2(0, 0.3), Vector2(0.4, 1), Vector2(1, 0.2)], "lifetime_random": 0.2,
		"colors": [Color(_pal.deep, 0.0), _pal.main, _pal.hot]})
	_orb.add_child(_gather)
	for i in 3:
		var a := Node3D.new()
		_orb.add_child(a)
		_gather_arcs.append(a)
		var tr := FX.trail(a, 0.06, 0.12, Color(1, 1, 1), _pal.accent, 3.0, 0.05)
		add_child(tr)
		_gather_trails.append(tr)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_orb, "scale", Vector3.ONE, wind_up).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_light, "light_energy", 3.0, wind_up)
	for e in _emitters:
		e.emitting = true
	await get_tree().create_timer(wind_up).timeout
	_gather.emitting = false
	_gather_arcs.clear()
	for tr in _gather_trails:
		tr.stop()
	# release: it pulls away from the hand and starts to float forward
	_orb.top_level = true
	_orb.global_position = global_position + _dir * 0.4
	for tr in _trails:
		if is_instance_valid(tr):
			tr.emitting = true
	_flying = true
	shake_requested.emit(0.15, 0.2)


func _physics_process(delta: float) -> void:
	if not _flying or _done:
		return
	var step := _dir * speed * delta
	_orb.global_position += step
	_travelled += step.length()
	# whatever it passes through gets hit once, with sparks
	var shape := SphereShape3D.new()
	shape.radius = orb_radius
	var qp := PhysicsShapeQueryParameters3D.new()
	qp.shape = shape
	qp.transform = Transform3D(Basis(), _orb.global_position)
	qp.collision_mask = collision_mask
	for res in get_world_3d().direct_space_state.intersect_shape(qp, 8):
		var c: Object = res["collider"]
		if c == null or _already_hit.has(c.get_instance_id()):
			continue
		_already_hit[c.get_instance_id()] = true
		var contact := _orb.global_position + _dir * orb_radius * 0.6
		hit.emit(c, contact)
		_contact_sparks(contact)
	if _travelled >= travel:
		_explode()


func _contact_sparks(at: Vector3) -> void:
	var b := BurstScript.new()
	get_parent().add_child(b)
	b.global_position = at
	b.play(_pal, 0.7, -_dir, {"rune": false, "sparks": 40, "motes": 8, "ring": 1.2, "light": 0.8, "spark_speed": 1.2})
	shake_requested.emit(0.12, 0.15)


func _process(delta: float) -> void:
	if _orb == null:
		return
	_age += delta
	_shell.rotation = Vector3(_age * 0.7, _age * 1.3, 0.0)
	_core.scale = Vector3.ONE * (1.0 + 0.12 * sin(_age * 21.0))
	if _flying:
		_braid.global_basis = Basis.looking_at(_dir, Vector3.UP) * Basis(Vector3.BACK, _age * 7.0)
		_light.light_energy = 3.0 * (0.85 + 0.15 * sin(_age * 19.0))
	for a in _arcs:
		a.position = _rand_dir() * orb_radius * randf_range(0.85, 1.25)
	for a in _gather_arcs:
		a.position = _rand_dir() * randf_range(0.4, 1.5)
	if _ground_arcs != null:
		_ground_arc_time -= delta
		if _ground_arc_time <= 0.0:
			_ground_arc_time = 0.06
			_draw_ground_arcs()


func _rand_dir() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()


# ---------- the explosion ----------

func _explode() -> void:
	_done = true
	for e in _emitters:
		e.emitting = false
	for tr in _trails:
		if is_instance_valid(tr):
			tr.stop()
	var c := _orb.global_position
	# find the ground under it
	var g := Vector3(c.x, 0.0, c.z)
	var hitg := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 10.0, ground_mask))
	if not hitg.is_empty():
		g = hitg["position"]
	_ground_center = g

	# a quick implosion before the blast
	var imp := create_tween().set_parallel(true)
	imp.tween_property(_orb, "scale", Vector3.ONE * 0.35, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	imp.tween_property(_light, "light_energy", 8.0, 0.14)
	await imp.finished
	_orb.visible = false
	exploded.emit(c, blast_radius)
	shake_requested.emit(0.9, 0.6)
	var R := blast_radius
	var tw := create_tween().set_parallel(true)

	# light
	var flash_light := FX.light(_pal.main, 18.0, R * 3.0)
	add_child(flash_light)
	flash_light.global_position = c + Vector3.UP * 0.5
	tw.tween_property(flash_light, "light_energy", 0.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# spiky flash facing the camera, and a white dome
	var star_mat := FX.starburst_material(_pal.main, _pal.hot, 3.2, false, true, 20.0)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var star := FX.mesh_node(q, star_mat)
	add_child(star)
	star.global_position = c
	star.scale = Vector3.ONE * 0.3
	tw.tween_property(star, "scale", Vector3.ONE * R * 1.05, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, star_mat, "fade", 1.0, 0.0, 0.45).set_delay(0.1)
	var dome_mat := FX.glow_material(_pal.hot, _pal.main, 3.5, 1.2, 0.3)
	var dome := FX.mesh_node(FX.faceted_sphere(1.0, 0.08, 9, 1), dome_mat)
	add_child(dome)
	dome.global_position = c
	dome.scale = Vector3.ONE * 0.3
	tw.tween_property(dome, "scale", Vector3.ONE * R * 0.45, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, dome_mat, "fade", 1.0, 0.0, 0.3).set_delay(0.05)

	# jagged ring blasting out along the ground
	var ring_mat := FX.starburst_material(_pal.main, _pal.hot, 3.0, true, false, 34.0)
	var ring := FX.mesh_node(FX.quad_plane(), ring_mat)
	add_child(ring)
	ring.global_position = g + Vector3.UP * 0.05
	ring.scale = Vector3.ONE * 0.3
	tw.tween_property(ring, "scale", Vector3.ONE * R * 1.25, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, ring_mat, "fade", 1.0, 0.0, 0.9).set_delay(0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# dark debris thrown up and out
	var chunk := FX.faceted_sphere(0.22, 0.35, 21, 0)
	chunk.surface_set_material(0, FX.rock_material(_pal.main, 0.35))
	var debris := FX.particles({
		"amount": 18, "lifetime": 1.3, "one_shot": true, "explosiveness": 1.0, "radius": 0.4, "spread": 55.0,
		"velocity": Vector2(5.0, 10.0), "gravity": Vector3(0, -16, 0), "scale": Vector2(0.6, 1.6), "spin": 8.0,
		"scale_curve": [Vector2(0, 1), Vector2(0.85, 1), Vector2(1, 0)], "colors": [Color.WHITE, Color.WHITE], "mesh": chunk})
	_one_shot(debris, c)

	# sparks bursting out and rising
	_one_shot(FX.particles({
		"amount": 110, "lifetime": 1.4, "one_shot": true, "explosiveness": 0.9, "radius": 0.5, "spread": 70.0,
		"velocity": Vector2(4.0, 12.0), "gravity": Vector3(0, -2.5, 0), "damping": 2.5, "size": 0.16,
		"shape": FX.Shape.STAR, "intensity": 4.0, "colors": [_pal.hot, _pal.main, _pal.main, Color(_pal.deep, 0.0)]}), c)

	# a ring of slow sparkles round the blast edge
	await get_tree().create_timer(0.25).timeout
	var dots := FX.particles({
		"amount": 120, "lifetime": 2.2, "one_shot": true, "explosiveness": 0.7, "velocity": Vector2(0.1, 0.5),
		"direction": Vector3.UP, "spread": 30.0, "gravity": Vector3(0, 0.3, 0), "size": 0.1, "shape": FX.Shape.DIAMOND,
		"intensity": 3.5, "lifetime_random": 0.5, "scale_curve": [Vector2(0, 0.4), Vector2(0.2, 1), Vector2(1, 0)],
		"colors": [Color(1, 1, 1), _pal.accent, Color(_pal.main, 0.0)]})
	var dm := dots.process_material as ParticleProcessMaterial
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	dm.emission_ring_axis = Vector3.UP
	dm.emission_ring_radius = R
	dm.emission_ring_inner_radius = R * 0.85
	dm.emission_ring_height = 0.0
	_one_shot(dots, g + Vector3.UP * 0.15)

	# purple smoke rolling outward
	var smoke_mesh := FX.faceted_sphere(0.5, 0.25, 23, 1)
	smoke_mesh.surface_set_material(0, FX.smoke_material(Color(0.2, 0.12, 0.3), _pal.main))
	_one_shot(FX.particles({
		"amount": 16, "lifetime": 2.0, "one_shot": true, "explosiveness": 0.8, "radius": R * 0.35,
		"direction": Vector3.UP, "spread": 80.0, "velocity": Vector2(1.0, 2.5), "damping": 1.6,
		"gravity": Vector3(0, 0.5, 0), "scale": Vector2(1.4, 2.6), "spin": 1.0,
		"scale_curve": [Vector2(0, 0.3), Vector2(0.4, 1), Vector2(1, 0.8)],
		"colors": [Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)], "mesh": smoke_mesh}), g + Vector3.UP * 0.3)

	# glowing ember scorch left on the ground
	var scorch_mat := FX.crater_material(Color(1.0, 0.45, 0.12), randf() * 50.0)
	var scorch := FX.mesh_node(FX.quad_plane(), scorch_mat)
	add_child(scorch)
	scorch.global_position = g + Vector3.UP * 0.03
	scorch.scale = Vector3.ONE * R * 0.6
	var st := create_tween()
	FX.tween_param(st, scorch_mat, "heat", 1.0, 0.0, 3.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	FX.tween_param(st, scorch_mat, "fade", 1.0, 0.0, 1.2)

	# cyan lightning skittering over the ground for a moment
	_ground_arcs = MeshInstance3D.new()
	_ground_arcs.mesh = ImmediateMesh.new()
	_ground_arcs.top_level = true
	var arc_mat := FX.trail_material(Color(1, 1, 1), _pal.accent, 3.2, 0.0)
	_ground_arcs.material_override = arc_mat
	_ground_arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground_arcs)
	var at := create_tween()
	at.tween_interval(0.9)
	at.tween_callback(func() -> void: _ground_arcs.visible = false)

	await get_tree().create_timer(4.0).timeout
	finished.emit()
	queue_free()


func _one_shot(p: GPUParticles3D, at: Vector3) -> void:
	add_child(p)
	p.global_position = at
	p.emitting = true


func _draw_ground_arcs() -> void:
	var im := _ground_arcs.mesh as ImmediateMesh
	im.clear_surfaces()
	if not _ground_arcs.visible:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var R := blast_radius
	for k in 5:
		var ang := randf() * TAU
		var p := _ground_center + Vector3(cos(ang), 0, sin(ang)) * R * randf_range(0.15, 0.4) + Vector3.UP * 0.07
		var segs := 7
		for s in segs:
			ang += randf_range(-0.6, 0.6)
			var q := p + Vector3(cos(ang), 0, sin(ang)) * R * randf_range(0.07, 0.13)
			var side := (q - p).cross(Vector3.UP).normalized() * 0.04
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			_quad(im, p - side, p + side, q + side, q - side, t0, t1)
			p = q
	im.surface_end()


func _quad(im: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, t0: float, t1: float) -> void:
	var verts := [[a, t0, 0.0], [b, t0, 1.0], [c, t1, 1.0], [a, t0, 0.0], [c, t1, 1.0], [d, t1, 0.0]]
	for v in verts:
		im.surface_set_uv(Vector2(v[1] * 0.8, v[2]))
		im.surface_set_uv2(Vector2(v[1], 0.0))
		im.surface_add_vertex(v[0])
