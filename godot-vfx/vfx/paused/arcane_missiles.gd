class_name ArcaneMissiles
extends Node3D
## Channelled Arcane Missiles: energy gathers at the caster's hand, then a stream of bolts (arcane_missile.gd) fires
## one after another and weaves into the target.
##
## Usage: add the scene, then call channel(hand_node, aim_point, target_node). The bolts are added to this node's parent
## so they keep flying if the caster moves. Each bolt emits missile_hit(position, collider); finished fires when the
## channel is over. stop() cuts the channel short (for interrupts).

signal missile_hit(position: Vector3, collider: Object)
signal finished

const FX := preload("res://vfx/arcane_fx.gd")
const MissileScript := preload("res://vfx/paused/arcane_missile.gd")

@export var count := 5                ## bolts per channel
@export var interval := 0.28          ## seconds between bolts
@export var wind_up := 0.25           ## gather time before the first bolt
@export var palette_name := "missile"
@export var size := 1.0
@export_flags_3d_physics var collision_mask := 1

var _hand: Node3D
var _aim := Vector3.ZERO
var _target: Node3D
var _orb: MeshInstance3D
var _orb_mat: ShaderMaterial
var _light: OmniLight3D
var _gather: GPUParticles3D
var _active := false
var _age := 0.0


func channel(hand_node: Node3D, at: Vector3, target: Node3D = null) -> void:
	_hand = hand_node
	_aim = at
	_target = target
	_active = true
	top_level = true
	if is_instance_valid(_hand):
		global_position = _hand.global_position
	var pal := FX.palette(palette_name)

	_orb_mat = FX.glow_material(pal.hot, pal.main, 4.0, 1.3, 0.35)
	_orb = FX.mesh_node(FX.faceted_sphere(0.16 * size, 0.1, 4, 1), _orb_mat)
	_orb.scale = Vector3.ONE * 0.1
	add_child(_orb)
	_light = FX.light(pal.main, 0.0, 4.0 * size)
	add_child(_light)

	# motes spiralling in towards the hand
	_gather = FX.particles({
		"amount": 26, "lifetime": 0.45, "radius": 0.6 * size, "surface": true, "velocity": Vector2(0.0, 0.1),
		"radial": -3.0 * size, "tangential": 2.5 * size, "size": 0.08 * size, "shape": FX.Shape.DIAMOND, "intensity": 3.5,
		"scale_curve": [Vector2(0, 0.3), Vector2(0.5, 1), Vector2(1, 0.2)],
		"colors": [Color(pal.deep, 0.0), pal.main, pal.hot], "local": true, "lifetime_random": 0.2})
	add_child(_gather)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_orb, "scale", Vector3.ONE, wind_up).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_light, "light_energy", 1.8, wind_up)
	_run()


func stop() -> void:
	_active = false


func _run() -> void:
	await get_tree().create_timer(wind_up).timeout
	var fired := 0
	while _active and fired < count:
		_fire(fired)
		fired += 1
		if fired < count:
			await get_tree().create_timer(interval).timeout
	_active = false
	_fade_out()


func _fire(index: int) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var m: Node3D = MissileScript.new()
	m.size = size
	m.palette_name = palette_name
	m.collision_mask = collision_mask
	m.seed_value = int(Time.get_ticks_usec() % 100000) + index * 7919 + 1
	parent.add_child(m)
	m.impacted.connect(func(p: Vector3, _n: Vector3, c: Object) -> void: missile_hit.emit(p, c))
	var aim := _target.global_position if is_instance_valid(_target) else _aim
	m.launch(global_position, aim, _target)
	# a little kick on the orb for each shot
	_orb.scale = Vector3.ONE * 1.5
	create_tween().tween_property(_orb, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_light.light_energy = 3.5
	create_tween().tween_property(_light, "light_energy", 1.8, 0.18)


func _fade_out() -> void:
	_gather.emitting = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_orb, "scale", Vector3.ONE * 0.05, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_light, "light_energy", 0.0, 0.25)
	await tw.finished
	await get_tree().create_timer(0.3).timeout
	finished.emit()
	queue_free()


func _process(delta: float) -> void:
	_age += delta
	if is_instance_valid(_hand):
		global_position = _hand.global_position
	if _orb:
		_orb.rotation = Vector3(_age * 2.0, _age * 3.3, 0.0)
