class_name ArcaneProjectile
extends Node3D
## Base for the arcane missiles. It flies, steers, checks for hits and hands off to an impact effect.
##
## Usage: add the missile scene to your level, then call launch(from, to), or launch(from, to, target_node) to home
## in on a moving target. It emits impacted(position, normal, collider) on hit; deal damage there. After a hit the
## missile hides, lets its trails and sparks fade, then frees itself.

signal impacted(position: Vector3, normal: Vector3, collider: Object)

@export var speed := 20.0
@export var max_distance := 60.0          ## fizzles out after this far
@export var use_physics := true           ## stop at the first physics body on the way
@export_flags_3d_physics var collision_mask := 1
@export var hit_radius := 0.25
@export var palette_name := "bolt"        ## "bolt", "seeker" or "comet" (see arcane_fx.gd)
@export var size := 1.0

var target: Node3D
var target_point := Vector3.ZERO
var velocity := Vector3.ZERO
var flight_time := 0.0
var visual: Node3D                        ## everything that should vanish on impact goes under this

var _travelled := 0.0
var _launched := false
var _done := false
var _trails: Array = []
var _emitters: Array = []


func _ready() -> void:
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)


func launch(from: Vector3, to: Vector3, follow_target: Node3D = null) -> void:
	global_position = from
	target_point = to
	target = follow_target
	velocity = (to - from).normalized() * speed
	_launched = true
	_on_launch()
	_face(velocity)


func aim_point() -> Vector3:
	return target.global_position if is_instance_valid(target) else target_point


# Overridden by each missile.
func _on_launch() -> void:
	pass


func _steer(_delta: float) -> void:
	pass


func _spawn_impact(_pos: Vector3, _normal: Vector3, _fizzle: bool) -> void:
	pass


func _physics_process(delta: float) -> void:
	if not _launched or _done:
		return
	flight_time += delta
	_steer(delta)
	var from := global_position
	var step := velocity * delta
	var aim := aim_point()
	if from.distance_to(aim) <= maxf(step.length(), hit_radius):
		_impact(aim, -velocity.normalized(), target if is_instance_valid(target) else null, false)
		return
	if use_physics:
		var query := PhysicsRayQueryParameters3D.create(from, from + step, collision_mask)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			_impact(hit["position"], hit["normal"], hit["collider"], false)
			return
	global_position = from + step
	_travelled += step.length()
	_face(velocity)
	if _travelled >= max_distance:
		_impact(global_position, -velocity.normalized(), null, true)


func _face(dir: Vector3) -> void:
	if dir.length_squared() < 0.0001:
		return
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT
	look_at(global_position + dir, up)


func _impact(pos: Vector3, normal: Vector3, collider: Object, fizzle: bool) -> void:
	_done = true
	global_position = pos
	visual.visible = false
	var linger := 0.1
	for t in _trails:
		if is_instance_valid(t):
			t.stop()
			linger = maxf(linger, t.lifetime + 0.1)
	for e in _emitters:
		if is_instance_valid(e):
			e.emitting = false
			linger = maxf(linger, e.lifetime + 0.1)
	_spawn_impact(pos, normal, fizzle)
	impacted.emit(pos, normal, collider)
	get_tree().create_timer(linger).timeout.connect(queue_free)


func _add_trail(tr: Node3D) -> void:
	_trails.append(tr)
	add_child(tr)


func _add_emitter(e: GPUParticles3D, parent: Node3D = null) -> void:
	_emitters.append(e)
	(parent if parent else self).add_child(e)
