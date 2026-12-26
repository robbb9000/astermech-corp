class_name ArcaneTorrent
extends Node3D
## Arcane Torrent, an ultimate: after a short wind-up a huge channelled beam of arcane energy pours from the caster's
## hand. It turns slowly, so the caster sweeps it across enemies, and it stops at the first thing it hits.
##
## Usage: add the scene, then call channel(hand_node, aim_point). While it runs, call aim_at(point) every frame (for
## example with the mouse position); the beam follows at turn_rate. tick(position, collider) fires every
## tick_interval while the beam is on something (deal damage there). stop() ends it early. finished fires at the end.

signal tick(position: Vector3, collider: Object)
signal shake_requested(strength: float, duration: float)
signal finished

const FX := preload("res://vfx/arcane_fx.gd")

@export var duration := 3.0           ## beam time, not counting the wind-up
@export var wind_up := 0.9
@export var max_length := 24.0
@export var width := 0.7             ## beam radius
@export var turn_rate := 38.0         ## degrees per second the beam can swing
@export var tick_interval := 0.25
@export var use_physics := true
@export_flags_3d_physics var collision_mask := 1
@export var palette_name := "torrent"

var _pal: Dictionary
var _hand: Node3D
var _dir := Vector3.FORWARD
var _desired := Vector3.FORWARD
var _len := 0.0
var _w := 0.0                         # 0..1 width multiplier, animated
var _on := false
var _ending := false
var _age := 0.0
var _tick_clock := 0.0
var _hit := {}

var _root: Node3D                     # at the hand, -Z along the beam
var _layers: Array[MeshInstance3D] = []
var _layer_mats: Array[ShaderMaterial] = []
var _layer_radius: Array[float] = []
var _helix: Array[MeshInstance3D] = []
var _sigils: Array[MeshInstance3D] = []
var _sigil_mats: Array[ShaderMaterial] = []
var _flare: MeshInstance3D
var _flare_mat: ShaderMaterial
var _hand_light: OmniLight3D
var _mid_light: OmniLight3D
var _tip: Node3D
var _tip_glow: MeshInstance3D
var _tip_mat: ShaderMaterial
var _tip_light: OmniLight3D
var _tip_sparks: GPUParticles3D
var _tip_ring: MeshInstance3D
var _ground: MeshInstance3D
var _ground_mat: ShaderMaterial
var _ground_y := 0.0
var _last_tip := Vector3.ZERO
var _was_hitting := false
var _gather: GPUParticles3D
var _beam_motes: GPUParticles3D
var _pulse_clock := 0.0


func channel(hand_node: Node3D, at: Vector3) -> void:
	_hand = hand_node
	top_level = true
	_pal = FX.palette(palette_name)
	global_position = _hand.global_position if is_instance_valid(_hand) else global_position
	_dir = (at - global_position).normalized()
	_desired = _dir
	_build()
	_run()


func aim_at(point: Vector3) -> void:
	var d := point - global_position
	if d.length_squared() > 0.01:
		_desired = d.normalized()


func stop() -> void:
	if not _ending:
		_end()


func is_firing() -> bool:
	return _on


## Current far end of the beam. For a piercing beam, set collision_mask to walls only and damage whatever is near
## the line from global_position to here.
func beam_end() -> Vector3:
	return global_position + _dir * _len


# ---------- build ----------

