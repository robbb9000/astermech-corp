class_name FireBall
extends Node3D
## Great fireball, breathed out: a cone of flame pours from the caster's mouth and swells into a huge rolling ball of
## fire that moves forward, then bursts on contact (or at the end of its range), leaving smoke and a scorched,
## glowing crater on the ground.
##
## Usage: add the scene, then call cast(mouth_position, direction). It emits impacted(position, radius) when it
## bursts (deal area damage there) and shake_requested(strength, duration) for camera shake. Frees itself when done.

signal impacted(position: Vector3, radius: float)
signal shake_requested(strength: float, duration: float)

const FX := preload("res://vfx/arcane_fx.gd")

@export var radius := 2.0             ## size of the fully grown ball
@export var speed := 7.0
@export var travel := 12.0            ## bursts after this distance if it hits nothing
@export var grow_time := 0.4
@export var breath_time := 0.55       ## how long the flame stream pours before the ball leaves
@export var use_physics := true
@export_flags_3d_physics var collision_mask := 1
@export var palette_name := "fire"

var _pal: Dictionary
var _dir := Vector3.FORWARD
var _ball: Node3D
var _shells: Array[MeshInstance3D] = []
var _shell_mats: Array[ShaderMaterial] = []
var _licks: GPUParticles3D
var _extra: Array[GPUParticles3D] = []
var _embers: GPUParticles3D
var _light: OmniLight3D
var _grow := 0.0
var _moving := false
var _done := false
var _travelled := 0.0
var _age := 0.0


