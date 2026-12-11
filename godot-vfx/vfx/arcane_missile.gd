class_name ArcaneMissile
extends "res://vfx/arcane_projectile.gd"
## One bolt of the Arcane Missiles channel: a small, fast, bright pink-violet dart that leaves the hand at an angle,
## weaves a little and homes in. Two thin braided ribbons twist round its tail. Usually fired by arcane_missiles.gd,
## but it works on its own too: launch(from, to, target).

const FX := preload("res://vfx/arcane_fx.gd")
const BurstScript := preload("res://vfx/arcane_burst.gd")

@export var turn_rate := 5.0          ## how hard it bends towards the target; it grows during flight so it always arrives
@export var launch_spread := 22.0     ## degrees it can veer off at launch
@export var weave := 0.12             ## size of the wobble around its flight line
@export var seed_value := 0           ## 0 = a different curve every shot

var _core: MeshInstance3D
var _halo: MeshInstance3D
var _braid: Node3D
var _light: OmniLight3D
var _age := 0.0


func _init() -> void:
	speed = 19.0
	palette_name = "missile"
	hit_radius = 0.3


func _ready() -> void:
	super()
	var pal := FX.palette(palette_name)

	# bright stretched dart plus a flickering halo
	_core = FX.mesh_node(FX.faceted_sphere(0.075 * size, 0.0, 1, 1, Vector3(1, 1, 1.8)), FX.glow_material(pal.hot, pal.main, 5.0, 1.2))
	visual.add_child(_core)
	_halo = FX.mesh_node(FX.faceted_sphere(0.17 * size, 0.15, 5, 0), FX.glow_material(Color.BLACK, pal.main, 3.2, 1.0, 0.6))
	visual.add_child(_halo)

	# two anchors spinning round the flight axis, each drawing a thin ribbon: the braid
	_braid = Node3D.new()
	visual.add_child(_braid)
	for i in 2:
		var anchor := Node3D.new()
		var a := PI * i
		anchor.position = Vector3(cos(a), sin(a), 0.0) * 0.09 * size
		_braid.add_child(anchor)
		_add_trail(FX.trail(anchor, 0.045 * size, 0.22, pal.hot, pal.deep, 3.5, 0.15))

	# the soft main streak
	_add_trail(FX.trail(visual, 0.2 * size, 0.2, pal.main, pal.deep, 2.6, 0.5))

	_light = FX.light(pal.main, 1.3, 3.0 * size)
	visual.add_child(_light)

	# star sparkles shed along the path (in world space, so they hang behind)
	_add_emitter(FX.particles({
		"amount": 18, "lifetime": 0.4, "radius": 0.08 * size, "velocity": Vector2(0.1, 0.6) * size,
		"damping": 1.5, "size": 0.09 * size, "shape": FX.Shape.STAR, "intensity": 4.0,
		"colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))


func _on_launch() -> void:
	var rng := RandomNumberGenerator.new()
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var dir := velocity.normalized()
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	dir = dir.rotated(Vector3.UP, deg_to_rad(rng.randf_range(-launch_spread, launch_spread)))
	dir = dir.rotated(side, deg_to_rad(rng.randf_range(4.0, launch_spread)))
	velocity = dir * speed
	_age = rng.randf() * 10.0
	visual.scale = Vector3.ONE * 0.3
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _steer(delta: float) -> void:
	var desired := (aim_point() - global_position).normalized() * speed
	var k := clampf((turn_rate + flight_time * turn_rate * 3.0) * delta, 0.0, 1.0)
	velocity = velocity.lerp(desired, k).normalized() * speed


func _process(delta: float) -> void:
	_age += delta
	visual.position = Vector3(sin(_age * 13.0), sin(_age * 9.0 + 1.3), 0.0) * weave * size
	_braid.rotation.z = _age * 22.0
	_halo.scale = Vector3.ONE * (1.0 + 0.2 * sin(_age * 31.0))
	_halo.rotation = Vector3(_age * 3.1, _age * 4.3, 0.0)
	_light.light_energy = 1.3 * (0.75 + 0.25 * sin(_age * 23.0))


func _spawn_impact(pos: Vector3, normal: Vector3, fizzle: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var b := BurstScript.new()
	parent.add_child(b)
	b.global_position = pos
	var s := 0.35 if fizzle else 0.55
	b.play(FX.palette(palette_name), s * size, normal, {"rune": false, "sparks": 16, "motes": 6, "ring": 1.2, "light": 0.8})