func _build() -> void:
	_root = Node3D.new()
	add_child(_root)

	# beam: a hot core, a streaming body and a faint wide haze
	var specs := [  # radius, core colour, edge colour, intensity, noise, flow
		[0.3, _pal.hot, _pal.main, 1.7, 0.3, 12.0],
		[0.75, _pal.main, _pal.deep, 0.9, 0.75, 9.0],
		[1.25, _pal.deep, _pal.deep, 0.45, 0.9, 6.0]]
	for s in specs:
		var mat := FX.beam_material(s[1], s[2], s[3], s[4], s[5])
		var m := FX.mesh_node(_tube(8), mat)
		m.visible = false
		_root.add_child(m)
		_layers.append(m)
		_layer_mats.append(mat)
		_layer_radius.append(s[0] * width)

	# two ribbons twisting round the beam
	for i in 2:
		var h := MeshInstance3D.new()
		h.mesh = ImmediateMesh.new()
		h.material_override = FX.trail_material(_pal.main, _pal.deep, 1.5, 0.45)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(h)
		_helix.append(h)

	# sigil rings standing in front of the hand
	for i in 3:
		var mat := FX.ring_material(_pal.main, _pal.hot, 1.6, 0.1 + 0.04 * i)
		var ring := FX.mesh_node(FX.quad_plane(), mat)
		ring.rotation.x = -PI / 2.0
		ring.position = Vector3(0, 0, -0.35 - 0.45 * i)
		ring.scale = Vector3.ONE * 0.01
		_root.add_child(ring)
		_sigils.append(ring)
		_sigil_mats.append(mat)

	# rune circle opening on the ground under the caster (wind-up)
	_ground_mat = FX.rune_material(_pal.main, _pal.deep, 2.0)
	_ground_mat.set_shader_parameter("fade", 0.0)
	_ground_mat.set_shader_parameter("spin", 0.9)
	_ground = FX.mesh_node(FX.quad_plane(), _ground_mat)
	_ground.top_level = true
	_ground.scale = Vector3.ONE * 0.01
	add_child(_ground)
	var gq := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 6.0, 1)
	var gh := get_world_3d().direct_space_state.intersect_ray(gq) if use_physics else {}
	_ground_y = (gh["position"].y + 0.04) if not gh.is_empty() else global_position.y - 1.3
	_ground.global_position = Vector3(global_position.x, _ground_y, global_position.z)

	# flare at the hand
	_flare_mat = FX.glow_material(_pal.hot, _pal.main, 2.0, 1.3, 0.3)
	_flare = FX.mesh_node(FX.faceted_sphere(1.0, 0.12, 7, 1), _flare_mat)
	_flare.scale = Vector3.ONE * 0.01
	_root.add_child(_flare)
	_hand_light = FX.light(_pal.main, 0.0, 6.0)
	_root.add_child(_hand_light)
	_mid_light = FX.light(_pal.main, 0.0, 9.0)
	_root.add_child(_mid_light)

	# energy rushing into the hand during the wind-up
	_gather = FX.particles({
		"amount": 40, "lifetime": 0.4, "radius": 1.6 * width + 0.6, "surface": true, "velocity": Vector2(0.0, 0.1),
		"radial": -9.0, "tangential": 4.0, "size": 0.1, "shape": FX.Shape.DIAMOND, "intensity": 4.0, "local": true,
		"scale_curve": [Vector2(0, 0.3), Vector2(0.5, 1), Vector2(1, 0.2)], "lifetime_random": 0.2,
		"colors": [Color(_pal.deep, 0.0), _pal.main, _pal.hot]})
	_root.add_child(_gather)

	# sparkles drifting off the beam (an emitter stretched along it, updated each frame)
	_beam_motes = FX.particles({
		"amount": 70, "lifetime": 0.7, "velocity": Vector2(0.3, 1.4), "damping": 1.0, "gravity": Vector3(0, 0.8, 0),
		"size": 0.1, "shape": FX.Shape.STAR, "intensity": 2.5, "colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]})
	(_beam_motes.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_beam_motes.emitting = false
	_root.add_child(_beam_motes)

	# where the beam lands
	_tip = Node3D.new()
	add_child(_tip)
	_tip.top_level = true
	_tip_mat = FX.glow_material(_pal.hot, _pal.main, 2.2, 1.2, 0.5)
	_tip_glow = FX.mesh_node(FX.faceted_sphere(1.0, 0.18, 3, 1), _tip_mat)
	_tip_glow.scale = Vector3.ONE * 0.01
	_tip.add_child(_tip_glow)
	_tip_light = FX.light(_pal.main, 0.0, 7.0)
	_tip.add_child(_tip_light)
	_tip_ring = FX.mesh_node(FX.quad_plane(), FX.ring_material(_pal.main, _pal.hot, 3.0, 0.18))
	_tip_ring.visible = false
	_tip.add_child(_tip_ring)
	_tip_sparks = FX.particles({
		"amount": 60, "lifetime": 0.55, "radius": 0.2, "spread": 70.0, "velocity": Vector2(3.0, 8.0),
		"gravity": Vector3(0, -9, 0), "damping": 2.0, "size": 0.14, "shape": FX.Shape.STAR, "intensity": 4.0,
		"colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]})
	_tip_sparks.emitting = false
	_tip.add_child(_tip_sparks)


# Low-poly open tube one unit long along -Z, radius 1. UV.x goes round, UV.y = 0 at the start, 1 at the end.
func _tube(segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	for j in rings:
		for i in segments:
			var quad := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
			for q in quad:
				var a := TAU * float(q[0]) / segments
				var n := Vector3(cos(a), sin(a), 0.0)
				var t := float(q[1]) / rings
				st.set_normal(n)
				st.set_uv(Vector2(float(q[0]) / segments, t))
				st.add_vertex(n + Vector3(0, 0, -t))
	return st.commit()


# ---------- timeline ----------

func _run() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ground, "scale", Vector3.ONE * (width * 3.2 + 1.2), wind_up * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, _ground_mat, "fade", 0.0, 1.0, wind_up * 0.5)
	shake_requested.emit(0.06, wind_up)
	tw.tween_property(_flare, "scale", Vector3.ONE * width * 0.6, wind_up).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_hand_light, "light_energy", 3.0, wind_up)
	for i in _sigils.size():
		var s := width * (1.9 - 0.4 * i)
		tw.tween_property(_sigils[i], "scale", Vector3.ONE * s, wind_up * 0.8).set_delay(i * 0.06) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(wind_up).timeout
	if _ending:
		return

	# fire: the beam punches out to full length, overshoots in width, then settles
	_on = true
	_gather.emitting = false
	_beam_motes.emitting = true
	for l in _layers:
		l.visible = true
	shake_requested.emit(0.6, 0.35)
	_pop(global_position + _dir * 0.3, _dir, 0.6, 34, 1.3)
	_flare.scale = Vector3.ONE * width * 0.95
	var fire := create_tween().set_parallel(true)
	fire.tween_method(func(v: float) -> void: _w = v, 0.0, 1.5, 0.08)
	fire.chain().tween_method(func(v: float) -> void: _w = v, 1.5, 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fire.tween_property(_tip_glow, "scale", Vector3.ONE * width * 1.8, 0.12)
	fire.tween_property(_flare, "scale", Vector3.ONE * width * 0.6, 0.3).set_delay(0.08)
	await get_tree().create_timer(0.3).timeout
	shake_requested.emit(0.12, duration)
	await get_tree().create_timer(maxf(duration - 0.3, 0.0)).timeout
	if not _ending:
		_end()


func _pop(at: Vector3, normal: Vector3, size: float, sparks: int, ring: float) -> void:
	var b := ArcaneBurst.new()
	add_child(b)
	b.top_level = true
	b.global_position = at
	b.play(_pal, size, normal, {"rune": false, "sparks": sparks, "motes": 6, "ring": ring})


func _end() -> void:
	_ending = true
	_on = false
	_gather.emitting = false
	_beam_motes.emitting = false
	_tip_sparks.emitting = false
	var was_on := _len > 0.5
	if was_on:
		_pop(global_position + _dir * 0.4, _dir, 0.55, 16, 0.8)
		if _was_hitting:
			_pop(_last_tip, _hit["normal"] if not _hit.is_empty() else Vector3.UP, 1.1, 30, 1.0)
		shake_requested.emit(0.25, 0.2)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ground, "scale", Vector3.ONE * 0.01, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	FX.tween_param(tw, _ground_mat, "fade", 1.0, 0.0, 0.4)
	# the beam thins to a thread and is gone
	tw.tween_method(func(v: float) -> void: _w = v, _w, 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for m in _layer_mats:
		FX.tween_param(tw, m, "fade", 1.0, 0.0, 0.4)
	for i in _sigils.size():
		tw.tween_property(_sigils[i], "scale", Vector3.ONE * 0.01, 0.3).set_delay(0.05 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_flare, "scale", Vector3.ONE * 0.01, 0.35)
	tw.tween_property(_tip_glow, "scale", Vector3.ONE * 0.01, 0.3)
	for l in [_hand_light, _mid_light, _tip_light]:
		tw.tween_property(l, "light_energy", 0.0, 0.35)
	tw.tween_property(_tip_ring, "scale", Vector3.ONE * 0.01, 0.25)
	await get_tree().create_timer(0.9).timeout
	finished.emit()
	queue_free()


# ---------- per frame ----------

func _physics_process(delta: float) -> void:
	if is_instance_valid(_hand):
		global_position = _hand.global_position
	# swing slowly towards where the caster is aiming
	var angle := _dir.angle_to(_desired)
	if angle > 0.0001:
		var stepa := minf(deg_to_rad(turn_rate) * delta, angle)
		var axis := _dir.cross(_desired)
		if axis.length_squared() < 1e-8:
			axis = Vector3.UP
		_dir = _dir.rotated(axis.normalized(), stepa).normalized()
	var up := Vector3.UP if absf(_dir.y) < 0.98 else Vector3.RIGHT
	_root.global_basis = Basis.looking_at(_dir, up)

	_hit = {}
	var reach := max_length
	if use_physics:
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + _dir * max_length, collision_mask)
		_hit = get_world_3d().direct_space_state.intersect_ray(q)
		if not _hit.is_empty():
			reach = global_position.distance_to(_hit["position"])
	# the beam shoots out fast when it starts, and snaps to whatever is in front of it
	var target_len := reach if (_on or _ending) else 0.0
	_len = move_toward(_len, target_len, 160.0 * delta) if target_len > _len else target_len

	if _on and not _hit.is_empty():
		_tick_clock += delta
		if _tick_clock >= tick_interval:
			_tick_clock -= tick_interval
			tick.emit(_hit["position"], _hit["collider"])


func _process(delta: float) -> void:
	if _root == null:
		return
	_age += delta
	var wob := 1.0 + 0.06 * sin(_age * 37.0) + 0.04 * sin(_age * 23.0)
	var L := maxf(_len, 0.01)
	for i in _layers.size():
		var r := _layer_radius[i] * _w * (wob if i != 0 else 1.0 + 0.1 * sin(_age * 51.0))
		_layers[i].scale = Vector3(r, r, L)
		_layers[i].rotation.z = _age * (2.0 + i)
		_layer_mats[i].set_shader_parameter("beam_length", L)
	for i in _sigils.size():
		_sigils[i].rotation.y = _age * (1.6 - 1.1 * i) * (1.0 if i % 2 == 0 else -1.0)
	_flare.rotation = Vector3(_age * 3.0, _age * 4.1, 0.0)
	var flick := 0.85 + 0.15 * sin(_age * 29.0)
	if _on:
		_hand_light.light_energy = 3.0 * flick
		_mid_light.light_energy = 3.0 * flick
	_mid_light.position = Vector3(0, 0, -L * 0.5)

	# the twisting ribbons
	for k in _helix.size():
		_draw_helix(_helix[k].mesh, L, k * PI)

	# sparkles all along the beam
	var pm := _beam_motes.process_material as ParticleProcessMaterial
	pm.emission_box_extents = Vector3(width * _w, width * _w, L * 0.5)
	_beam_motes.position = Vector3(0, 0, -L * 0.5)

	# the impact end
	_tip.global_position = global_position + _dir * L
	_tip_glow.rotation = Vector3(_age * 5.0, _age * 3.0, 0.0)
	var hitting := _on and not _hit.is_empty()
	_was_hitting = hitting or (_was_hitting and _ending)
	if hitting:
		_last_tip = _tip.global_position
	_ground.global_position = Vector3(global_position.x, _ground_y, global_position.z)
	_ground.rotation.y = 0.0
	_tip_sparks.emitting = hitting
	_tip_ring.visible = hitting
	if hitting:
		var n: Vector3 = _hit["normal"]
		_tip_sparks.global_basis = FX.basis_from_normal(n)
		_tip_ring.global_basis = FX.basis_from_normal(n).scaled(Vector3.ONE * width * (1.8 + 0.3 * sin(_age * 18.0)))
		_tip_ring.global_position = _tip.global_position + n * 0.05
		_tip_light.light_energy = 5.0 * flick
		_tip_glow.scale = Vector3.ONE * width * 1.8 * _w * (0.9 + 0.2 * sin(_age * 31.0))
	elif _on:
		_tip_light.light_energy = 1.5 * flick
		_tip_glow.scale = Vector3.ONE * width * 0.9 * _w


func _draw_helix(im: ImmediateMesh, L: float, phase: float) -> void:
	im.clear_surfaces()
	if _w < 0.02 or L < 0.2:
		return
	var steps := clampi(int(L * 5.0), 8, 200)
	var r := width * 0.95 * _w
	var half := 0.07 * maxf(_w, 0.3)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in steps + 1:
		var t := float(i) / steps
		var z := -t * L
		var a := z * 0.55 - _age * 8.0 + phase
		var radial := Vector3(cos(a), sin(a), 0.0)
		var tangent := Vector3(-sin(a), cos(a), 0.0)
		var c := radial * r * (1.0 + 0.25 * t) + Vector3(0, 0, z)
		for side in [-1.0, 1.0]:
			im.surface_set_uv(Vector2(t * 0.85, 0.5 + 0.5 * side))
			im.surface_set_uv2(Vector2(z, 0.0))
			im.surface_add_vertex(c + tangent * half * side)
	im.surface_end()