func cast(mouth: Vector3, direction: Vector3) -> void:
	top_level = true
	_pal = FX.palette(palette_name)
	_dir = direction.normalized() if direction.length_squared() > 0.0001 else Vector3.FORWARD
	global_position = mouth
	_breath(mouth)
	_build_ball(mouth + _dir * 1.0)
	# the stream feeds a ball that swells ahead of the mouth, then it rolls away
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: _grow = v, 0.05, 0.55, breath_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ball, "global_position", mouth + _dir * (radius * 0.6 + 1.0), breath_time + grow_time)
	tw.chain().tween_method(func(v: float) -> void: _grow = v, 0.55, 1.0, grow_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(breath_time + grow_time * 0.5).timeout
	_moving = true


# the stream of flame pouring out of the mouth
func _breath(mouth: Vector3) -> void:
	var stream := FX.particles({
		"amount": 70, "lifetime": 0.4, "radius": 0.08, "direction": Vector3(0, 0, -1), "spread": 12.0,
		"velocity": Vector2(5.0, 8.0), "damping": 4.0, "scale": Vector2(0.4, 0.9), "spin": 4.0,
		"scale_curve": [Vector2(0, 0.25), Vector2(0.35, 1), Vector2(1, 0.7)],
		"colors": [Color(_pal.hot, 1.0), Color(_pal.main, 0.85), Color(_pal.deep, 0.3), Color(_pal.deep, 0.0)],
		"mesh": FX.fire_puff_mesh(0.5, 11, 1.6)})
	add_child(stream)
	stream.global_position = mouth
	stream.look_at(mouth + _dir, Vector3.UP if absf(_dir.y) < 0.98 else Vector3.RIGHT)
	var flash := FX.light(_pal.main, 4.0, 6.0)
	add_child(flash)
	flash.global_position = mouth
	await get_tree().create_timer(breath_time).timeout
	stream.emitting = false
	create_tween().tween_property(flash, "light_energy", 0.0, 0.3)


func _build_ball(at: Vector3) -> void:
	_ball = Node3D.new()
	add_child(_ball)
	_ball.global_position = at
	var specs := [  # radius, jitter, seed, core, rim, intensity, rim power, noise
		[0.5, 0.06, 2, _pal.hot, _pal.main, 1.8, 1.4, 0.15],
		[0.74, 0.16, 6, _pal.main, _pal.deep, 1.1, 1.0, 0.6]]
	for s in specs:
		var mat := FX.glow_material(s[3], s[4], s[5], s[6], s[7])
		mat.set_shader_parameter("noise_speed", 1.6)
		var shell := FX.mesh_node(FX.faceted_sphere(s[0], s[1], s[2], 1), mat)
		_ball.add_child(shell)
		_shells.append(shell)
		_shell_mats.append(mat)

	# the boiling surface: flame blobs that ride with the ball (local, so they scale with it)
	var body := FX.particles({
		"amount": 46, "lifetime": 0.5, "radius": 0.62, "surface": true, "local": true,
		"velocity": Vector2(0.4, 1.0), "damping": 1.0, "scale": Vector2(0.45, 0.85), "spin": 3.0,
		"scale_curve": [Vector2(0, 0.3), Vector2(0.35, 1), Vector2(1, 0.4)],
		"colors": [Color(_pal.main, 1.0), Color(_pal.main, 0.85), Color(_pal.deep, 0.4), Color(_pal.deep, 0.0)],
		"mesh": FX.fire_puff_mesh(0.5, 9, 1.1)})
	_ball.add_child(body)
	_extra.append(body)
	# flames licking off and streaming behind (world space)
	_licks = FX.particles({
		"amount": 60, "lifetime": 0.6, "radius": 0.7, "surface": true, "spread": 180.0,
		"velocity": Vector2(0.5, 1.5), "gravity": Vector3(0, 3.0, 0), "damping": 1.0,
		"scale": Vector2(0.35, 0.8) * radius, "spin": 3.0, "scale_curve": [Vector2(0, 0.4), Vector2(0.3, 1), Vector2(1, 0.2)],
		"colors": [Color(_pal.hot, 1.0), Color(_pal.main, 0.8), Color(_pal.deep, 0.35), Color(_pal.deep, 0.0)],
		"mesh": FX.fire_puff_mesh(0.5, 4, 1.4)})
	_ball.add_child(_licks)
	_embers = FX.particles({
		"amount": 40, "lifetime": 0.9, "radius": 0.6, "velocity": Vector2(0.5, 2.5), "gravity": Vector3(0, 2.0, 0),
		"damping": 0.5, "size": 0.12, "shape": FX.Shape.DIAMOND, "intensity": 4.0,
		"colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]})
	_ball.add_child(_embers)
	_light = FX.light(_pal.main, 0.0, 10.0)
	_ball.add_child(_light)
	_ball.scale = Vector3.ONE * 0.01


func _process(delta: float) -> void:
	if _ball == null or _done:
		return
	_age += delta
	var r := maxf(radius * _grow, 0.01)
	_ball.scale = Vector3.ONE * r
	for i in _shells.size():
		var sp := 1.0 + i * 0.7
		_shells[i].rotation = Vector3(_age * 0.9 * sp, _age * 1.4 * sp, _age * 0.5)
	_shells[1].scale = Vector3.ONE * (1.0 + 0.06 * sin(_age * 17.0))
	_light.light_energy = 4.0 * _grow * (0.85 + 0.15 * sin(_age * 21.0))


func _physics_process(delta: float) -> void:
	if not _moving or _done:
		return
	var r := radius * _grow
	var step := _dir * speed * delta
	var front := _ball.global_position + _dir * r * 0.8
	if use_physics:
		var q := PhysicsRayQueryParameters3D.create(_ball.global_position, front + step, collision_mask)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			_burst(hit["position"] - _dir * r * 0.4)
			return
	_ball.global_position += step
	_travelled += step.length()
	if _travelled >= travel:
		_burst(_ball.global_position)


func _burst(at: Vector3) -> void:
	_done = true
	_ball.global_position = at
	var r := radius
	_licks.emitting = false
	_embers.emitting = false
	for e in _extra:
		e.emitting = false
	impacted.emit(at, r * 1.6)
	shake_requested.emit(0.35, 0.45)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ball, "scale", Vector3.ONE * r * 1.8, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	for m in _shell_mats:
		FX.tween_param(tw, m, "fade", 1.0, 0.0, 0.4).set_delay(0.05)
	_light.light_energy = 14.0
	tw.tween_property(_light, "light_energy", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# a burst of flame blobs
	var blast := FX.particles({
		"amount": 40, "lifetime": 0.8, "one_shot": true, "explosiveness": 0.95, "radius": r * 0.5,
		"velocity": Vector2(3.0, 7.0) * r * 0.5, "damping": 5.0, "gravity": Vector3(0, 3, 0),
		"scale": Vector2(1.2, 2.4) * r * 0.5, "spin": 3.0,
		"scale_curve": [Vector2(0, 0.5), Vector2(0.25, 1), Vector2(1, 0.6)],
		"colors": [Color(_pal.hot, 1.0), Color(_pal.main, 0.9), Color(_pal.deep, 0.4), Color(_pal.deep, 0.0)],
		"mesh": FX.fire_puff_mesh(0.5, 8, 1.6)})
	add_child(blast)
	blast.global_position = at

	# dark smoke that rolls up with a hot edge
	var smoke := FX.particles({
		"amount": 22, "lifetime": 1.8, "one_shot": true, "explosiveness": 0.8, "radius": r * 0.6,
		"velocity": Vector2(0.8, 2.5) * r * 0.5, "damping": 1.5, "gravity": Vector3(0, 1.6, 0),
		"scale": Vector2(1.0, 2.0) * r * 0.5, "spin": 1.0,
		"scale_curve": [Vector2(0, 0.4), Vector2(0.4, 1), Vector2(1, 0.9)],
		"colors": [Color(0.12, 0.08, 0.07, 1.0), Color(0.1, 0.09, 0.09, 0.8), Color(0.1, 0.1, 0.1, 0.0)],
		"mesh": _smoke_mesh()})
	add_child(smoke)
	smoke.global_position = at

	var sparks := FX.particles({
		"amount": 40, "lifetime": 0.8, "one_shot": true, "explosiveness": 1.0, "radius": r * 0.4,
		"velocity": Vector2(5.0, 12.0), "gravity": Vector3(0, -9, 0), "damping": 1.5, "size": 0.16,
		"shape": FX.Shape.STAR, "intensity": 4.0, "colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]})
	add_child(sparks)
	sparks.global_position = at

	_scorch(at, r)
	get_tree().create_timer(5.5).timeout.connect(queue_free)


func _smoke_mesh() -> ArrayMesh:
	var m := FX.faceted_sphere(0.5, 0.25, 21, 1)
	m.surface_set_material(0, FX.smoke_material(Color(0.1, 0.08, 0.08), _pal.main))
	return m


# glowing crater where the blast meets the ground
func _scorch(at: Vector3, r: float) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * (r * 2.5 + 1.0), collision_mask)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var mat := FX.crater_material(_pal.main, randf() * 50.0)
	var decal := FX.mesh_node(FX.quad_plane(), mat)
	add_child(decal)
	decal.global_basis = FX.basis_from_normal(hit["normal"]).scaled(Vector3.ONE * r * 1.4)
	decal.global_position = hit["position"] + hit["normal"] * 0.03
	var tw := create_tween()
	FX.tween_param(tw, mat, "heat", 1.0, 0.0, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	FX.tween_param(tw, mat, "fade", 1.0, 0.0, 1.5)
